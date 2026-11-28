import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/messages_repository.dart';
import '../../domain/message_models.dart';
import '../../domain/models.dart';
import '../../l10n/translate.dart';
import '../../state/app_model.dart';
import '../widgets/app_icon.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/presentation.dart';
import 'conversation_screen.dart';
import 'message_campaign_screen.dart';
import 'message_guest_picker.dart';
import 'message_input.dart';
import 'payments_screen.dart';
import 'sent_invitation_contacts.dart';

class MessagesHome extends StatefulWidget {
  const MessagesHome({
    super.key,
    required this.model,
    required this.event,
    required this.canPay,
    required this.onUnread,
    required this.initialQuery,
    required this.onQueryChanged,
    required this.drafts,
  });

  final AppModel model;
  final Celebration event;
  final bool canPay;
  final ValueChanged<int> onUnread;
  final String initialQuery;
  final ValueChanged<String> onQueryChanged;
  final Map<String, String> drafts;

  @override
  State<MessagesHome> createState() => _MessagesHomeState();
}

class _MessagesHomeState extends State<MessagesHome> {
  late final api = MessagesRepository(
    widget.model.repository.api,
    widget.event.id,
  );
  late final search = TextEditingController(text: widget.initialQuery);
  List<GuestConversation>? conversations;
  String? error;
  bool loading = false;
  int filter = 0;
  int section = 0;
  Timer? ticker;

  @override
  void initState() {
    super.initState();
    unawaited(load());
    ticker = Timer.periodic(const Duration(seconds: 15), (_) {
      if ((!widget.canPay || section == 0) &&
          (ModalRoute.of(context)?.isCurrent ?? false)) {
        unawaited(load());
      }
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    try {
      final list = await api.conversations();
      if (!mounted) return;
      setState(() {
        conversations = list;
        error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onUnread(list.where((item) => item.unread).length);
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = tr('No pudimos cargar los mensajes.'));
      }
    } finally {
      loading = false;
    }
  }

  Future<void> open(Guest guest, GuestConversation? conversation) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(
          model: widget.model,
          event: widget.event,
          guest: guest,
          api: api,
          pending: conversation?.pending ?? false,
          canPay: widget.canPay,
          draftText: widget.drafts[guest.id] ?? '',
          onDraftChanged: (text) => widget.drafts[guest.id] = text,
        ),
      ),
    );
    if (mounted) await load();
  }

  Future<void> newMessage(List<Guest> guests) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final guest = await Navigator.of(context).push<Guest>(
      MaterialPageRoute(
        builder: (_) => MessageGuestPicker(event: widget.event, guests: guests),
      ),
    );
    if (guest != null && mounted) {
      await open(
        guest,
        conversations?.where((item) => item.guestId == guest.id).firstOrNull,
      );
    }
  }

  Future<void> openCampaigns(List<Guest> guests) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MessageCampaignScreen(
          event: widget.event,
          guests: guests,
          api: api,
        ),
      ),
    );
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final guests = {
      for (final guest in widget.model.data?.guests ?? <Guest>[])
        guest.id: guest,
    };
    final visible = (conversations ?? []).where((item) {
      final guest = guests[item.guestId];
      if (guest == null) return false;
      return matchesMessageGuest(guest, search.text) &&
          (filter == 0 ||
              (item.receivedMessage && item.pending == (filter == 1)));
    }).toList();
    final withConversation = (conversations ?? [])
        .map((item) => item.guestId)
        .toSet();
    final sentContacts = filter == 0 && (conversations != null || error != null)
        ? guests.values
              .where(
                (guest) =>
                    guest.sentAt != null &&
                    guest.phone.isNotEmpty &&
                    !withConversation.contains(guest.id) &&
                    matchesMessageGuest(guest, search.text),
              )
              .toList()
        : <Guest>[];
    final actionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(wedding ? 5 : 14),
    );
    return DismissMessageKeyboard(
      child: RefreshIndicator(
        onRefresh: () async {
          await widget.model.refresh();
          await load();
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              sliver: SliverList.list(
                children: [
                  EventPicker(model: widget.model),
                  if (wedding) ...[
                    const SizedBox(height: 12),
                    const BrandRule(),
                  ],
                  const SizedBox(height: 20),
                  SectionTitle(tr('Mensajes')),
                  if (widget.canPay) ...[
                    const SizedBox(height: 16),
                    FilterTabs(
                      labels: [tr('Conversaciones'), tr('Pagos')],
                      selected: section,
                      onSelected: (value) {
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() => section = value);
                      },
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (section == 1 && widget.canPay)
                    PaymentsScreen(
                      api: api,
                      event: widget.event,
                      guests: guests.values.toList(),
                      revision: widget.model.updatedAt,
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: actionShape,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onPressed: guests.isEmpty
                                ? null
                                : () => newMessage(guests.values.toList()),
                            child: Text(
                              tr('Nuevo mensaje'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: actionShape,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onPressed: () =>
                                openCampaigns(guests.values.toList()),
                            child: Text(
                              tr('Envíos grupales'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    MessageInput(
                      controller: search,
                      label: tr('Buscar invitado o teléfono'),
                      action: TextInputAction.search,
                      prefix: Symbol.search,
                      onChanged: (value) {
                        widget.onQueryChanged(value);
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final (index, label) in [
                          tr('Todas'),
                          tr('Pendientes'),
                          tr('Atendidas'),
                        ].indexed)
                          ChoiceChip(
                            label: Text(label),
                            selected: filter == index,
                            showCheckmark: false,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) {
                              FocusManager.instance.primaryFocus?.unfocus();
                              setState(() => filter = index);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (error != null) Notice(error!, onRetry: load),
                    if (conversations == null && error == null)
                      const Center(child: CircularProgressIndicator())
                    else if ((conversations?.isEmpty ?? false) &&
                        sentContacts.isEmpty &&
                        search.text.trim().isEmpty &&
                        filter == 0)
                      EmptyState(
                        title: tr('Aún no hay conversaciones'),
                        body: tr(
                          'Los mensajes que tus invitados envíen por WhatsApp aparecerán aquí.',
                        ),
                        icon: Symbol.messages,
                      )
                    else if (visible.isEmpty &&
                        sentContacts.isEmpty &&
                        error == null)
                      EmptyState(
                        title: tr('No hay conversaciones con estos filtros.'),
                        body: tr('Prueba otra búsqueda o cambia el filtro.'),
                        icon: Symbol.search,
                      ),
                  ],
                ],
              ),
            ),
            if (section == 0 || !widget.canPay)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = visible[index],
                        guest = guests[entry.guestId]!;
                    final theme = Theme.of(context), colors = theme.colorScheme;
                    return Material(
                      color: entry.unread
                          ? colors.surfaceContainerLow
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(wedding ? 5 : 14),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => open(guest, entry),
                        minVerticalPadding: 12,
                        leading: CircleAvatar(
                          backgroundColor: colors.secondaryContainer,
                          child: Text(
                            guest.initials,
                            style: TextStyle(
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                        title: Text(
                          guest.name,
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.last.text.isEmpty
                                  ? tr('Adjunto recibido')
                                  : entry.last.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (entry.receivedMessage)
                              Text(
                                entry.pending
                                    ? tr('Pendiente')
                                    : tr('Atendido'),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (entry.last.createdAt case final DateTime time)
                              Text(
                                DateFormat.Md(
                                  deviceLocale.languageCode,
                                ).format(time.toLocal()),
                                style: theme.textTheme.bodySmall,
                              ),
                            if (entry.unread)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Semantics(
                                  label: tr('Sin leer'),
                                  child: CircleAvatar(
                                    radius: 4,
                                    backgroundColor: colors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            if ((section == 0 || !widget.canPay) && sentContacts.isNotEmpty)
              SentInvitationContacts(
                guests: sentContacts,
                onSelect: (guest) => open(guest, null),
              ),
          ],
        ),
      ),
    );
  }
}

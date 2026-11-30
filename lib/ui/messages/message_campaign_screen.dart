import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../app_config.dart';
import '../../data/api_client.dart';
import '../../data/messages_repository.dart';
import '../../domain/invitation_details.dart';
import '../../domain/message_models.dart';
import '../../domain/models.dart';
import '../../l10n/translate.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import '../widgets/presentation.dart';
import 'message_input.dart';
import 'message_options.dart';

enum _CampaignMode { history, broadcast, dateChange }

class MessageCampaignScreen extends StatefulWidget {
  const MessageCampaignScreen({
    super.key,
    required this.event,
    required this.guests,
    required this.api,
  });

  final Celebration event;
  final List<Guest> guests;
  final MessagesRepository api;

  @override
  State<MessageCampaignScreen> createState() => _MessageCampaignScreenState();
}

class _MessageCampaignScreenState extends State<MessageCampaignScreen> {
  final draft = TextEditingController();
  _CampaignMode mode = _CampaignMode.history;
  List<MessageCampaign>? campaigns;
  ({String text, int count, _CampaignMode mode, String id})? request;
  Timer? timer;
  String? error, loadError;
  bool loading = false, busy = false;
  int historyRevision = 0;

  @override
  void initState() {
    super.initState();
    unawaited(load());
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mode == _CampaignMode.history && !busy) unawaited(load());
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    draft.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    final revision = historyRevision;
    try {
      final results = await widget.api.campaigns();
      if (mounted && revision == historyRevision) {
        setState(() {
          campaigns = results;
          loadError = null;
        });
      }
    } catch (failure) {
      if (mounted) setState(() => loadError = problem(failure));
    } finally {
      loading = false;
    }
  }

  String problem(Object failure) => failure is ApiException
      ? failure.message
      : tr('No pudimos cargar los envíos grupales.');

  void select(_CampaignMode next) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      mode = next;
      error = null;
    });
  }

  Future<void> send(int count, bool date) async {
    final text = date ? '' : draft.text.trim();
    if (busy || count == 0 || (!date && text.isEmpty)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (request?.text != text ||
        request?.count != count ||
        request?.mode != mode) {
      request = (text: text, count: count, mode: mode, id: const Uuid().v4());
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.sendCampaign(
        id: request!.id,
        text: text,
        count: count,
        dateChange: date ? widget.event : null,
      );
      if (!mounted) return;
      setState(() {
        historyRevision++;
        campaigns = [
          result,
          ...?campaigns?.where((item) => item.id != result.id),
        ];
        if (!date) draft.clear();
        request = null;
        mode = _CampaignMode.history;
      });
    } catch (failure) {
      if (mounted) setState(() => error = problem(failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String dateLabel(DateTime value, [String? zone]) => DateFormat.yMMMd(
    deviceLocale.languageCode,
  ).add_jm().format(eventLocalTime(widget.event, value, timeZone: zone));

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final recipients = widget.guests.where((guest) => guest.phone.isNotEmpty);
    final invited = recipients.where((guest) => guest.sentAt != null).length;
    final date = mode == _CampaignMode.dateChange;
    final count = date ? invited : recipients.length;
    final change = event.dateChange;
    final history = mode == _CampaignMode.history;
    final canSend = !eventEnded(event, DateTime.now());
    final canSendDate =
        canSend &&
        event.publishedAt != null &&
        !event.dateNoticePending &&
        event.startsAt != null &&
        invited > 0;
    final dateTitle = change == null
        ? 'Compartir fecha e invitación'
        : 'Avisar el cambio de fecha';
    final notified =
        campaigns?.any(
          (item) =>
              item.kind == 'date_change' &&
              (item.revision ?? 0) == (change?.revision ?? 0),
        ) ??
        false;
    return PopScope(
      canPop: !busy && history,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && !history) select(_CampaignMode.history);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: const MessageBackButton(),
          title: Text(
            tr(
              history
                  ? 'Envíos grupales'
                  : date
                  ? dateTitle
                  : 'Enviar a todos',
            ),
          ),
        ),
        body: SafeArea(
          child: DismissMessageKeyboard(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                SectionTitle(event.title),
                const SizedBox(height: 20),
                if (history) ...[
                  if (canSend && count > 0)
                    FilledButton.icon(
                      onPressed: () => select(_CampaignMode.broadcast),
                      icon: const AppIcon(Symbol.send, size: 18),
                      label: Text(tr('Enviar a todos')),
                    ),
                  if (canSendDate && campaigns != null && !notified)
                    OutlinedButton.icon(
                      onPressed: () => select(_CampaignMode.dateChange),
                      icon: const AppIcon(Symbol.calendar, size: 18),
                      label: Text(tr(dateTitle)),
                    ),
                  const SizedBox(height: 24),
                  if (event.dateNoticePending && !notified)
                    Notice(
                      tr(
                        'El aviso de la nueva fecha se está preparando automáticamente.',
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      tr('Historial de envíos'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (loadError != null) Notice(loadError!, onRetry: load),
                  if (campaigns == null && loadError == null)
                    const Center(child: CircularProgressIndicator()),
                  if (campaigns?.isEmpty ?? false)
                    EmptyState(
                      title: tr('Todavía no hay envíos grupales.'),
                      body: tr(
                        'Aquí puedes revisar el estado de cada envío a invitados.',
                      ),
                      icon: Symbol.send,
                    ),
                  for (final item in campaigns ?? <MessageCampaign>[])
                    _CampaignEntry(key: ValueKey(item.id), campaign: item),
                ] else ...[
                  Text(
                    tr(
                      'Se enviará por WhatsApp en chats privados a {v0} invitados.',
                      {'v0': count},
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (date) ...[
                    if (change?.startAt case final previous?) ...[
                      Text(tr('Fecha anterior')),
                      Text(dateLabel(previous, change?.timeZone)),
                      const SizedBox(height: 12),
                    ],
                    if (event.startsAt case final current?) ...[
                      Text(tr(change == null ? 'Fecha actual' : 'Nueva fecha')),
                      Text(
                        dateLabel(current),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        'Cada aviso incluye el enlace personal de la invitación.',
                      ),
                    ),
                  ] else
                    MessageInput(
                      controller: draft,
                      label: tr('Mensaje de WhatsApp'),
                      action: TextInputAction.newline,
                      lines: 6,
                      maxLength: 4000,
                      enabled: !busy,
                      onChanged: (_) => setState(() {}),
                    ),
                  const SizedBox(height: 20),
                  if (error != null) Notice(error!),
                  FilledButton(
                    onPressed:
                        busy ||
                            count == 0 ||
                            (!date && draft.text.trim().isEmpty)
                        ? null
                        : () => send(count, date),
                    child: Text(
                      tr(busy ? 'Preparando envío…' : 'Confirmar envío'),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => select(_CampaignMode.history),
                    child: Text(tr('Cancelar')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CampaignEntry extends StatelessWidget {
  const _CampaignEntry({super.key, required this.campaign});

  final MessageCampaign campaign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(
          AppConfig.product == 'wedding' ? 8 : 16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (campaign.createdAt case final time?) ...[
            Row(
              children: [
                const AppIcon(Symbol.clock, size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    DateFormat.yMMMd(
                      deviceLocale.languageCode,
                    ).add_jm().format(time.toLocal()),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(
            campaign.text,
            style: theme.textTheme.bodyMedium!.copyWith(
              fontSize: 15,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 12.0;
              final columnWidth = (constraints.maxWidth - spacing) / 2;
              final minColumnWidth = MediaQuery.textScalerOf(
                context,
              ).scale(104);
              final countWidth = columnWidth >= minColumnWidth
                  ? columnWidth
                  : constraints.maxWidth;
              return Wrap(
                spacing: spacing,
                runSpacing: 6,
                children: [
                  SizedBox(
                    width: countWidth,
                    child: _CampaignCount(
                      count: campaign.sent,
                      label: tr('Enviados'),
                      activeColor: colors.primary,
                    ),
                  ),
                  SizedBox(
                    width: countWidth,
                    child: _CampaignCount(
                      count: campaign.queued,
                      label: tr('En cola'),
                    ),
                  ),
                  SizedBox(
                    width: countWidth,
                    child: _CampaignCount(
                      count: campaign.failed,
                      label: tr('Fallidos'),
                      activeColor: colors.error,
                    ),
                  ),
                  SizedBox(
                    width: countWidth,
                    child: _CampaignCount(
                      count: campaign.uncertain,
                      label: tr('Por verificar'),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CampaignCount extends StatelessWidget {
  const _CampaignCount({
    required this.count,
    required this.label,
    this.activeColor,
  });

  final int count;
  final String label;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.bodySmall!;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: NumberFormat.decimalPattern(
              deviceLocale.languageCode,
            ).format(count),
            style: style.copyWith(
              color: count > 0 ? activeColor ?? colors.onSurface : null,
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation('wght', 700)],
            ),
          ),
          TextSpan(text: ' $label'),
        ],
      ),
      style: style,
    );
  }
}

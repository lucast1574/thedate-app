import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/translate.dart';
import '../widgets/app_icon.dart';
import '../widgets/common.dart';
import '../widgets/presentation.dart';
import 'message_input.dart';
import 'message_options.dart';

bool matchesMessageGuest(Guest guest, String query) {
  final term = query.trim().toLowerCase();
  final digits = term.replaceAll(RegExp(r'[^0-9]'), '');
  return guest.name.toLowerCase().contains(term) ||
      (digits.isNotEmpty &&
          RegExp(r'^[+0-9\s().-]+$').hasMatch(term) &&
          guest.phone.replaceAll(RegExp(r'[^0-9]'), '').contains(digits));
}

class MessageGuestPicker extends StatefulWidget {
  const MessageGuestPicker({
    super.key,
    required this.event,
    required this.guests,
  });

  final Celebration event;
  final List<Guest> guests;

  @override
  State<MessageGuestPicker> createState() => _MessageGuestPickerState();
}

class _MessageGuestPickerState extends State<MessageGuestPicker> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guests = widget.guests
        .where(
          (guest) =>
              guest.phone.isNotEmpty && matchesMessageGuest(guest, search.text),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: const MessageBackButton(),
        title: Text(tr('Nuevo mensaje')),
      ),
      body: SafeArea(
        child: DismissMessageKeyboard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionTitle(widget.event.title),
                    const SizedBox(height: 16),
                    MessageInput(
                      controller: search,
                      label: tr('Buscar invitado o teléfono'),
                      action: TextInputAction.search,
                      prefix: Symbol.search,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: guests.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          EmptyState(
                            title: tr(
                              'No encontramos invitados con ese nombre o teléfono.',
                            ),
                            body: tr(
                              'Prueba otra búsqueda o cambia el filtro.',
                            ),
                            icon: Symbol.search,
                          ),
                        ],
                      )
                    : ListView.separated(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        itemCount: guests.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final guest = guests[index];
                          return ListTile(
                            key: ValueKey(guest.id),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            leading: CircleAvatar(child: Text(guest.initials)),
                            title: Text(guest.name),
                            subtitle: Text(guest.phone),
                            trailing: const AppIcon(Symbol.chevron, size: 16),
                            onTap: () => Navigator.of(context).pop(guest),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

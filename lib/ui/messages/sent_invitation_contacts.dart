import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/translate.dart';
import '../widgets/app_icon.dart';
import '../widgets/brand.dart';

class SentInvitationContacts extends StatelessWidget {
  const SentInvitationContacts({
    super.key,
    required this.guests,
    required this.onSelect,
  });

  final List<Guest> guests;
  final ValueChanged<Guest> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      sliver: SliverList.separated(
        itemCount: guests.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Semantics(
              header: true,
              child: Text(
                tr('Invitaciones enviadas'),
                style: theme.textTheme.titleSmall,
              ),
            );
          }
          final guest = guests[index - 1];
          return Material(
            key: ValueKey(guest.id),
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(wedding ? 5 : 14),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              onTap: () => onSelect(guest),
              leading: CircleAvatar(
                backgroundColor: colors.secondaryContainer,
                foregroundColor: colors.onSecondaryContainer,
                child: Text(guest.initials),
              ),
              title: Text(guest.name, style: theme.textTheme.titleMedium),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(switch (guest.response) {
                      'going' => 'Sí, asistirá',
                      'not_going' => 'No asistirá',
                      'maybe' => 'Tal vez',
                      _ => 'Sin respuesta',
                    }),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('Escribir mensaje'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              trailing: const AppIcon(Symbol.messages, size: 18),
            ),
          );
        },
      ),
    );
  }
}

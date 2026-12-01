import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/message_models.dart';
import '../../domain/models.dart';
import '../../l10n/translate.dart';
import '../widgets/app_icon.dart';
import '../widgets/brand.dart';

class ConversationCard extends StatelessWidget {
  const ConversationCard({
    super.key,
    required this.guest,
    required this.conversation,
    required this.onTap,
    this.paymentDue = false,
  });

  final Guest guest;
  final GuestConversation conversation;
  final VoidCallback onTap;
  final bool paymentDue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final caption = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final needsAttention = conversation.unread || conversation.pending;
    final status = conversation.unread
        ? tr('Nuevo')
        : conversation.receivedMessage
        ? tr(conversation.pending ? 'Por atender' : 'Atendido')
        : null;
    final attendance = tr(switch (guest.response) {
      'going' => 'Confirmado',
      'not_going' => 'No asistirá',
      'maybe' => 'Tal vez',
      _ => 'Sin respuesta',
    });
    return Material(
      color: conversation.unread ? colors.surfaceContainerLow : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(wedding ? 5 : 14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        focusColor: colors.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      guest.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (conversation.last.createdAt
                            case final DateTime time)
                          Text(
                            DateFormat.Md(
                              deviceLocale.languageCode,
                            ).format(time.toLocal()),
                            style: caption,
                            textAlign: TextAlign.end,
                          ),
                        if (status != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (needsAttention) ...[
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const SizedBox.square(dimension: 5),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Flexible(
                                  child: Text(
                                    status,
                                    textAlign: TextAlign.end,
                                    style: needsAttention
                                        ? caption?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w700,
                                          )
                                        : caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                conversation.last.text.isEmpty
                    ? tr('Adjunto recibido')
                    : conversation.last.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(attendance, style: caption),
                  if (paymentDue)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          Symbol.payment,
                          size: 14,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            tr('Pago pendiente'),
                            style: caption?.copyWith(color: colors.onSurface),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

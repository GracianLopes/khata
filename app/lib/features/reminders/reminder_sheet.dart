import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../providers.dart';

/// Shows a bottom sheet that lets the user send a pre-written reminder through
/// WhatsApp or SMS, or call the contact. Nothing is sent automatically.
Future<void> showReminderSheet(
  BuildContext context,
  WidgetRef ref, {
  required String contactName,
  required String? phone,
  required int amountMinor,
  required bool isReceivable,
  String? transactionId,
  String? dueDateLabel,
}) {
  final message = _buildMessage(
    contactName: contactName,
    amountMinor: amountMinor,
    isReceivable: isReceivable,
    dueDateLabel: dueDateLabel,
  );
  final reminderService = ref.read(reminderServiceProvider);
  final repository = ref.read(repositoryProvider);

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      Future<void> send(Future<bool> Function() action, String channel) async {
        final launched = await action();
        if (launched && transactionId != null) {
          await repository.logReminder(
            transactionId: transactionId,
            channel: channel,
          );
        }
        if (sheetContext.mounted) Navigator.of(sheetContext).pop();
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Send reminder',
                style: Theme.of(sheetContext)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: Theme.of(sheetContext)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.5),
                ),
                child: Text(message),
              ),
              const SizedBox(height: 20),
              if (phone == null || phone.trim().isEmpty)
                Text(
                  'Add a phone number for this contact to send reminders.',
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                      ),
                )
              else ...[
                FilledButton.icon(
                  onPressed: () =>
                      send(() => reminderService.sendWhatsApp(phone: phone, message: message), 'whatsapp'),
                  icon: const Icon(Icons.chat),
                  label: const Text('Send on WhatsApp'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () =>
                      send(() => reminderService.sendSms(phone: phone, message: message), 'sms'),
                  icon: const Icon(Icons.sms_outlined),
                  label: const Text('Send SMS'),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => reminderService.call(phone: phone),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Call'),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

String _buildMessage({
  required String contactName,
  required int amountMinor,
  required bool isReceivable,
  String? dueDateLabel,
}) {
  final amount = formatMoney(amountMinor);
  final due = dueDateLabel == null ? '' : ' It is due on $dueDateLabel.';
  if (isReceivable) {
    return 'Hi $contactName, a gentle reminder that $amount is pending from your side.$due';
  }
  return 'Hi $contactName, this is a reminder that I have $amount to pay you.$due';
}

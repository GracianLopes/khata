import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../shared/widgets/amount_text.dart';
import '../../shared/widgets/contact_avatar.dart';
import '../../shared/widgets/empty_state.dart';
import '../reminders/reminder_sheet.dart';

class ContactDetailScreen extends ConsumerWidget {
  const ContactDetailScreen({super.key, required this.contactId});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactAsync = ref.watch(contactProvider(contactId));
    final transactions = ref.watch(contactTransactionsProvider(contactId));
    final name = contactAsync.value?.contact.name ?? 'Contact';

    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'edit') {
                context.push('/contact/$contactId/edit');
              } else if (value == 'delete') {
                await _confirmDelete(context, ref);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit contact')),
              PopupMenuItem(value: 'delete', child: Text('Delete contact')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/contact/$contactId/transaction/new'),
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      body: contactAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(child: Text('Could not load contact')),
        data: (balance) {
          if (balance == null) {
            return const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Contact not found',
              message: 'This contact may have been deleted.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _ContactHeader(
                balance: balance,
                onRemind: () => showReminderSheet(
                  context,
                  ref,
                  contactName: balance.contact.name,
                  phone: balance.contact.phoneE164,
                  amountMinor: balance.absNetMinor,
                  isReceivable: balance.isReceivable,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Entries',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              transactions.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Could not load entries'),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No entries yet',
                        message: 'Record money you gave or received.',
                      ),
                    );
                  }
                  return Column(
                    children:
                        list.map((item) => _TransactionTile(item: item)).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete contact?'),
        content: const Text(
          'This hides the contact and all of its entries. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(repositoryProvider).deleteContact(contactId);
    if (context.mounted) context.pop();
  }
}

class _ContactHeader extends StatelessWidget {
  const _ContactHeader({required this.balance, required this.onRemind});

  final ContactBalance balance;
  final VoidCallback onRemind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final contact = balance.contact;
    final color = balance.isReceivable
        ? MoneyColors.receivable(context)
        : MoneyColors.payable(context);
    final label = balance.isSettled
        ? 'All settled up'
        : balance.isReceivable
            ? 'You will get'
            : 'You will give';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ContactAvatar(name: contact.name, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (contact.phoneE164 != null &&
                        contact.phoneE164!.isNotEmpty)
                      Text(
                        contact.phoneE164!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          AmountText(
            paise: balance.absNetMinor,
            color: balance.isSettled ? scheme.onSurface : color,
            style: Theme.of(context).textTheme.displaySmall,
          ),
          if (!balance.isSettled) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: onRemind,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Send reminder'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.item});

  final TransactionWithOutstanding item;

  @override
  Widget build(BuildContext context) {
    final transaction = item.transaction;
    final isReceivable = transaction.direction == 'receivable';
    final color = isReceivable
        ? MoneyColors.receivable(context)
        : MoneyColors.payable(context);
    final note = transaction.note;
    final subtitle = <String>[
      formatDate(transaction.entryDate),
      if (transaction.dueDate != null) dueLabel(transaction.dueDate!),
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/transaction/${transaction.id}'),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            isReceivable ? Icons.south_west : Icons.north_east,
            color: color,
            size: 20,
          ),
        ),
        title: Text(
          note != null && note.isNotEmpty
              ? note
              : (isReceivable ? 'You gave' : 'You got'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AmountText(
              paise: transaction.amountMinor,
              color: color,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (item.paidMinor > 0)
              Text(
                'Bal ${formatMoney(item.outstandingMinor)}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

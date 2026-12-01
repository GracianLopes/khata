import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../shared/widgets/amount_text.dart';
import '../../shared/widgets/empty_state.dart';

class DuesScreen extends ConsumerWidget {
  const DuesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dues = ref.watch(duesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dues')),
      body: dues.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => const Center(child: Text('Could not load dues')),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.task_alt,
              title: 'Nothing due',
              message:
                  'Entries with a due date and an outstanding balance appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) => _DueTile(item: list[index]),
          );
        },
      ),
    );
  }
}

class _DueTile extends StatelessWidget {
  const _DueTile({required this.item});

  final DueItem item;

  @override
  Widget build(BuildContext context) {
    final transaction = item.transaction;
    final due = transaction.dueDate!;
    final days = daysUntilDue(due);
    final accent = days < 0
        ? Theme.of(context).colorScheme.error
        : days == 0
            ? Colors.orange.shade700
            : Theme.of(context).colorScheme.primary;
    final isReceivable = transaction.direction == 'receivable';
    final amountColor = isReceivable
        ? MoneyColors.receivable(context)
        : MoneyColors.payable(context);

    return Card(
      child: ListTile(
        onTap: () => context.push('/transaction/${transaction.id}'),
        leading: CircleAvatar(
          backgroundColor: accent.withValues(alpha: 0.14),
          child: Icon(Icons.event_note_outlined, color: accent),
        ),
        title: Text(
          item.contactName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text('${dueLabel(due)} • ${formatDate(due)}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AmountText(
              paise: item.outstandingMinor,
              color: amountColor,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              isReceivable ? 'You will get' : 'You will give',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

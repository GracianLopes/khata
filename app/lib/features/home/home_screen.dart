import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../shared/widgets/amount_text.dart';
import '../../shared/widgets/contact_avatar.dart';
import '../../shared/widgets/empty_state.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(homeSummaryProvider);
    final recent = ref.watch(recentActivityProvider);
    final profile = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Khata', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              profile?.name.isNotEmpty == true
                  ? 'Hi, ${profile!.name}'
                  : 'Your private ledger',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/contact/new'),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add contact'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          summary.when(
            data: (value) => _SummaryCard(summary: value),
            loading: () => const _SummarySkeleton(),
            error: (error, _) => const _LoadError(message: 'Could not load balances'),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                'Recent activity',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => context.go('/contacts'),
                child: const Text('Contacts'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          recent.when(
            data: (items) {
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No entries yet',
                    message:
                        'Add a contact, then record money you gave or received.',
                  ),
                );
              }
              return Column(
                children: items.map((item) => _ActivityTile(item: item)).toList(),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) =>
                const _LoadError(message: 'Could not load recent activity'),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onColor = scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.82)],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: 'You will get',
                  paise: summary.receivableMinor,
                  color: onColor,
                  icon: Icons.south_west,
                ),
              ),
              Container(
                width: 1,
                height: 48,
                color: onColor.withValues(alpha: 0.25),
              ),
              Expanded(
                child: _Metric(
                  label: 'You will give',
                  paise: summary.payableMinor,
                  color: onColor,
                  icon: Icons.north_east,
                  alignEnd: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: onColor.withValues(alpha: 0.25)),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                'Net balance',
                style: TextStyle(color: onColor.withValues(alpha: 0.8)),
              ),
              const Spacer(),
              AmountText(
                paise: summary.netMinor,
                color: onColor,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.paise,
    required this.color,
    required this.icon,
    this.alignEnd = false,
  });

  final String label;
  final int paise;
  final Color color;
  final IconData icon;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color.withValues(alpha: 0.85)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color.withValues(alpha: 0.85),
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AmountText(
          paise: paise,
          color: color,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ],
    );
  }
}

class _SummarySkeleton extends StatelessWidget {
  const _SummarySkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item});

  final ActivityItem item;

  @override
  Widget build(BuildContext context) {
    final transaction = item.transaction;
    final isReceivable = transaction.direction == 'receivable';
    final color = isReceivable
        ? MoneyColors.receivable(context)
        : MoneyColors.payable(context);
    final note = transaction.note;
    final subtitleParts = <String>[
      directionLabel(transaction.direction),
      formatDate(transaction.entryDate),
      if (note != null && note.isNotEmpty) note,
    ];

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ContactAvatar(name: item.contactName),
      title: Text(
        item.contactName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        subtitleParts.join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AmountText(
            paise: transaction.amountMinor,
            color: color,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(
            isReceivable ? 'You will get' : 'You will give',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
      onTap: () => context.push('/transaction/${transaction.id}'),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.error_outline),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

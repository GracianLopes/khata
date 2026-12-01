import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../shared/widgets/amount_text.dart';
import '../../shared/widgets/contact_avatar.dart';
import '../../shared/widgets/empty_state.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider(_query));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/contact/new'),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add contact'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search by name or phone',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: contacts.when(
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.people_outline,
                    title: _query.isEmpty ? 'No contacts yet' : 'No matches',
                    message: _query.isEmpty
                        ? 'Add people you lend to or borrow from.'
                        : 'Try a different name or number.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: list.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (context, index) =>
                      _ContactTile(balance: list[index]),
                );
              },
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (error, _) => const Center(
                child: Text('Could not load contacts'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.balance});

  final ContactBalance balance;

  @override
  Widget build(BuildContext context) {
    final contact = balance.contact;
    final phone = contact.phoneE164;
    final color = balance.isReceivable
        ? MoneyColors.receivable(context)
        : MoneyColors.payable(context);

    return ListTile(
      leading: ContactAvatar(name: contact.name),
      title: Text(
        contact.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: phone != null && phone.isNotEmpty
          ? Text(phone, maxLines: 1, overflow: TextOverflow.ellipsis)
          : null,
      trailing: balance.isSettled
          ? Text(
              'Settled',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AmountText(
                  paise: balance.absNetMinor,
                  color: color,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  balance.isReceivable ? 'You will get' : 'You will give',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
      onTap: () => context.push('/contact/${contact.id}'),
    );
  }
}

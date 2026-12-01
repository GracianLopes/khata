import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/utils.dart';
import '../../data/services/notification_service.dart';
import '../../providers.dart';

class TransactionEditScreen extends ConsumerStatefulWidget {
  const TransactionEditScreen({
    super.key,
    this.contactId,
    this.transactionId,
  });

  final String? contactId;
  final String? transactionId;

  @override
  ConsumerState<TransactionEditScreen> createState() =>
      _TransactionEditScreenState();
}

class _TransactionEditScreenState extends ConsumerState<TransactionEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _direction = 'receivable';
  DateTime _entryDate = DateTime.now();
  DateTime? _dueDate;
  bool _saving = false;
  bool _initialized = false;

  bool get _isEdit => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      _initialized = true;
    }
  }

  Future<void> _load() async {
    final transaction =
        await ref.read(repositoryProvider).getTransaction(widget.transactionId!);
    if (!mounted) return;
    if (transaction != null) {
      _direction = transaction.direction;
      _amount.text = formatPaiseForInput(transaction.amountMinor);
      _note.text = transaction.note ?? '';
      _entryDate = transaction.entryDate;
      _dueDate = transaction.dueDate;
    }
    setState(() => _initialized = true);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickEntryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _entryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _entryDate = picked);
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repository = ref.read(repositoryProvider);
    final notifications = ref.read(notificationServiceProvider);
    final amount = parseMoneyToPaise(_amount.text);
    final note = _note.text.trim();
    try {
      String contactId;
      String transactionId;
      if (_isEdit) {
        final existing =
            await repository.getTransaction(widget.transactionId!);
        if (existing == null) throw StateError('missing transaction');
        contactId = existing.contactId;
        transactionId = existing.id;
        await repository.updateTransaction(
          transactionId,
          direction: _direction,
          amountMinor: amount,
          entryDate: _entryDate,
          note: note.isEmpty ? null : note,
          dueDate: _dueDate,
        );
      } else {
        contactId = widget.contactId!;
        transactionId = await repository.addTransaction(
          contactId: contactId,
          direction: _direction,
          amountMinor: amount,
          entryDate: _entryDate,
          note: note.isEmpty ? null : note,
          dueDate: _dueDate,
        );
      }
      await _syncReminder(contactId, transactionId, amount, notifications);
      if (mounted) context.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save entry')),
      );
    }
  }

  Future<void> _syncReminder(
    String contactId,
    String transactionId,
    int amount,
    NotificationService notifications,
  ) async {
    if (_dueDate == null) {
      await notifications.cancel(transactionId);
      return;
    }
    final contact = await ref.read(repositoryProvider).getContact(contactId);
    final when = DateTime(
      _dueDate!.year,
      _dueDate!.month,
      _dueDate!.day,
      9,
    );
    await notifications.scheduleDueReminder(
      id: transactionId,
      title: 'Payment due',
      body: '${formatMoney(amount)} with ${contact?.name ?? 'contact'} — '
          '${dueLabel(_dueDate!)}',
      when: when,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit entry')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit entry' : 'New entry')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'receivable',
                  label: Text('You gave'),
                  icon: Icon(Icons.south_west),
                ),
                ButtonSegment(
                  value: 'payable',
                  label: Text('You got'),
                  icon: Icon(Icons.north_east),
                ),
              ],
              selected: {_direction},
              onSelectionChanged: (selection) =>
                  setState(() => _direction = selection.first),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [CurrencyInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
              ),
              validator: (value) {
                if (parseMoneyToPaise(value ?? '') <= 0) {
                  return 'Enter an amount greater than zero';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              tileColor:
                  Theme.of(context).colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.4,
                      ),
              leading: const Icon(Icons.event_outlined),
              title: const Text('Entry date'),
              subtitle: Text(formatDate(_entryDate)),
              trailing: const Icon(Icons.edit_outlined),
              onTap: _pickEntryDate,
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Add due date'),
              subtitle: Text(
                _dueDate == null ? 'No reminder' : formatDate(_dueDate!),
              ),
              value: _dueDate != null,
              onChanged: (enabled) => setState(
                () => _dueDate =
                    enabled ? DateTime.now().add(const Duration(days: 7)) : null,
              ),
            ),
            if (_dueDate != null)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Due date'),
                subtitle: Text(
                  '${formatDate(_dueDate!)} • ${dueLabel(_dueDate!)}',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: _pickDueDate,
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isEdit ? 'Save changes' : 'Add entry'),
            ),
          ],
        ),
      ),
    );
  }
}

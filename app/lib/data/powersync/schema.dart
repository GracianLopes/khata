import 'package:powersync/powersync.dart';

/// Device-local profile. Never synced: display name and phone stay on the
/// device, and the phone number is also available from the auth session.
final profilesTable = Table.localOnly('profiles', [
  Column.text('name'),
  Column.text('phone'),
  Column.text('currency'),
  Column.text('created_at'),
  Column.text('updated_at'),
]);

final contactsTable = Table(
  'contacts',
  [
    Column.text('user_id'),
    Column.text('name'),
    Column.text('phone_e164'),
    Column.text('email'),
    Column.text('notes'),
    Column.text('avatar_path'),
    Column.text('created_at'),
    Column.text('updated_at'),
    Column.text('deleted_at'),
  ],
  indexes: [
    Index.ascending('contacts_user', ['user_id']),
  ],
);

final transactionsTable = Table(
  'ledger_transactions',
  [
    Column.text('user_id'),
    Column.text('contact_id'),
    Column.text('direction'),
    Column.integer('amount_minor'),
    Column.text('note'),
    Column.text('entry_date'),
    Column.text('due_date'),
    Column.text('client_id'),
    Column.text('created_at'),
    Column.text('updated_at'),
    Column.text('deleted_at'),
  ],
  indexes: [
    Index.ascending('ledger_transactions_user', ['user_id']),
    Index.ascending('ledger_transactions_contact', ['contact_id']),
    Index.ascending('ledger_transactions_entry_date', ['entry_date']),
    Index.ascending('ledger_transactions_due_date', ['due_date']),
  ],
);

final paymentsTable = Table(
  'payments',
  [
    Column.text('user_id'),
    Column.text('transaction_id'),
    Column.integer('amount_minor'),
    Column.text('paid_at'),
    Column.text('method'),
    Column.text('note'),
    Column.text('created_at'),
    Column.text('deleted_at'),
  ],
  indexes: [
    Index.ascending('payments_user', ['user_id']),
    Index.ascending('payments_transaction', ['transaction_id']),
  ],
);

final attachmentsTable = Table(
  'attachments',
  [
    Column.text('user_id'),
    Column.text('transaction_id'),
    Column.text('contact_id'),
    Column.text('kind'),
    Column.text('local_path'),
    Column.text('remote_path'),
    Column.text('mime'),
    Column.integer('size_bytes'),
    Column.text('sha256'),
    Column.text('created_at'),
    Column.text('deleted_at'),
  ],
  indexes: [
    Index.ascending('attachments_user', ['user_id']),
    Index.ascending('attachments_transaction', ['transaction_id']),
  ],
);

final reminderLogsTable = Table(
  'reminder_logs',
  [
    Column.text('user_id'),
    Column.text('transaction_id'),
    Column.text('channel'),
    Column.text('sent_at'),
  ],
  indexes: [
    Index.ascending('reminder_logs_user', ['user_id']),
    Index.ascending('reminder_logs_transaction', ['transaction_id']),
  ],
);

final khataSchema = Schema([
  profilesTable,
  contactsTable,
  transactionsTable,
  paymentsTable,
  attachmentsTable,
  reminderLogsTable,
]);

/// Tables that carry a `user_id` and participate in sync.
const syncedTables = [
  'contacts',
  'ledger_transactions',
  'payments',
  'attachments',
  'reminder_logs',
];

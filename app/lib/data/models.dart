// Plain row models. Rows come back from SQLite as `Map<String, Object?>`
// (sqlite3's `Row` already implements `Map<String, dynamic>`), so each model
// exposes a `fromRow` constructor instead of relying on generated code.

String? _str(Map<String, Object?> row, String key) => row[key] as String?;

int _int(Map<String, Object?> row, String key) =>
    (row[key] as num?)?.toInt() ?? 0;

int? _intOrNull(Map<String, Object?> row, String key) =>
    (row[key] as num?)?.toInt();

DateTime _date(Map<String, Object?> row, String key) =>
    DateTime.parse(row[key] as String);

DateTime? _dateOrNull(Map<String, Object?> row, String key) {
  final value = row[key] as String?;
  return value == null ? null : DateTime.parse(value);
}

/// Device-local account holder.
class User {
  const User({
    required this.id,
    required this.name,
    this.phone,
    this.currency = 'INR',
    required this.createdAt,
    required this.updatedAt,
  });

  factory User.fromRow(Map<String, Object?> row) => User(
        id: row['id'] as String,
        name: _str(row, 'name') ?? '',
        phone: _str(row, 'phone'),
        currency: _str(row, 'currency') ?? 'INR',
        createdAt: _date(row, 'created_at'),
        updatedAt: _date(row, 'updated_at'),
      );

  final String id;
  final String name;
  final String? phone;
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// A person you owe money to, or who owes you money.
class Contact {
  const Contact({
    required this.id,
    this.userId,
    required this.name,
    this.phoneE164,
    this.email,
    this.notes,
    this.avatarPath,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory Contact.fromRow(Map<String, Object?> row) => Contact(
        id: row['id'] as String,
        userId: _str(row, 'user_id'),
        name: row['name'] as String,
        phoneE164: _str(row, 'phone_e164'),
        email: _str(row, 'email'),
        notes: _str(row, 'notes'),
        avatarPath: _str(row, 'avatar_path'),
        createdAt: _date(row, 'created_at'),
        updatedAt: _date(row, 'updated_at'),
        deletedAt: _dateOrNull(row, 'deleted_at'),
      );

  final String id;
  final String? userId;
  final String name;
  final String? phoneE164;
  final String? email;
  final String? notes;
  final String? avatarPath;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

/// An immutable ledger entry. [direction] is 'receivable' (you gave, they owe
/// you) or 'payable' (you received, you owe them).
class LedgerTransaction {
  const LedgerTransaction({
    required this.id,
    this.userId,
    required this.contactId,
    required this.direction,
    required this.amountMinor,
    this.note,
    required this.entryDate,
    this.dueDate,
    this.clientId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  factory LedgerTransaction.fromRow(Map<String, Object?> row) =>
      LedgerTransaction(
        id: row['id'] as String,
        userId: _str(row, 'user_id'),
        contactId: row['contact_id'] as String,
        direction: row['direction'] as String,
        amountMinor: _int(row, 'amount_minor'),
        note: _str(row, 'note'),
        entryDate: _date(row, 'entry_date'),
        dueDate: _dateOrNull(row, 'due_date'),
        clientId: _str(row, 'client_id'),
        createdAt: _date(row, 'created_at'),
        updatedAt: _date(row, 'updated_at'),
        deletedAt: _dateOrNull(row, 'deleted_at'),
      );

  final String id;
  final String? userId;
  final String contactId;
  final String direction;
  final int amountMinor;
  final String? note;
  final DateTime entryDate;
  final DateTime? dueDate;
  final String? clientId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isReceivable => direction == 'receivable';
}

/// An immutable settlement payment applied against a ledger entry.
class Payment {
  const Payment({
    required this.id,
    this.userId,
    required this.transactionId,
    required this.amountMinor,
    required this.paidAt,
    this.method,
    this.note,
    required this.createdAt,
    this.deletedAt,
  });

  factory Payment.fromRow(Map<String, Object?> row) => Payment(
        id: row['id'] as String,
        userId: _str(row, 'user_id'),
        transactionId: row['transaction_id'] as String,
        amountMinor: _int(row, 'amount_minor'),
        paidAt: _date(row, 'paid_at'),
        method: _str(row, 'method'),
        note: _str(row, 'note'),
        createdAt: _date(row, 'created_at'),
        deletedAt: _dateOrNull(row, 'deleted_at'),
      );

  final String id;
  final String? userId;
  final String transactionId;
  final int amountMinor;
  final DateTime paidAt;
  final String? method;
  final String? note;
  final DateTime createdAt;
  final DateTime? deletedAt;
}

/// A bill attached to a transaction or a contact (image / pdf).
class Attachment {
  const Attachment({
    required this.id,
    this.userId,
    this.transactionId,
    this.contactId,
    required this.kind,
    this.localPath,
    this.remotePath,
    this.mime,
    this.sizeBytes,
    this.sha256,
    required this.createdAt,
    this.deletedAt,
  });

  factory Attachment.fromRow(Map<String, Object?> row) => Attachment(
        id: row['id'] as String,
        userId: _str(row, 'user_id'),
        transactionId: _str(row, 'transaction_id'),
        contactId: _str(row, 'contact_id'),
        kind: row['kind'] as String,
        localPath: _str(row, 'local_path'),
        remotePath: _str(row, 'remote_path'),
        mime: _str(row, 'mime'),
        sizeBytes: _intOrNull(row, 'size_bytes'),
        sha256: _str(row, 'sha256'),
        createdAt: _date(row, 'created_at'),
        deletedAt: _dateOrNull(row, 'deleted_at'),
      );

  final String id;
  final String? userId;
  final String? transactionId;
  final String? contactId;
  final String kind;
  final String? localPath;
  final String? remotePath;
  final String? mime;
  final int? sizeBytes;
  final String? sha256;
  final DateTime createdAt;
  final DateTime? deletedAt;
}

/// Audit trail of reminders sent to the counterparty.
class ReminderLog {
  const ReminderLog({
    required this.id,
    this.userId,
    required this.transactionId,
    required this.channel,
    required this.sentAt,
  });

  factory ReminderLog.fromRow(Map<String, Object?> row) => ReminderLog(
        id: row['id'] as String,
        userId: _str(row, 'user_id'),
        transactionId: row['transaction_id'] as String,
        channel: row['channel'] as String,
        sentAt: _date(row, 'sent_at'),
      );

  final String id;
  final String? userId;
  final String transactionId;
  final String channel;
  final DateTime sentAt;
}

/// A contact together with their aggregated ledger balances (in paise).
class ContactBalance {
  const ContactBalance({
    required this.contact,
    required this.receivableMinor,
    required this.payableMinor,
  });

  final Contact contact;
  final int receivableMinor;
  final int payableMinor;

  /// Positive => they owe you ("You will get"); negative => you owe them.
  int get netMinor => receivableMinor - payableMinor;

  bool get isSettled => netMinor == 0;
  bool get isReceivable => netMinor > 0;
  bool get isPayable => netMinor < 0;
  int get absNetMinor => netMinor.abs();
}

class TransactionWithOutstanding {
  const TransactionWithOutstanding({
    required this.transaction,
    required this.paidMinor,
  });

  final LedgerTransaction transaction;
  final int paidMinor;

  int get outstandingMinor {
    final value = transaction.amountMinor - paidMinor;
    return value < 0 ? 0 : value;
  }

  bool get isSettled => outstandingMinor == 0;
}

class DueItem {
  const DueItem({
    required this.transaction,
    required this.contactName,
    required this.contactPhone,
    required this.paidMinor,
  });

  final LedgerTransaction transaction;
  final String contactName;
  final String? contactPhone;
  final int paidMinor;

  int get outstandingMinor {
    final value = transaction.amountMinor - paidMinor;
    return value < 0 ? 0 : value;
  }
}

class ActivityItem {
  const ActivityItem({
    required this.transaction,
    required this.contactName,
    required this.paidMinor,
  });

  final LedgerTransaction transaction;
  final String contactName;
  final int paidMinor;

  int get outstandingMinor {
    final value = transaction.amountMinor - paidMinor;
    return value < 0 ? 0 : value;
  }
}

class HomeSummary {
  const HomeSummary({
    required this.receivableMinor,
    required this.payableMinor,
  });

  final int receivableMinor;
  final int payableMinor;

  int get netMinor => receivableMinor - payableMinor;
}

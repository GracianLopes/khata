import 'dart:io';

import 'package:powersync/powersync.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';
import 'powersync/schema.dart';

/// Read/write access to the local ledger (backed by PowerSync SQLite).
///
/// All balance math is done in SQL so totals stay consistent and reactive.
class LedgerRepository {
  LedgerRepository(this.db, {this.currentUserId});

  final PowerSyncDatabase db;
  final String? Function()? currentUserId;
  final _uuid = const Uuid();

  String? get _userId => currentUserId?.call();

  static const _paidSubquery = '''
SELECT transaction_id, SUM(amount_minor) AS paid
FROM payments WHERE deleted_at IS NULL
GROUP BY transaction_id''';

  static const _balanceSubquery = '''
SELECT t.contact_id AS contact_id,
  SUM(CASE WHEN t.direction = 'receivable'
      THEN MAX(t.amount_minor - COALESCE(p.paid, 0), 0) ELSE 0 END) AS receivable,
  SUM(CASE WHEN t.direction = 'payable'
      THEN MAX(t.amount_minor - COALESCE(p.paid, 0), 0) ELSE 0 END) AS payable
FROM ledger_transactions t
LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
WHERE t.deleted_at IS NULL
GROUP BY t.contact_id''';

  static const _txnTables = ['ledger_transactions', 'payments'];
  static const _contactTables = ['contacts', 'ledger_transactions', 'payments'];

  // -------------------------------------------------------------- primitives

  static String _iso(DateTime value) {
    final u = value.toUtc();
    final y = u.year.toString().padLeft(4, '0');
    final mo = u.month.toString().padLeft(2, '0');
    final d = u.day.toString().padLeft(2, '0');
    final h = u.hour.toString().padLeft(2, '0');
    final mi = u.minute.toString().padLeft(2, '0');
    final s = u.second.toString().padLeft(2, '0');
    final ms = u.millisecond.toString().padLeft(3, '0');
    return '$y-$mo-${d}T$h:$mi:$s.${ms}Z';
  }

  static String _nowIso() => _iso(DateTime.now());

  static String _dayIso(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Stream<List<T>> _watchList<T>(
    String sql,
    List<Object?> parameters,
    List<String> tables,
    T Function(Map<String, Object?> row) map,
  ) {
    return db
        .watch(sql, parameters: parameters, triggerOnTables: tables)
        .map((rs) => rs.map((row) => map(row)).toList(growable: false));
  }

  Stream<T?> _watchSingle<T>(
    String sql,
    List<Object?> parameters,
    List<String> tables,
    T Function(Map<String, Object?> row) map,
  ) {
    return db
        .watch(sql, parameters: parameters, triggerOnTables: tables)
        .map((rs) => rs.isEmpty ? null : map(rs.first));
  }

  Future<T?> _getSingle<T>(
    String sql,
    List<Object?> parameters,
    T Function(Map<String, Object?> row) map,
  ) async {
    final row = await db.getOptional(sql, parameters);
    return row == null ? null : map(row);
  }

  Future<List<T>> _getAll<T>(
    String sql,
    List<Object?> parameters,
    T Function(Map<String, Object?> row) map,
  ) async {
    final rows = await db.getAll(sql, parameters);
    return rows.map((row) => map(row)).toList(growable: false);
  }

  // ---------------------------------------------------------------- profile

  Future<void> ensureProfile() async {
    final existing = await db.getOptional('SELECT id FROM profiles LIMIT 1');
    if (existing != null) return;
    final now = _nowIso();
    await db.execute(
      'INSERT INTO profiles (id, name, phone, currency, created_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      ['local', '', null, 'INR', now, now],
    );
  }

  Stream<User?> watchProfile() =>
      _watchSingle('SELECT * FROM profiles LIMIT 1', const [], ['profiles'],
          User.fromRow);

  Future<void> updateProfile({String? name, String? phone}) async {
    final current = await db.getOptional('SELECT * FROM profiles LIMIT 1');
    final newName = name ?? (current?['name'] as String?) ?? '';
    final newPhone = phone ?? (current?['phone'] as String?);
    await db.execute(
      'UPDATE profiles SET name = ?, phone = ?, updated_at = ?',
      [newName, newPhone, _nowIso()],
    );
  }

  // --------------------------------------------------------------- contacts

  Stream<List<ContactBalance>> watchContactsWithBalance({String query = ''}) {
    final q = query.trim();
    final sql = '''
SELECT c.*, COALESCE(b.receivable, 0) AS receivable_minor,
  COALESCE(b.payable, 0) AS payable_minor
FROM contacts c
LEFT JOIN ($_balanceSubquery) b ON b.contact_id = c.id
WHERE c.deleted_at IS NULL
${q.isEmpty ? '' : 'AND (c.name LIKE ? OR c.phone_e164 LIKE ?)'}
ORDER BY c.name COLLATE NOCASE''';
    final parameters = q.isEmpty
        ? const <Object?>[]
        : <Object?>['%$q%', '%$q%'];
    return _watchList(sql, parameters, _contactTables, _toContactBalance);
  }

  Stream<ContactBalance?> watchContact(String id) {
    final sql = '''
SELECT c.*, COALESCE(b.receivable, 0) AS receivable_minor,
  COALESCE(b.payable, 0) AS payable_minor
FROM contacts c
LEFT JOIN ($_balanceSubquery) b ON b.contact_id = c.id
WHERE c.id = ? AND c.deleted_at IS NULL''';
    return _watchSingle(sql, [id], _contactTables, _toContactBalance);
  }

  ContactBalance _toContactBalance(Map<String, Object?> row) => ContactBalance(
        contact: Contact.fromRow(row),
        receivableMinor: (row['receivable_minor'] as num).toInt(),
        payableMinor: (row['payable_minor'] as num).toInt(),
      );

  Future<Contact?> getContact(String id) => _getSingle(
        'SELECT * FROM contacts WHERE id = ?',
        [id],
        Contact.fromRow,
      );

  Future<String> addContact({
    required String name,
    String? phone,
    String? notes,
  }) async {
    final id = _uuid.v4();
    final now = _nowIso();
    await db.execute(
      'INSERT INTO contacts (id, user_id, name, phone_e164, notes, created_at, '
      'updated_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
      [id, _userId, name, phone, notes, now, now],
    );
    return id;
  }

  Future<void> updateContact(
    String id, {
    required String name,
    String? phone,
    String? notes,
  }) async {
    await db.execute(
      'UPDATE contacts SET name = ?, phone_e164 = ?, notes = ?, updated_at = ? '
      'WHERE id = ?',
      [name, phone, notes, _nowIso(), id],
    );
  }

  Future<void> deleteContact(String id) async {
    final now = _nowIso();
    await db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE contacts SET deleted_at = ?, updated_at = ? WHERE id = ?',
        [now, now, id],
      );
      await tx.execute(
        'UPDATE ledger_transactions SET deleted_at = ?, updated_at = ? '
        'WHERE contact_id = ?',
        [now, now, id],
      );
    });
  }

  // ----------------------------------------------------------- transactions

  Stream<List<TransactionWithOutstanding>> watchContactTransactions(
    String contactId,
  ) {
    final sql = '''
SELECT t.*, COALESCE(p.paid, 0) AS paid_minor
FROM ledger_transactions t
LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
WHERE t.contact_id = ? AND t.deleted_at IS NULL
ORDER BY t.entry_date DESC, t.created_at DESC''';
    return _watchList(sql, [contactId], _txnTables, _toTransaction);
  }

  Stream<TransactionWithOutstanding?> watchTransaction(String id) {
    final sql = '''
SELECT t.*, COALESCE(p.paid, 0) AS paid_minor
FROM ledger_transactions t
LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
WHERE t.id = ? AND t.deleted_at IS NULL''';
    return _watchSingle(sql, [id], _txnTables, _toTransaction);
  }

  TransactionWithOutstanding _toTransaction(Map<String, Object?> row) =>
      TransactionWithOutstanding(
        transaction: LedgerTransaction.fromRow(row),
        paidMinor: (row['paid_minor'] as num).toInt(),
      );

  Future<LedgerTransaction?> getTransaction(String id) => _getSingle(
        'SELECT * FROM ledger_transactions WHERE id = ?',
        [id],
        LedgerTransaction.fromRow,
      );

  Future<String> addTransaction({
    required String contactId,
    required String direction,
    required int amountMinor,
    required DateTime entryDate,
    String? note,
    DateTime? dueDate,
  }) async {
    final id = _uuid.v4();
    final now = _nowIso();
    await db.execute(
      'INSERT INTO ledger_transactions (id, user_id, contact_id, direction, '
      'amount_minor, note, entry_date, due_date, client_id, created_at, '
      'updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        _userId,
        contactId,
        direction,
        amountMinor,
        note,
        _dayIso(entryDate),
        dueDate == null ? null : _dayIso(dueDate),
        _uuid.v4(),
        now,
        now,
      ],
    );
    return id;
  }

  Future<void> updateTransaction(
    String id, {
    required String direction,
    required int amountMinor,
    required DateTime entryDate,
    String? note,
    DateTime? dueDate,
  }) async {
    await db.execute(
      'UPDATE ledger_transactions SET direction = ?, amount_minor = ?, '
      'entry_date = ?, due_date = ?, note = ?, updated_at = ? WHERE id = ?',
      [
        direction,
        amountMinor,
        _dayIso(entryDate),
        dueDate == null ? null : _dayIso(dueDate),
        note,
        _nowIso(),
        id,
      ],
    );
  }

  Future<void> deleteTransaction(String id) async {
    final now = _nowIso();
    await db.execute(
      'UPDATE ledger_transactions SET deleted_at = ?, updated_at = ? '
      'WHERE id = ?',
      [now, now, id],
    );
  }

  // --------------------------------------------------------------- payments

  Stream<List<Payment>> watchPayments(String transactionId) {
    return _watchList(
      'SELECT * FROM payments WHERE transaction_id = ? AND deleted_at IS NULL '
      'ORDER BY paid_at ASC',
      [transactionId],
      const ['payments'],
      Payment.fromRow,
    );
  }

  Future<void> addPayment({
    required String transactionId,
    required int amountMinor,
    DateTime? paidAt,
    String? method,
    String? note,
  }) async {
    await db.execute(
      'INSERT INTO payments (id, user_id, transaction_id, amount_minor, '
      'paid_at, method, note, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      [
        _uuid.v4(),
        _userId,
        transactionId,
        amountMinor,
        _dayIso(paidAt ?? DateTime.now()),
        method,
        note,
        _nowIso(),
      ],
    );
  }

  Future<void> deletePayment(String id) async {
    await db.execute(
      'UPDATE payments SET deleted_at = ? WHERE id = ?',
      [_nowIso(), id],
    );
  }

  // ------------------------------------------------------------- aggregates

  Stream<HomeSummary> watchHomeSummary() {
    final sql = '''
SELECT
  COALESCE(SUM(CASE WHEN net > 0 THEN net ELSE 0 END), 0) AS total_receivable,
  COALESCE(SUM(CASE WHEN net < 0 THEN -net ELSE 0 END), 0) AS total_payable
FROM (
  SELECT c.id AS id,
    COALESCE(SUM(CASE WHEN t.direction = 'receivable'
        THEN MAX(t.amount_minor - COALESCE(p.paid, 0), 0) ELSE 0 END), 0)
    - COALESCE(SUM(CASE WHEN t.direction = 'payable'
        THEN MAX(t.amount_minor - COALESCE(p.paid, 0), 0) ELSE 0 END), 0) AS net
  FROM contacts c
  LEFT JOIN ledger_transactions t
    ON t.contact_id = c.id AND t.deleted_at IS NULL
  LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
  WHERE c.deleted_at IS NULL
  GROUP BY c.id
)''';
    return _watchList(sql, const [], _contactTables, (row) => HomeSummary(
          receivableMinor: (row['total_receivable'] as num).toInt(),
          payableMinor: (row['total_payable'] as num).toInt(),
        )).map((rows) => rows.first);
  }

  Stream<List<ActivityItem>> watchRecent({int limit = 8}) {
    final sql = '''
$_activitySelect
ORDER BY t.created_at DESC
LIMIT ?''';
    return _watchList(sql, [limit], _contactTables, _toActivity);
  }

  Future<List<ActivityItem>> fetchAllActivity() => _getAll(
        '$_activitySelect\nORDER BY t.entry_date DESC, t.created_at DESC',
        const [],
        _toActivity,
      );

  static const _activitySelect = '''
SELECT t.*, c.name AS contact_name, COALESCE(p.paid, 0) AS paid_minor
FROM ledger_transactions t
JOIN contacts c ON c.id = t.contact_id AND c.deleted_at IS NULL
LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
WHERE t.deleted_at IS NULL''';

  ActivityItem _toActivity(Map<String, Object?> row) => ActivityItem(
        transaction: LedgerTransaction.fromRow(row),
        contactName: row['contact_name'] as String,
        paidMinor: (row['paid_minor'] as num).toInt(),
      );

  Stream<List<DueItem>> watchDues() {
    final sql = '''
SELECT t.*, c.name AS contact_name, c.phone_e164 AS contact_phone,
  COALESCE(p.paid, 0) AS paid_minor
FROM ledger_transactions t
JOIN contacts c ON c.id = t.contact_id AND c.deleted_at IS NULL
LEFT JOIN ($_paidSubquery) p ON p.transaction_id = t.id
WHERE t.deleted_at IS NULL AND t.due_date IS NOT NULL
  AND (t.amount_minor - COALESCE(p.paid, 0)) > 0
ORDER BY t.due_date ASC''';
    return _watchList(sql, const [], _contactTables, (row) => DueItem(
          transaction: LedgerTransaction.fromRow(row),
          contactName: row['contact_name'] as String,
          contactPhone: row['contact_phone'] as String?,
          paidMinor: (row['paid_minor'] as num).toInt(),
        ));
  }

  // ------------------------------------------------------------ attachments

  Stream<List<Attachment>> watchAttachments(String transactionId) {
    return _watchList(
      'SELECT * FROM attachments WHERE transaction_id = ? AND deleted_at IS NULL '
      'ORDER BY created_at ASC',
      [transactionId],
      const ['attachments'],
      Attachment.fromRow,
    );
  }

  Future<String> addAttachment({
    required String kind,
    required String localPath,
    String? transactionId,
    String? contactId,
    String? mime,
    int? sizeBytes,
    String? sha256,
    String? remotePath,
  }) async {
    final id = _uuid.v4();
    await db.execute(
      'INSERT INTO attachments (id, user_id, transaction_id, contact_id, kind, '
      'local_path, remote_path, mime, size_bytes, sha256, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        _userId,
        transactionId,
        contactId,
        kind,
        localPath,
        remotePath,
        mime,
        sizeBytes,
        sha256,
        _nowIso(),
      ],
    );
    return id;
  }

  Future<void> setAttachmentRemotePath(String id, String remotePath) async {
    await db.execute(
      'UPDATE attachments SET remote_path = ? WHERE id = ?',
      [remotePath, id],
    );
  }

  Future<void> deleteAttachment(String id) async {
    await db.execute(
      'UPDATE attachments SET deleted_at = ? WHERE id = ?',
      [_nowIso(), id],
    );
  }

  // --------------------------------------------------------------- reminders

  Future<void> logReminder({
    required String transactionId,
    required String channel,
  }) async {
    await db.execute(
      'INSERT INTO reminder_logs (id, user_id, transaction_id, channel, sent_at) '
      'VALUES (?, ?, ?, ?, ?)',
      [_uuid.v4(), _userId, transactionId, channel, _nowIso()],
    );
  }

  // ------------------------------------------------------------------ sync

  /// Assigns rows created while signed out to [userId] before the first sync.
  Future<void> claimLocalRows(String userId) async {
    for (final table in syncedTables) {
      await db.execute(
        'UPDATE $table SET user_id = ? WHERE user_id IS NULL',
        [userId],
      );
    }
  }

  // ----------------------------------------------------------------- export

  Future<String> exportCsv(Directory directory) async {
    final items = await fetchAllActivity();
    final buffer = StringBuffer()
      ..writeln(
        'Date,Contact,Direction,Amount (INR),Paid (INR),Outstanding (INR),'
        'Due Date,Note',
      );
    for (final item in items) {
      final t = item.transaction;
      buffer.writeln(
        [
          _csv(formatIsoDate(t.entryDate)),
          _csv(item.contactName),
          _csv(t.direction == 'receivable' ? 'You gave' : 'You got'),
          _csv((t.amountMinor / 100).toStringAsFixed(2)),
          _csv((item.paidMinor / 100).toStringAsFixed(2)),
          _csv((item.outstandingMinor / 100).toStringAsFixed(2)),
          _csv(t.dueDate == null ? '' : formatIsoDate(t.dueDate!)),
          _csv(t.note ?? ''),
        ].join(','),
      );
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${directory.path}/khata_export_$stamp.csv');
    await file.writeAsString(buffer.toString());
    return file.path;
  }

  static String formatIsoDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String _csv(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}

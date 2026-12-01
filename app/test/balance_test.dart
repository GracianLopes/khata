import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khata/data/ledger_repository.dart';
import 'package:khata/data/powersync/schema.dart';
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late LedgerRepository repo;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('khata_test');
    db = PowerSyncDatabase(
      schema: khataSchema,
      path: '${tempDir.path}/test.db',
    );
    await db.initialize();
    repo = LedgerRepository(db);
    await repo.ensureProfile();
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('summary splits receivable and payable', () async {
    final asha = await repo.addContact(name: 'Asha');
    final bala = await repo.addContact(name: 'Bala');

    await repo.addTransaction(
      contactId: asha,
      direction: 'receivable',
      amountMinor: 100000,
      entryDate: DateTime(2026, 1, 1),
    );
    await repo.addTransaction(
      contactId: bala,
      direction: 'payable',
      amountMinor: 40000,
      entryDate: DateTime(2026, 1, 1),
    );

    final summary = await repo.watchHomeSummary().first;
    expect(summary.receivableMinor, 100000);
    expect(summary.payableMinor, 40000);
    expect(summary.netMinor, 60000);
  });

  test('payments reduce outstanding until settled', () async {
    final contact = await repo.addContact(name: 'Chitra');
    final transactionId = await repo.addTransaction(
      contactId: contact,
      direction: 'receivable',
      amountMinor: 50000,
      entryDate: DateTime(2026, 2, 1),
    );

    await repo.addPayment(transactionId: transactionId, amountMinor: 20000);
    var summary = await repo.watchHomeSummary().first;
    expect(summary.receivableMinor, 30000);

    await repo.addPayment(transactionId: transactionId, amountMinor: 30000);
    summary = await repo.watchHomeSummary().first;
    expect(summary.receivableMinor, 0);
  });

  test('deleted transactions are excluded from balances', () async {
    final contact = await repo.addContact(name: 'Dev');
    final transactionId = await repo.addTransaction(
      contactId: contact,
      direction: 'payable',
      amountMinor: 75000,
      entryDate: DateTime(2026, 3, 1),
    );

    expect((await repo.watchHomeSummary().first).payableMinor, 75000);

    await repo.deleteTransaction(transactionId);
    expect((await repo.watchHomeSummary().first).payableMinor, 0);
  });

  test('contact balance nets opposite directions', () async {
    final contact = await repo.addContact(name: 'Esha');

    await repo.addTransaction(
      contactId: contact,
      direction: 'receivable',
      amountMinor: 30000,
      entryDate: DateTime(2026, 4, 1),
    );
    await repo.addTransaction(
      contactId: contact,
      direction: 'payable',
      amountMinor: 10000,
      entryDate: DateTime(2026, 4, 2),
    );

    final balances = await repo.watchContactsWithBalance().first;
    final balance = balances.singleWhere((b) => b.contact.id == contact);
    expect(balance.netMinor, 20000);
    expect(balance.isReceivable, isTrue);
  });
}

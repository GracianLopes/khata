import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import 'app_config.dart';
import 'data/ledger_repository.dart';
import 'data/models.dart';
import 'data/services/attachment_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/reminder_service.dart';

/// Overridden in `main()` with the opened database.
final dbProvider = Provider<PowerSyncDatabase>((ref) {
  throw UnimplementedError('dbProvider must be overridden in main()');
});

final authStateProvider = StreamProvider<AuthState?>((ref) {
  if (!AppConfig.cloudEnabled) {
    return Stream<AuthState?>.value(null);
  }
  return Supabase.instance.client.auth.onAuthStateChange.map<AuthState?>(
    (state) => state,
  );
});

final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).value?.session?.user.id,
);

final syncStatusProvider = StreamProvider<SyncStatus>(
  (ref) => ref.watch(dbProvider).statusStream,
);

final repositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(
    ref.watch(dbProvider),
    currentUserId: () => ref.read(currentUserIdProvider),
  ),
);

final attachmentServiceProvider =
    Provider<AttachmentService>((ref) => AttachmentService());

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService.instance);

final reminderServiceProvider =
    Provider<ReminderService>((ref) => ReminderService());

final profileProvider = StreamProvider<User?>(
  (ref) => ref.watch(repositoryProvider).watchProfile(),
);

final homeSummaryProvider = StreamProvider<HomeSummary>(
  (ref) => ref.watch(repositoryProvider).watchHomeSummary(),
);

final recentActivityProvider = StreamProvider<List<ActivityItem>>(
  (ref) => ref.watch(repositoryProvider).watchRecent(),
);

final duesProvider = StreamProvider<List<DueItem>>(
  (ref) => ref.watch(repositoryProvider).watchDues(),
);

final contactsProvider =
    StreamProvider.family<List<ContactBalance>, String>(
  (ref, query) =>
      ref.watch(repositoryProvider).watchContactsWithBalance(query: query),
);

final contactProvider = StreamProvider.family<ContactBalance?, String>(
  (ref, id) => ref.watch(repositoryProvider).watchContact(id),
);

final contactTransactionsProvider =
    StreamProvider.family<List<TransactionWithOutstanding>, String>(
  (ref, id) =>
      ref.watch(repositoryProvider).watchContactTransactions(id),
);

final transactionProvider =
    StreamProvider.family<TransactionWithOutstanding?, String>(
  (ref, id) => ref.watch(repositoryProvider).watchTransaction(id),
);

final paymentsProvider = StreamProvider.family<List<Payment>, String>(
  (ref, id) => ref.watch(repositoryProvider).watchPayments(id),
);

final attachmentsProvider = StreamProvider.family<List<Attachment>, String>(
  (ref, id) => ref.watch(repositoryProvider).watchAttachments(id),
);

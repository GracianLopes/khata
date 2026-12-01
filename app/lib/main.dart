import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_config.dart';
import 'data/ledger_repository.dart';
import 'data/powersync/schema.dart';
import 'data/powersync/sync_service.dart';
import 'data/services/notification_service.dart';
import 'providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();

  if (AppConfig.cloudEnabled) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    );
  }

  final support = await getApplicationSupportDirectory();
  final database = PowerSyncDatabase(
    schema: khataSchema,
    path: p.join(support.path, 'khata.db'),
  );
  await database.initialize();

  final repository = LedgerRepository(database);
  await repository.ensureProfile();

  if (AppConfig.cloudEnabled) {
    final sync = SyncService(database, repository);
    await sync.start();
  }

  runApp(
    ProviderScope(
      overrides: [dbProvider.overrideWithValue(database)],
      child: const KhataApp(),
    ),
  );
}

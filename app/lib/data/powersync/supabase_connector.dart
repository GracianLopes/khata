import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Bridges PowerSync to Supabase: hands PowerSync the current Supabase access
/// token and pushes local CRUD mutations into Postgres.
class SupabaseConnector implements Authenticator, MutationUploader {
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<String> resolveCredentials(Future<void> abortSignal) async {
    final session = _client.auth.currentSession;
    if (session == null) return '';
    return session.accessToken;
  }

  @override
  void invalidateCredentials() {
    // Supabase refreshes tokens itself; nothing to evict here.
  }

  @override
  Future<void> upload(PowerSyncDatabase db, Future<void> abortSignal) async {
    // Drain the queue: the SDK may call upload once per loop, but draining
    // here keeps latency low when many edits were made offline.
    while (true) {
      final transaction = await db.getNextCrudTransaction();
      if (transaction == null) return;

      for (final entry in transaction.crud) {
        final table = _client.from(entry.table);
        switch (entry.op) {
          case UpdateType.put:
            await table.upsert({...?entry.opData, 'id': entry.id});
          case UpdateType.patch:
            await table.update(entry.opData ?? const {}).eq('id', entry.id);
          case UpdateType.delete:
            await table.delete().eq('id', entry.id);
        }
      }

      await transaction.complete();
    }
  }
}

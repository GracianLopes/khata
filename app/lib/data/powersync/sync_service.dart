import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app_config.dart';
import '../ledger_repository.dart';
import 'supabase_connector.dart';

/// Keeps the PowerSync connection in step with the Supabase auth state.
///
/// Local rows created while signed out have a NULL `user_id`; they are claimed
/// on first sign-in and then uploaded.
class SyncService {
  SyncService(this.db, this.repository);

  final PowerSyncDatabase db;
  final LedgerRepository repository;
  final _connector = SupabaseConnector();

  StreamSubscription<AuthState>? _subscription;
  String? _userId;

  Future<void> start() async {
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      _onAuthState,
      onError: (Object error, StackTrace stack) {
        debugPrint('Auth state error: $error');
      },
    );
  }

  Future<void> _onAuthState(AuthState state) async {
    final session = state.session;
    if (session == null) {
      if (_userId == null) return;
      _userId = null;
      await db.disconnectAndClear();
      await repository.ensureProfile();
      return;
    }

    final userId = session.user.id;
    if (userId == _userId) return;
    _userId = userId;

    await repository.claimLocalRows(userId);
    await _connect();
  }

  Future<void> _connect() async {
    try {
      await db.connect(
        connector: ConnectRequest(
          endpoint: AppConfig.powerSyncUrl,
          authenticator: _connector,
          uploader: _connector,
        ),
      );
    } catch (error) {
      debugPrint('PowerSync connect failed: $error');
    }
  }

  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  void dispose() {
    _subscription?.cancel();
  }
}

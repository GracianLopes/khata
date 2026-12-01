/// Build-time configuration. Pass values with `--dart-define`.
///
/// When any value is missing the app runs fully local-only: no login is
/// required and sync/attachments are disabled.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String powerSyncUrl = String.fromEnvironment('POWERSYNC_URL');

  static bool get cloudEnabled =>
      supabaseUrl.isNotEmpty &&
      supabasePublishableKey.isNotEmpty &&
      powerSyncUrl.isNotEmpty;
}

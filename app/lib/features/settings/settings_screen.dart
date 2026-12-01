import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app_config.dart';
import '../../core/utils.dart';
import '../../providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    final userId = ref.watch(currentUserIdProvider);
    final syncStatus = ref.watch(syncStatusProvider).value;
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          ListTile(
            leading: CircleAvatar(
              child: Text(initials(profile?.name ?? 'You')),
            ),
            title: Text(
              (profile?.name.isNotEmpty ?? false)
                  ? profile!.name
                  : 'Set up your profile',
            ),
            subtitle: Text(profile?.phone ?? 'Add your name and phone number'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/profile'),
          ),
          const Divider(),
          const _SectionLabel('Account & sync'),
          ..._accountTiles(context, ref, userId: userId, status: syncStatus),
          const Divider(),
          const _SectionLabel('Notifications'),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Enable notifications'),
            subtitle: const Text('Get reminded when entries are due'),
            onTap: () => _enableNotifications(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.notification_add_outlined),
            title: const Text('Send a test notification'),
            onTap: () => _testNotification(context, ref),
          ),
          const Divider(),
          const _SectionLabel('Data'),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Export as CSV'),
            subtitle: const Text('Save every entry to a file'),
            onTap: () => _export(context, ref),
          ),
          const Divider(),
          const _SectionLabel('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Khata'),
            subtitle: Text('Private ledger • All amounts in INR'),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Your ledger is private'),
            subtitle: Text(
              AppConfig.cloudEnabled
                  ? 'Synced entries are visible only to your account.'
                  : 'Your data stays on this device.',
              style: muted,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _accountTiles(
    BuildContext context,
    WidgetRef ref, {
    required String? userId,
    required SyncStatus? status,
  }) {
    if (!AppConfig.cloudEnabled) {
      return const [
        ListTile(
          leading: Icon(Icons.cloud_off_outlined),
          title: Text('Cloud sync unavailable'),
          subtitle: Text('This build has no cloud configuration.'),
        ),
      ];
    }
    if (userId == null) {
      return [
        ListTile(
          leading: const Icon(Icons.cloud_upload_outlined),
          title: const Text('Sign in to sync'),
          subtitle: const Text('Back up your khata and use it on other devices'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/auth'),
        ),
      ];
    }
    final phone = ref.watch(authStateProvider).value?.session?.user.phone;
    return [
      ListTile(
        leading: const Icon(Icons.cloud_done_outlined),
        title: Text(phone ?? 'Signed in'),
        subtitle: Text(_syncLabel(context, status)),
      ),
      ListTile(
        leading: const Icon(Icons.logout),
        title: const Text('Sign out'),
        subtitle: const Text('Unsynced changes on this device are removed'),
        onTap: () => _confirmSignOut(context, ref),
      ),
    ];
  }

  String _syncLabel(BuildContext context, SyncStatus? status) {
    if (status == null) return 'Connecting…';
    if (status.uploading) return 'Uploading changes…';
    if (status.downloading) return 'Downloading changes…';
    if (!status.connected) return 'Offline — changes are saved locally';
    final last = status.lastSyncedAt;
    if (last == null) return 'Connected';
    return 'Synced ${TimeOfDay.fromDateTime(last.toLocal()).format(context)}';
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Entries that have not synced yet will be removed from this device. '
          'Everything already synced stays safe in your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out')),
      );
    }
  }

  Future<void> _enableNotifications(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await ref.read(notificationServiceProvider).requestPermissions();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Notification permission requested'),
      ),
    );
  }

  Future<void> _testNotification(BuildContext context, WidgetRef ref) async {
    final notifications = ref.read(notificationServiceProvider);
    await notifications.requestPermissions();
    notifications.showNow(
      id: 'test-notification',
      title: 'Khata',
      body: 'Reminders are working.',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Test notification sent')),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final path = await ref.read(repositoryProvider).exportCsv(directory);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Export ready'),
          content: SelectableText('Saved to:\n$path'),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: path));
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('Copy path'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not export data')),
      );
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

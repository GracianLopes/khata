import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Thin wrapper around flutter_local_notifications for due-date reminders.
///
/// Scheduling is unsupported on the Linux desktop implementation, so all
/// scheduling calls become no-ops there.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _windowsGuid = '9a1f4c2e-3b7d-4e6a-8c1f-2d5b7a9e0c3f';
  static const _channelId = 'due_reminders';
  static const _channelName = 'Due reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
      macOS: DarwinInitializationSettings(),
      linux: LinuxInitializationSettings(defaultActionName: 'Open'),
      windows: WindowsInitializationSettings(
        appName: 'Khata',
        appUserModelId: 'com.harshpro.khata',
        guid: _windowsGuid,
      ),
    );
    try {
      await _plugin.initialize(settings: settings);
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> requestPermissions() async {
    if (!_ready) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
      final macos = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      await macos?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // Permission prompts are best-effort.
    }
  }

  Future<void> showNow({
    required String id,
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: _notificationId(id),
        title: title,
        body: body,
        notificationDetails: _details,
      );
    } catch (_) {
      // Ignore presentation failures.
    }
  }

  Future<void> scheduleDueReminder({
    required String id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    if (!_ready || Platform.isLinux) return;
    if (!when.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: _notificationId(id),
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // Scheduling is best-effort; the in-app due list still works.
    }
  }

  Future<void> cancel(String id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _notificationId(id));
    } catch (_) {
      // Ignore.
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Reminders for ledger due dates',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
    linux: LinuxNotificationDetails(),
    windows: WindowsNotificationDetails(),
  );

  static int _notificationId(String value) => value.hashCode & 0x7fffffff;
}

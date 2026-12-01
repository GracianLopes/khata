import 'package:url_launcher/url_launcher.dart';

/// Opens the device's WhatsApp / SMS / dialer apps with a pre-filled message.
/// No messages are sent automatically — the user confirms in the target app.
class ReminderService {
  Future<bool> sendWhatsApp({
    required String phone,
    required String message,
  }) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> sendSms({
    required String phone,
    required String message,
  }) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri(
      scheme: 'sms',
      path: digits,
      queryParameters: {'body': message},
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<bool> call({required String phone}) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return launchUrl(
      Uri(scheme: 'tel', path: digits),
      mode: LaunchMode.externalApplication,
    );
  }
}

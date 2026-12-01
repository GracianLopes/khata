import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Phone + OTP sign-in. Signing in enables cloud backup and multi-device sync;
/// the app stays fully usable while signed out.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();

  bool _useEmail = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  SupabaseClient get _auth => Supabase.instance.client;

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String? _normalisedPhone() {
    var digits = _phoneController.text.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    if (digits.length >= 8) return '+$digits';
    return null;
  }

  String? _normalisedEmail() {
    final email = _emailController.text.trim();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    return valid ? email : null;
  }

  Future<void> _sendCode() async {
    final phone = _useEmail ? null : _normalisedPhone();
    final email = _useEmail ? _normalisedEmail() : null;
    if (phone == null && email == null) {
      setState(
        () => _error = _useEmail
            ? 'Enter a valid email address'
            : 'Enter a valid phone number',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (email != null) {
        await _auth.auth.signInWithOtp(email: email);
      } else {
        await _auth.auth.signInWithOtp(phone: phone);
      }
      if (!mounted) return;
      setState(() => _codeSent = true);
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not send the code. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final phone = _useEmail ? null : _normalisedPhone();
    final email = _useEmail ? _normalisedEmail() : null;
    final token = _otpController.text.trim();
    if ((phone == null && email == null) || token.length < 4) {
      setState(() => _error = 'Enter the code you received');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (email != null) {
        // A brand-new address gets the "confirm signup" token (type signup),
        // an existing one gets a magic-link token (type email). Try both so
        // either template works without changing project settings.
        try {
          await _auth.auth.verifyOTP(
            email: email,
            token: token,
            type: OtpType.email,
          );
        } on AuthException {
          await _auth.auth.verifyOTP(
            email: email,
            token: token,
            type: OtpType.signup,
          );
        }
      } else {
        await _auth.auth.verifyOTP(
          phone: phone,
          token: token,
          type: OtpType.sms,
        );
      }
      if (!mounted) return;
      Navigator.of(context).maybePop();
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not verify the code.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(
              Icons.cloud_done_outlined,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Back up your ledger',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Sign in with your phone number or email to sync your khata '
              'across devices. Your data is only visible to you.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Phone'),
                  icon: Icon(Icons.phone_outlined),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Email'),
                  icon: Icon(Icons.mail_outlined),
                ),
              ],
              selected: {_useEmail},
              onSelectionChanged: _busy || _codeSent
                  ? null
                  : (selection) => setState(() {
                        _useEmail = selection.first;
                        _error = null;
                      }),
            ),
            const SizedBox(height: 16),
            if (_useEmail)
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enabled: !_codeSent && !_busy,
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              )
            else
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                enabled: !_codeSent && !_busy,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  hintText: '98765 43210',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
            if (_codeSent) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                autofocus: true,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'One-time code',
                  prefixIcon: Icon(Icons.password_outlined),
                  counterText: '',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : (_codeSent ? _verify : _sendCode),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_codeSent ? 'Verify code' : 'Send code'),
            ),
            if (_codeSent) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _codeSent = false;
                          _otpController.clear();
                          _error = null;
                        }),
                child: const Text('Use a different account'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

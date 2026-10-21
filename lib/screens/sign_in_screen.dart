import 'package:flutter/material.dart';

import '../league/league_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/form_bits.dart';

/// Email + one-time code. Step 1 sends the code, step 2 checks it.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.repository, this.onPersonal});

  final LeagueRepository repository;

  /// Opens the on-device sheet without signing in.
  final VoidCallback? onPersonal;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _emailLooksValid {
    final email = _email.text.trim();
    return email.contains('@') && email.contains('.') && !email.contains(' ');
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on LeagueException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (!_emailLooksValid) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    await _run(() async {
      await widget.repository.sendCode(_email.text);
      if (mounted) setState(() => _codeSent = true);
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length < 6) {
      setState(() => _error = 'Enter the 6-digit code from the email.');
      return;
    }
    await _run(() => widget.repository.verifyCode(_email.text, code));
  }

  @override
  Widget build(BuildContext context) {
    return PickrPage(
      title: 'Sign in',
      showBack: false,
      child: ListView(
        children: [
          Text(
            _codeSent
                ? 'We emailed a 6-digit code to ${_email.text.trim()}.'
                : "Enter your email and we'll send you a sign-in code. "
                      'No password needed.',
            key: const Key('sign-in-help'),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          if (!_codeSent) ...[
            PickrField(
              key: const Key('email-field'),
              controller: _email,
              label: 'Email',
              keyboardType: TextInputType.emailAddress,
              onSubmitted: (_) => _sendCode(),
            ),
            const SizedBox(height: 16),
            PickrButton(
              key: const Key('send-code'),
              label: 'Send code',
              busy: _busy,
              onPressed: _sendCode,
            ),
          ] else ...[
            PickrField(
              key: const Key('code-field'),
              controller: _code,
              label: 'Code',
              keyboardType: TextInputType.number,
              maxLength: 10,
              autofocus: true,
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 16),
            PickrButton(
              key: const Key('verify-code'),
              label: 'Sign in',
              busy: _busy,
              onPressed: _verify,
            ),
            TextButton(
              key: const Key('change-email'),
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _codeSent = false;
                      _code.clear();
                      _error = null;
                    }),
              child: const Text(
                'Use a different email',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ],
          PickrError(_error),
          if (widget.onPersonal != null) ...[
            const SizedBox(height: 24),
            TextButton(
              key: const Key('personal-sheet-signed-out'),
              onPressed: widget.onPersonal,
              child: const Text(
                'Use the personal sheet without signing in',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

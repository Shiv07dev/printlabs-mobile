// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../data/local_store.dart';

class PasswordRecovery extends StatefulWidget {
  const PasswordRecovery({
    super.key,
    required this.store,
    required this.initialEmail,
  });

  final Store store;
  final String initialEmail;

  @override
  State<PasswordRecovery> createState() => _PasswordRecoveryState();
}

class _PasswordRecoveryState extends State<PasswordRecovery> {
  late final email = TextEditingController(text: widget.initialEmail);
  final code = TextEditingController();
  final password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool sent = false;
  bool busy = false;
  bool obscure = true;
  String? error;

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (sent) {
        await widget.store.request('POST', '/auth/reset', {
          'email': email.text.trim(),
          'code': code.text.trim(),
          'password': password.text,
        });
        if (mounted) Navigator.pop(context, true);
      } else {
        await widget.store.request('POST', '/auth/recovery', {
          'email': email.text.trim(),
        });
        if (mounted) setState(() => sent = true);
      }
    } catch (failure) {
      if (mounted)
        setState(
          () => error = failure.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: tileIcon(Icons.lock_outline),
            ),
            gap(24),
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey(sent),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading(
                    sent ? 'Set a new password' : 'Forgot your password?',
                  ),
                  gap(8),
                  Text(
                    sent
                        ? 'If your address is registered, a reset code will arrive by email. It expires in 15 minutes.'
                        : 'Enter your account email to receive a reset code.',
                  ),
                  gap(22),
                  if (!sent)
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) => value?.contains('@') == true
                          ? null
                          : 'Enter your email address.',
                    )
                  else ...[
                    TextFormField(
                      controller: code,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: 'Reset code',
                      ),
                      validator: (value) => value?.trim().length == 32
                          ? null
                          : 'Enter the code from your email.',
                    ),
                    gap(12),
                    TextFormField(
                      controller: password,
                      obscureText: obscure,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        labelText: 'New password',
                        helperText: 'Use at least 10 characters.',
                        suffixIcon: IconButton(
                          tooltip: obscure ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => obscure = !obscure),
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) => (value?.length ?? 0) >= 10
                          ? null
                          : 'Use at least 10 characters.',
                    ),
                  ],
                ],
              ),
            ),
            if (error != null) ...[
              gap(12),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            gap(22),
            full(
              busy
                  ? 'Please wait…'
                  : sent
                  ? 'Save password'
                  : 'Send reset code',
              busy ? null : submit,
            ),
            if (sent)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        sent = false;
                        error = null;
                      }),
                child: const Text(
                  'Use another email or request a new code',
                  style: TextStyle(color: violet),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

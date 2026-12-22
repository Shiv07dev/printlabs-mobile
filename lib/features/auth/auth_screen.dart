// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/privacy_link.dart';
import '../../data/local_store.dart';
import '../home/home_screen.dart';
import 'password_recovery.dart';

class Auth extends StatefulWidget {
  const Auth({
    super.key,
    required this.store,
    required this.toggle,
    this.initiallyAuthenticated = false,
  });
  final Store store;
  final VoidCallback toggle;
  final bool initiallyAuthenticated;

  @override
  State<Auth> createState() => _AuthState();
}

class _AuthState extends State<Auth> {
  String audience = 'Customer';
  bool signup = false;
  bool hide = true;
  bool hideConfirm = true;
  bool remember = true;
  bool busy = false;
  late bool authenticated = widget.initiallyAuthenticated;
  String? error;
  final email = TextEditingController();
  final name = TextEditingController();
  final surname = TextEditingController();
  final confirm = TextEditingController();
  final pass = TextEditingController();
  final shopName = TextEditingController();
  final address = TextEditingController();

  void returnToLogin() {
    if (!mounted) return;
    pass.clear();
    confirm.clear();
    setState(() {
      authenticated = false;
      signup = false;
      busy = false;
      error = null;
    });
  }

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    surname.dispose();
    confirm.dispose();
    pass.dispose();
    shopName.dispose();
    address.dispose();
    super.dispose();
  }

  Future<void> enter() async {
    if (busy) return;
    if (!email.text.contains('@') ||
        pass.text.length < 10 ||
        (signup && (name.text.trim().isEmpty || pass.text != confirm.text)) ||
        (signup &&
            audience == 'Operator' &&
            (shopName.text.trim().length < 2 ||
                address.text.trim().length < 3))) {
      setState(
        () => error = 'Enter your email, a password of at least 10 characters and matching passwords and name if registering.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.signIn(
        email.text.trim(),
        pass.text,
        newName: signup
            ? [
                name.text.trim(),
                surname.text.trim(),
              ].where((v) => v.isNotEmpty).join(' ')
            : null,
        rememberSession: remember,
        shopName: signup && audience == 'Operator'
            ? shopName.text.trim()
            : null,
        address: signup && audience == 'Operator' ? address.text.trim() : null,
      );
      if (!mounted) return;
      pass.clear();
      confirm.clear();
      setState(() => authenticated = true);
    } catch (failure) {
      if (mounted)
        setState(
          () => error = failure.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration fieldDecoration(
    String label,
    IconData icon, {
    Widget? suffix,
  }) {
    final border = UnderlineInputBorder(
      borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
    );
    return InputDecoration(
      hintText: label,
      hintStyle: const TextStyle(fontSize: 12, color: Color(0xff888888)),
      prefixIcon: Icon(icon, size: 18),
      prefixIconConstraints: const BoxConstraints(minWidth: 31),
      suffixIcon: suffix,
      filled: false,
      border: border,
      enabledBorder: border,
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
    );
  }

  Widget field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? type,
  }) => TextField(
    controller: controller,
    keyboardType: type,
    style: const TextStyle(fontSize: 14),
    decoration: fieldDecoration(label, icon),
  );
  Widget password(
    TextEditingController controller, {
    bool confirmation = false,
  }) => TextField(
    controller: controller,
    obscureText: confirmation ? hideConfirm : hide,
    style: const TextStyle(fontSize: 14),
    onChanged: (_) => setState(() {}),
    onSubmitted: (_) => enter(),
    decoration: fieldDecoration(
      confirmation ? 'Confirm Password' : 'Password',
      Icons.lock,
      suffix: IconButton(
        tooltip: 'Show or hide password',
        onPressed: () => setState(() {
          if (confirmation) {
            hideConfirm = !hideConfirm;
          } else {
            hide = !hide;
          }
        }),
        icon: Icon(
          (confirmation ? hideConfirm : hide)
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 18,
        ),
      ),
    ),
  );
  Future<void> recover() async {
    final reset = await Navigator.push<bool>(
      context,
      slide(
        PasswordRecovery(store: widget.store, initialEmail: email.text.trim()),
      ),
    );
    if (reset == true && mounted)
      notice(context, 'Password updated. Sign in again.');
  }

  Widget modeSelector() => Container(
    height: 42,
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.onSurface),
      borderRadius: BorderRadius.circular(40),
    ),
    child: Row(
      children: [
        for (final active in [false, true])
          Expanded(
            child: Semantics(
              selected: signup == active,
              child: TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        signup = active;
                        error = null;
                      }),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  shape: const StadiumBorder(),
                  backgroundColor: signup == active
                      ? Theme.of(context).colorScheme.primary
                      : Colors.transparent,
                  foregroundColor: signup == active
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                ),
                child: Text(
                  active ? 'Sign up' : 'Login',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    if (authenticated) {
      return Home(
        store: widget.store,
        toggle: widget.toggle,
        onSessionEnded: returnToLogin,
      );
    }
    final height = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final top = keyboard || height < 650 || scale > 1.2
        ? 20.0
        : (height * (signup ? .13 : .20)).clamp(45.0, 160.0).toDouble();
    final strength = [
      pass.text.length >= 10,
      RegExp(r'[A-Za-z]').hasMatch(pass.text) &&
          RegExp(r'[0-9]').hasMatch(pass.text),
      RegExp(r'[^A-Za-z0-9]').hasMatch(pass.text),
    ].where((v) => v).length;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(24, top, 24, 24),
          children: [
            reveal(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    signup ? 'Hello!' : 'Login',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.2,
                    ),
                  ),
                  gap(4),
                  sub(
                    audience == 'Customer'
                        ? (signup ? 'Let’s start Fresh :)' : 'Welcome Back :)')
                        : audience == 'Operator'
                        ? 'Partner workspace'
                        : 'Administrator workspace',
                  ),
                ],
              ),
            ),
            gap(28),
            if (signup) ...[
              if (scale > 1.2) ...[
                field(name, 'First Name', Icons.person),
                gap(8),
                field(surname, 'Last Name', Icons.person),
              ] else
                Row(
                  children: [
                    Expanded(child: field(name, 'First Name', Icons.person)),
                    const SizedBox(width: 12),
                    Expanded(child: field(surname, 'Last Name', Icons.person)),
                  ],
                ),
              gap(12),
              if (audience == 'Operator') ...[
                field(shopName, 'Print shop name', Icons.store),
                gap(10),
                field(address, 'Shop address', Icons.location_on_outlined),
                gap(8),
                sub('Shop listing requires administrator approval.'),
                gap(10),
              ],
            ],
            field(
              email,
              'Email address',
              Icons.person,
              type: TextInputType.emailAddress,
            ),
            gap(10),
            password(pass),
            if (signup) ...[
              gap(10),
              password(confirm, confirmation: true),
              gap(10),
              for (final condition in [
                (pass.text.length >= 10, 'At least 10 characters'),
                (
                  pass.text.isNotEmpty && confirm.text == pass.text,
                  'Passwords match',
                ),
              ])
                Row(
                  children: [
                    Icon(
                      condition.$1
                          ? Icons.check_circle_outline
                          : Icons.radio_button_unchecked,
                      size: 12,
                      color: condition.$1 ? successGreen : Colors.grey,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        condition.$2,
                        style: TextStyle(
                          fontSize: 10,
                          color: condition.$1 ? successGreen : Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              gap(14),
              const Text(
                'Password Strength',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
              gap(6),
              Row(
                children: List.generate(
                  3,
                  (i) => Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(right: 3),
                      color: i < strength
                          ? (strength == 3
                                ? successGreen
                                : const Color(0xffF3A24B))
                          : const Color(0xffA1A1A1),
                    ),
                  ),
                ),
              ),
            ] else
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: busy
                        ? null
                        : () => setState(() => remember = !remember),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 38,
                          child: Checkbox(
                            value: remember,
                            onChanged: busy
                                ? null
                                : (value) =>
                                      setState(() => remember = value ?? false),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        const Text(
                          'Remember Me',
                          style: TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : recover,
                    style: TextButton.styleFrom(
                      foregroundColor: referenceBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 0),
                    ),
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            if (error != null) ...[
              gap(8),
              Text(
                error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                ),
              ),
            ],
            gap(22),
            full(
              busy
                  ? 'Connecting…'
                  : signup
                  ? 'Sign up'
                  : 'Login',
              busy ? null : enter,
            ),
            gap(30),
            Center(child: sub('Choose your workspace')),
            gap(13),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final role in ['Customer', 'Operator', 'Administrator'])
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            audience = role;
                            signup = false;
                            error = null;
                          }),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: audience == role
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 42),
                    ),
                    child: Text(
                      role == 'Operator' ? 'Partner log in' : role,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
            gap(12),
            const Center(child: PrivacyPolicyLink()),
          ],
        ),
      ),
      bottomNavigationBar: audience == 'Administrator' || keyboard
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(26, 8, 26, 22),
              child: modeSelector(),
            ),
    );
  }
}

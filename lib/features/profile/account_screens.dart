import 'dart:io';

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/privacy_link.dart';
import '../../data/local_store.dart';

class PersonalDetails extends StatefulWidget {
  const PersonalDetails({super.key, required this.store});
  final Store store;
  @override
  State<PersonalDetails> createState() => _PersonalDetailsState();
}

class _PersonalDetailsState extends State<PersonalDetails> {
  late final name = TextEditingController(text: widget.store.name);
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || name.text.trim().isEmpty) return;
    setState(() => busy = true);
    try {
      await widget.store.updateName(name.text.trim());
      if (mounted) {
        notice(context, 'Profile updated');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Personal details')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: CircleAvatar(
            radius: 42,
            backgroundColor: brandAccent,
            foregroundColor: brandInk,
            child: Text(
              widget.store.name.isEmpty
                  ? 'P'
                  : widget.store.name[0].toUpperCase(),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        gap(24),
        bold('Full name', size: 13),
        gap(8),
        TextField(
          controller: name,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'Your name'),
        ),
        gap(),
        bold('Email', size: 13),
        gap(8),
        TextFormField(
          initialValue: widget.store.email,
          readOnly: true,
          decoration: const InputDecoration(
            suffixIcon: Icon(Icons.lock_outline),
          ),
        ),
        gap(8),
        sub('Your sign-in email is read-only.'),
        gap(),
        bold('Account type', size: 13),
        gap(8),
        panel(Text(widget.store.role)),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: full(busy ? 'Saving…' : 'Save changes', busy ? null : save),
    ),
  );
}

class AccountSettings extends StatelessWidget {
  const AccountSettings({super.key, required this.store, required this.toggle});
  final Store store;
  final VoidCallback toggle;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          eyebrow('NOTIFICATIONS'),
          gap(8),
          panel(
            Column(
              children: [
                if (Platform.isAndroid && store.role == 'Customer')
                  SwitchListTile(
                    title: const Text('Order push notifications'),
                    subtitle: const Text(
                      'Important status updates, including ready for collection',
                    ),
                    value: store.pushEnabled,
                    onChanged: (value) async {
                      try {
                        await store.configurePush(value);
                      } catch (e) {
                        if (context.mounted) notice(context, e.toString());
                      }
                    },
                  )
                else
                  const ListTile(
                    title: Text('In-app order updates'),
                    subtitle: Text('Open your order to see its latest status.'),
                  ),
              ],
            ),
          ),
          gap(),
          eyebrow('APPEARANCE'),
          gap(8),
          panel(
            Column(
              children: [
                SwitchListTile(
                  title: const Text('Dark appearance'),
                  value: Theme.of(context).brightness == Brightness.dark,
                  onChanged: (_) => toggle(),
                ),
                SwitchListTile(
                  title: const Text('Reduce motion'),
                  subtitle: const Text('Disable decorative screen transitions'),
                  value: store.reduceMotion,
                  onChanged: store.setReduceMotion,
                ),
              ],
            ),
          ),
          gap(),
          eyebrow('PRIVACY'),
          gap(8),
          panel(
            const ListTile(
              title: Text('Document access'),
              subtitle: Text(
                'Files are private. Your selected print shop can download the print-ready bundle after accepting the order.',
              ),
            ),
          ),
          const PrivacyPolicyLink(),
          gap(),
          sub('Account deletion is available from your customer profile.'),
          gap(8),
          const SelectableText('Privacy and support: $privacySupportEmail'),
        ],
      ),
    ),
  );
}

class HelpCenter extends StatefulWidget {
  const HelpCenter({super.key});
  @override
  State<HelpCenter> createState() => _HelpCenterState();
}

class _HelpCenterState extends State<HelpCenter> {
  String search = '';
  String topic = 'Popular';
  static const entries = [
    (
      'Orders',
      'What is a Collection Code?',
      'It identifies your physical printed bundle. After the shop accepts your order, show or say the code at the counter. It is not an OTP.',
    ),
    (
      'Files',
      'Can I print some pages in colour and the rest in black & white?',
      'Yes. Select individual pages and choose their colour settings before selecting a print shop.',
    ),
    (
      'Payments',
      'What happens if I choose Pay at shop?',
      'The shop can print your order while it is unpaid. Pay at the counter before taking your bundle.',
    ),
    (
      'Files',
      'Do I have to convert Word files to PDF?',
      'No. You can keep the original file. PrintLabs generates a PDF preview to prepare the print bundle.',
    ),
    (
      'Orders',
      'Can I cancel an order?',
      'You can cancel a placed order before the shop accepts it. Open its details to see the available actions.',
    ),
    (
      'Account',
      'How do I reset my password?',
      'Use Forgot password on the login screen. Enter the code sent by email and set a new password.',
    ),
    (
      'Account',
      'How do I delete my account?',
      'Open your customer profile and choose Delete account. Resolve active orders first and confirm your password.',
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final matching = entries.where(
      (entry) =>
          (topic == 'Popular' || entry.$1 == topic) &&
          '${entry.$2} ${entry.$3}'.toLowerCase().contains(
            search.toLowerCase(),
          ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Help & FAQ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            onChanged: (value) => setState(() => search = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search for help',
            ),
          ),
          gap(12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in [
                  'Popular',
                  'Orders',
                  'Payments',
                  'Files',
                  'Account',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(item),
                      selected: item == topic,
                      onSelected: (_) => setState(() => topic = item),
                    ),
                  ),
              ],
            ),
          ),
          gap(12),
          panel(
            Column(
              children: [
                if (matching.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No matching help articles.'),
                  ),
                for (final entry in matching)
                  ExpansionTile(
                    title: Text(entry.$2),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(entry.$3),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          gap(),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'For a problem with a specific order, contact the selected print shop. For account, privacy or platform support, email $privacySupportEmail.',
              style: TextStyle(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

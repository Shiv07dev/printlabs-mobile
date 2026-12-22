import 'dart:io';

// Keep SDK Material types for this release.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import 'ui.dart';

const privacyPolicyUrl = '$cloudApi/privacy';
const privacySupportEmail = 'printlabs.service@gmail.com';

/// Open the published, fixed PrintLabs policy URL without adding a plugin.
/// Copying the link remains available when no browser can be opened.
class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key});

  Future<void> _open(BuildContext context) async {
    try {
      if (Platform.isAndroid) {
        await const MethodChannel('printlabs/links')
            .invokeMethod<void>('openPrivacy');
        return;
      }
      if (Platform.isWindows) {
        await Process.start('rundll32.exe', [
          'url.dll,FileProtocolHandler',
          privacyPolicyUrl,
        ], mode: ProcessStartMode.detached);
        return;
      }
    } catch (_) {
      // If a browser is unavailable, offer the same public URL for copying.
    }
    try {
      await Clipboard.setData(const ClipboardData(text: privacyPolicyUrl));
      if (context.mounted) {
        notice(context, 'Privacy policy URL copied. Open it in your browser.');
      }
    } catch (_) {
      if (context.mounted) {
        notice(context, 'Open $privacyPolicyUrl in your browser.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => _open(context),
    child: const Text('Privacy policy'),
  );
}

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/auth/password_recovery.dart';

class RecoveryStore extends Store {
  final requests = <String>[];

  @override
  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    requests.add(path);
    expect(method, 'POST');
    expect(body?['email'], 'account@example.test');
    if (path == '/auth/reset') {
      expect(body?['code'], '12345678901234567890123456789012');
      expect(body?['password'], 'a new password');
    }
    return null;
  }
}

void main() {
  testWidgets(
    'password recovery remains usable on a small screen with the keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final store = RecoveryStore();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PasswordRecovery(
                      store: store,
                      initialEmail: 'account@example.test',
                    ),
                  ),
                ),
                child: const Text('Open recovery'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open recovery'));
      await tester.pumpAndSettle();
      final request = find.text('Send reset code');
      await tester.scrollUntilVisible(
        request,
        55,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(request);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        '12345678901234567890123456789012',
      );
      await tester.enterText(find.byType(TextFormField).last, 'a new password');
      final submit = find.text('Save password');
      await tester.scrollUntilVisible(
        submit,
        55,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(store.requests, ['/auth/recovery', '/auth/reset']);
      expect(find.text('Open recovery'), findsOneWidget);
      expect(tester.takeException(), isNull);
      store.dispose();
    },
  );
}

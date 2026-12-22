// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/home/home_screen.dart';
import 'package:printlabs/features/auth/auth_screen.dart';
import 'package:printlabs/core/theme/app_theme.dart';

// Run on a machine with Flutter installed. These tests exercise initial layouts;
// they do not establish pixel-perfect equivalence or test every interaction.
void main() {
  for (final width in [320.0, 360.0, 393.0, 412.0, 430.0, 600.0, 1024.0]) {
    for (final scale in [1.0, 1.3]) {
      for (final role in ['Customer', 'Operator', 'Administrator']) {
        testWidgets('$role home at $width logical px / text $scale', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 740);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final store = Store();
          store.role = role;
          store.name = 'Ananya';
          store.orders = [
            {
              'id': 'PL10245',
              'file': 'DBMS_Unit3_Notes.pdf',
              'shop': 'Campus Print Hub',
              'status': 'READY',
              'paid': false,
              'amount': 46,
              'code': '3245',
              'pickup': 'Instant',
              'pages': [1, 2, 3],
              'colorPages': [1],
              'paper': 'A4',
              'sides': 'Double-sided',
              'copies': 1,
            },
            {
              'id': 'PL10246',
              'file': 'Practical.pdf',
              'shop': 'Campus Print Hub',
              'status': 'PLACED',
              'paid': true,
              'amount': 20,
              'pickup': 'Instant',
              'pages': [1, 2],
              'colorPages': [],
              'paper': 'A4',
              'sides': 'Single-sided',
              'copies': 1,
            },
          ];
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(false),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Home(store: store, toggle: () {}),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(ListView).first, const Offset(0, -450));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        });
      }
      testWidgets('authentication at $width / text $scale', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 650);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Auth(store: Store(), toggle: () {}),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }
}

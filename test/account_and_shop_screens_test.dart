// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/profile/account_screens.dart';
import 'package:printlabs/features/shops/shop_details.dart';
import 'package:printlabs/features/home/home_screen.dart';

class ScreenStore extends Store {
  @override
  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path.startsWith('/admin/overview'))
      return {
        'counts': [
          {
            'count': 2,
            '_id': 'COMPLETED',
            'valuePaise': 9200,
            'paidPaise': 9200,
            'refundedPaise': 0,
          },
        ],
      };
    if (method == 'PATCH' && path == '/me') return {'name': body!['name']};
    return super.request(method, path, body);
  }
}

void main() {
  for (final width in [320.0, 360.0, 393.0, 412.0, 430.0, 600.0, 1024.0]) {
    testWidgets('account, help, shop and report at $width / 130% text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ScreenStore()
        ..name = 'Ananya Rao'
        ..email = 'customer@example.test';
      for (final screen in <Widget>[
        PersonalDetails(store: store),
        AccountSettings(store: store, toggle: () {}),
        const HelpCenter(),
        ShopDetails(
          shop: {
            'name': 'Campus Print Hub',
            'address': 'Test location',
            'instant': true,
            'monoPaise': 200,
            'colorPaise': 500,
            'paperRates': {'A3': 100},
            'finishingRates': {'Staple': 50},
          },
          onSelect: () {},
        ),
        AdminReports(store: store),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(false),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.3),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: screen,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView).first, const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    });
  }
}

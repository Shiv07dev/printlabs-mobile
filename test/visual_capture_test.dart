import 'dart:io';
import 'dart:ui' as ui;

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/auth/auth_screen.dart';
import 'package:printlabs/features/auth/intro_screen.dart';
import 'package:printlabs/features/checkout/print_settings_screen.dart';
import 'package:printlabs/models/print_selection.dart';
import 'package:printlabs/services/document_service.dart';
import 'package:printlabs/features/auth/password_recovery.dart';
import 'package:printlabs/features/checkout/new_order_screen.dart';
import 'package:printlabs/features/home/home_screen.dart';
import 'package:printlabs/features/operator/collection_slots_screen.dart';
import 'package:printlabs/features/orders/order_detail_screen.dart';
import 'package:printlabs/features/profile/account_screens.dart';
import 'package:printlabs/features/shops/shop_details.dart';

class CheckoutFixtureStore extends Store {
  @override
  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path == '/operator/schedule') {
      return {
        'duration': 30,
        'capacity': 4,
        'lead': 15,
        'paused': <String>[],
        'hours': {
          for (final day in ['mon', 'tue', 'wed', 'thu', 'fri'])
            day: {'open': 540, 'close': 1260},
          'sat': {'open': 600, 'close': 1080},
          'sun': null,
        },
      };
    }
    if (path == '/quotes') {
      return {
        'totalPaise': 1200,
        'monoImpressions': 4,
        'colorImpressions': 0,
        'sheets': 4,
      };
    }
    if (path == '/admin/shops')
      return [
        {'id': 'shop-1', 'name': 'Campus Print Hub', 'approved': true},
        {'id': 'shop-2', 'name': 'City Print Studio', 'approved': false},
      ];
    if (path == '/admin/customers')
      return [
        {'name': 'Ananya Rao', 'email': 'customer@example.test'},
      ];
    if (path == '/auth/recovery') return {'accepted': true};
    return super.request(method, path, body);
  }

  @override
  Future<Map<String, dynamic>> place(Map<String, dynamic> config) async => {
    'id': 'PL10245',
    'file': 'DBMS_Unit3_Notes.pdf',
    'shop': 'Campus Print Hub',
    'status': 'PLACED',
    'paid': false,
    'amount': 12,
    'pickup': 'Instant',
    ...config,
  };
}

void main() {
  final outputDirectory = Platform.environment['PRINTLABS_SCREENSHOT_DIR'];
  final iconFontFile =
      Platform.environment['PRINTLABS_SCREENSHOT_ICON_FONT'] ??
      'build/unit_test_assets/fonts/MaterialIcons-Regular.otf';

  testWidgets('renders representative screens at 393 × 852', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    if (outputDirectory != null) {
      await tester.runAsync(() async {
        await (FontLoader('Inter')
              ..addFont(
                File('assets/fonts/Inter-Regular.ttf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              )
              ..addFont(
                File('assets/fonts/Inter-Bold.ttf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              ))
            .load();
        await (FontLoader('MaterialIcons')..addFont(
              File(iconFontFile).readAsBytes().then(ByteData.sublistView),
            ))
            .load();
      });
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = CheckoutFixtureStore()..name = 'Ananya Rao';
    final order = <String, dynamic>{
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
    };
    store.orders = [order];
    store.shops = [
      {
        'id': 'shop-1',
        'name': 'Campus Print Hub',
        'monoPaise': 200,
        'colorPaise': 500,
        'instant': true,
      },
    ];
    store.documents = [
      {'_id': 'demo-document', 'name': 'DBMS_Unit3_Notes.pdf', 'pageCount': 12},
    ];
    final captureTheme = buildTheme(false);
    final boundary = GlobalKey();

    Future<void> capture(
      String file,
      Widget? child, {
      Duration initial = const Duration(seconds: 1),
      String? tap,
    }) async {
      if (child != null) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(file),
            theme: captureTheme,
            builder: (context, child) =>
                RepaintBoundary(key: boundary, child: child),
            home: child,
          ),
        );
        await tester.pump(initial);
      }
      if (tap != null) {
        final target = tap.startsWith('nav-')
            ? find.byKey(ValueKey('customer-nav-${tap.substring(4)}'))
            : find.text(tap).last;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull, reason: file);
      if (outputDirectory != null) {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 1.5);
          try {
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(outputDirectory).create(recursive: true);
            await File('$outputDirectory/$file.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }
    }

    await capture('01-customer-login', Auth(store: store, toggle: () {}));
    await capture(
      '02-password-recovery',
      PasswordRecovery(store: store, initialEmail: ''),
    );
    await capture('03-customer-home', Home(store: store, toggle: () {}));
    await capture('04-upload', NewOrder(store: store));
    await capture('05-ready-order', OrderDetail(store: store, order: order));
    store.role = 'Operator';
    await capture('06-operator-home', Home(store: store, toggle: () {}));
    store.role = 'Administrator';
    await capture('07-administrator-home', Home(store: store, toggle: () {}));
    // Decode application illustrations and the sample document in the real
    // image decoder before capturing frames from the test rendering surface.
    final imageContext = boundary.currentContext!;
    final previewThumbnail = File('test/fixtures/print-page.png')
        .readAsBytesSync();
    await tester.runAsync(() async {
      await Future.wait([
        for (var i = 0; i < 4; i++)
          precacheImage(AssetImage('assets/intro$i.png'), imageContext),
        precacheImage(MemoryImage(previewThumbnail), imageContext),
      ]);
    });
    await tester.pump();
    await capture(
      '08-splash',
      Intro(store: store, toggle: () {}),
      initial: const Duration(milliseconds: 100),
    );
    await tester.pump(const Duration(seconds: 1));
    await capture('09-onboarding-upload', null);
    await capture('10-onboarding-customize', null, tap: 'Continue');
    await capture('11-onboarding-collection', null, tap: 'Continue');
    await capture(
      '12-registration',
      Auth(store: store, toggle: () {}),
      tap: 'Sign up',
    );
    await capture(
      '13-partner-sign-in',
      Auth(store: store, toggle: () {}),
      tap: 'Partner log in',
    );
    await capture(
      '14-staff-sign-in',
      Auth(store: store, toggle: () {}),
      tap: 'Administrator',
    );
    store.role = 'Customer';
    await capture(
      '15-documents',
      Home(store: store, toggle: () {}),
      tap: 'nav-1',
    );
    await capture('15b-customer-documents', null, tap: 'Documents');
    await capture('16-customer-orders', null, tap: 'Orders');
    await capture('17-customer-profile', null, tap: 'nav-3');
    await capture('17b-customer-settings', null, tap: 'nav-2');
    await capture(
      '18-printing',
      OrderDetail(store: store, order: {...order, 'status': 'PRINTING'}),
    );
    await capture(
      '19-collected',
      OrderDetail(
        store: store,
        order: {...order, 'status': 'COMPLETED', 'paid': true},
      ),
    );
    final thumbnail = previewThumbnail;
    final config = PrintSelection(4)..colour[1] = true;
    await capture(
      '20-print-settings',
      Scaffold(
        appBar: AppBar(title: const Text('Print settings')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PrintSettings(
              selection: config,
              thumbnails: List.filled(4, thumbnail),
              names: 'DBMS_Unit3_Notes.pdf',
              onChanged: () {},
            ),
          ],
        ),
      ),
    );
    await capture(
      '21-full-page-preview',
      PagePreview(
        index: 1,
        bytes: thumbnail,
        selection: config,
        onChanged: () {},
      ),
    );
    store.role = 'Operator';
    await capture(
      '22-operator-queue',
      Home(store: store, toggle: () {}),
      tap: 'Queue',
    );
    await capture('23-operator-orders', null, tap: 'Orders');
    await capture('24-operator-calendar', null, tap: 'Calendar');
    await capture('25-operator-shop', null, tap: 'Shop');
    store.role = 'Administrator';
    await capture(
      '26-admin-orders',
      Home(store: store, toggle: () {}),
      tap: 'Orders',
    );
    await capture('27-admin-shops', null, tap: 'Shops');
    await capture('28-admin-customers', null, tap: 'Users');
    await capture('29-admin-more', null, tap: 'More');
    store.role = 'Customer';
    await capture(
      '30-populated-upload',
      NewOrder(
        store: store,
        initialDocuments: [
          LocalDocument(
            id: 'fixture-document',
            name: 'DBMS_Unit3_Notes.pdf',
            thumbnails: List.filled(4, thumbnail),
            retained: true,
          ),
        ],
      ),
    );
    await capture('31-checkout-settings', null, tap: 'Continue');
    await capture('32-choose-shop', null, tap: 'Choose print shop');
    await capture('33-shop-selected', null, tap: 'Campus Print Hub');
    await capture('34-collection', null, tap: 'Continue to collection');
    await capture('35-order-review', null, tap: 'Review order');
    await capture('35b-payment-methods', null, tap: 'Continue');
    await capture('36-order-placed', null, tap: 'Print');
    await capture(
      '37-new-password',
      PasswordRecovery(store: store, initialEmail: 'customer@example.test'),
      tap: 'Send reset code',
    );
    store.role = 'Operator';
    await capture(
      '38-operator-collection-slots',
      CollectionSlotsScreen(store: store),
    );
    store.role = 'Customer';
    store.email = 'customer@example.test';
    await capture(
      '39-shop-details',
      ShopDetails(shop: store.shops.first, onSelect: () {}),
    );
    await capture('40-personal-details', PersonalDetails(store: store));
    await capture('41-settings', AccountSettings(store: store, toggle: () {}));
    await capture('42-help-faq', const HelpCenter());
    store.role = 'Operator';
    await capture(
      '43-accepted-order',
      OrderDetail(store: store, order: {...order, 'status': 'ACCEPTED'}),
    );
    store.role = 'Administrator';
    await capture(
      '44-admin-order-activity',
      OrderDetail(store: store, order: order),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
}

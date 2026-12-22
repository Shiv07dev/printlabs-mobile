import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/core/widgets/ui.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/home/home_screen.dart';
import 'package:printlabs/features/checkout/new_order_screen.dart';
import 'package:printlabs/services/document_service.dart';

class ReferenceFixtureStore extends Store {
  Map<String, dynamic>? placed;
  @override
  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (path == '/quotes')
      return {
        'totalPaise': 600,
        'monoImpressions': 3,
        'colorImpressions': 0,
        'sheets': 3,
      };
    if (path == '/checkout/options') return {'online': false};
    throw StateError('Unexpected fixture request: $path');
  }

  @override
  Future<Record> place(Record config) async {
    placed = config;
    return {
      'id': 'PLREFERENCE',
      'file': 'Example.pdf',
      'shop': 'Campus Print Shop',
      'status': 'PLACED',
      'amount': 6,
      'paid': false,
      'pickup': 'Instant',
    };
  }
}

void main() {
  testWidgets(
    'reference navigation: recent order cards, drawer, grid, settings and plus',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = ReferenceFixtureStore()
        ..name = 'Test Customer'
        ..orders = [
          {
            'id': 'PL1',
            'file': 'Lab Manual.docx',
            'shop': 'Campus Print Shop',
            'status': 'READY',
            'paid': false,
            'amount': 6,
            'pickup': 'Instant',
          },
        ];
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          home: Home(store: store, toggle: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recent Orders'), findsOneWidget);
      expect(find.byType(ReferenceFileTile), findsOneWidget);
      await tester.ensureVisible(find.text('Convert to PDF'));
      await tester.tap(find.text('Convert to PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Browse file'), findsOneWidget);
      expect(find.text('Choose a file'), findsOneWidget);
      expect(find.byType(BrandMark), findsWidgets);
      Navigator.of(tester.element(find.text('Browse file'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Account menu'));
      await tester.pumpAndSettle();
      expect(find.text('Sign Out'), findsOneWidget);
      await tester.tap(find.byTooltip('Close menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('customer-nav-1')));
      await tester.pumpAndSettle();
      expect(find.byType(ReferenceFileTile), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('customer-nav-2')));
      await tester.pumpAndSettle();
      expect(find.text('Payments & History'), findsOneWidget);
      await tester.tap(find.byTooltip('Upload documents'));
      await tester.pumpAndSettle();
      expect(find.text('Browse file'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'review and payment are separate screens and Print places a real order request',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = ReferenceFixtureStore()
        ..name = 'Test Customer'
        ..shops = [
          {
            'id': 'shop',
            'name': 'Campus Print Shop',
            'monoPaise': 200,
            'colorPaise': 500,
            'instant': true,
            'isOpen': true,
          },
        ];
      addTearDown(store.dispose);
      final bytes = File('test/fixtures/print-page.png').readAsBytesSync();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          home: NewOrder(
            store: store,
            initialDocuments: [
              LocalDocument(
                id: 'doc',
                name: 'Example.pdf',
                thumbnails: List.filled(3, bytes),
                retained: true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label).last);
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await tap('Continue');
      expect(find.text('Select all'), findsOneWidget);
      await tap('Choose print shop');
      await tap('Campus Print Shop');
      await tap('Continue to collection');
      await tap('Review order');
      expect(find.text('Order Details'), findsOneWidget);
      expect(store.placed, isNull);
      await tap('Continue');
      expect(find.text('Payment Methods'), findsOneWidget);
      expect(find.text('Online payment · Razorpay'), findsOneWidget);
      expect(store.placed, isNull);
      await tap('Print');
      expect(store.placed?['method'], 'OFFLINE');
      expect(store.placed?['expectedPaise'], 600);
      expect(find.text('Order Placed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

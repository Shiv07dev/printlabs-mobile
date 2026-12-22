import 'dart:io';

// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/checkout/new_order_screen.dart';
import 'package:printlabs/features/checkout/print_settings_screen.dart';
import 'package:printlabs/features/orders/order_detail_screen.dart';
import 'package:printlabs/features/orders/placed_screen.dart';
import 'package:printlabs/models/print_selection.dart';
import 'package:printlabs/services/document_service.dart';

void main() {
  for (final width in [320.0, 360.0, 393.0, 412.0, 430.0, 600.0]) {
    testWidgets(
      'checkout, preview and tracking at ${width.toInt()} px with large text and reduced motion',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 680);
        tester.view.padding = const FakeViewPadding(top: 24, bottom: 15);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetPadding);
        final thumbnail = File('test/fixtures/print-page.png')
            .readAsBytesSync();
        final store = Store();
        addTearDown(store.dispose);
        Future<void> open(Widget screen) async {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(screen.runtimeType),
              theme: buildTheme(false),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: screen,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        await open(
          NewOrder(
            store: store,
            initialDocuments: [
              LocalDocument(
                id: 'example',
                name: 'Long-assignment-name-to-check-wrapping.pdf',
                thumbnails: List.filled(4, thumbnail),
                retained: true,
              ),
            ],
          ),
        );
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final controls = find.widgetWithText(ChoiceChip, 'Uncollated');
        await tester.scrollUntilVisible(
          controls,
          130,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(controls.hitTestable(), findsOneWidget);
        await tester.tap(controls);
        await tester.pump();
        expect(tester.widget<ChoiceChip>(controls).selected, isTrue);
        expect(tester.takeException(), isNull);
        await open(
          PagePreview(
            index: 0,
            bytes: thumbnail,
            selection: PrintSelection(1),
            onChanged: () {},
          ),
        );
        await tester.tap(find.text('Colour'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final order = {
          'id': 'PL10245',
          'file': 'A lengthy populated document.pdf',
          'shop': 'Campus Print Hub',
          'status': 'READY',
          'paid': false,
          'amount': 46,
          'code': '3245',
          'pickup': 'Instant',
        };
        await open(PlacedScreen(store: store, order: order));
        await open(OrderDetail(store: store, order: order));
        await tester.drag(find.byType(ListView), const Offset(0, -325));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
}

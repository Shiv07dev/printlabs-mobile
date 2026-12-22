// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/core/widgets/printer_art.dart';
import 'package:printlabs/core/widgets/ui.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('Brand and finite progress motion, reduced=$reduced', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: [
                reveal(const BrandMark()),
                const SizedBox.square(
                  dimension: 120,
                  child: ReferencePrinter(),
                ),
                const StatusProgress(value: .6),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        closeTo(.6, .001),
      );
      expect(find.byType(BrandMark), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  }
}

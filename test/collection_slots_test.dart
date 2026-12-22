// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/operator/collection_slots_screen.dart';

class ScheduleStore extends Store {
  Record? saved;
  @override
  Future<dynamic> request(String method, String path, [Record? body]) async {
    expect(path, '/operator/schedule');
    if (method == 'PUT') {
      saved = body;
      return body;
    }
    return {
      'duration': 30,
      'lead': 15,
      'capacity': 4,
      'paused': <String>[],
      'hours': {
        for (final day in ['mon', 'tue', 'wed', 'thu', 'fri', 'sat'])
          day: {'open': 540, 'close': 1260},
        'sun': null,
      },
    };
  }
}

void main() {
  for (final width in [320.0, 393.0, 430.0]) {
    testWidgets('collection settings load and save at $width dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = ScheduleStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CollectionSlotsScreen(store: store),
                  ),
                ),
                child: const Text('Open settings'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      expect(find.text('Collection slots'), findsOneWidget);
      await tester.tap(find.text('15 min').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Increase capacity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save slots'));
      await tester.pumpAndSettle();
      expect(store.saved?['capacity'], 5);
      expect(store.saved?['duration'], 15);
      expect((store.saved?['hours'] as Map)['sun'], isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    });
  }
}

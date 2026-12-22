import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/core/theme/app_theme.dart';
import 'package:printlabs/data/local_store.dart';
import 'package:printlabs/features/auth/auth_screen.dart';
import 'package:printlabs/features/auth/intro_screen.dart';
import 'package:printlabs/features/home/home_screen.dart';

class SessionFixtureStore extends Store {
  Object? failure;
  @override
  Future<dynamic> request(String method, String path, [Record? body]) async {
    if (path == '/me') {
      if (failure != null) throw failure!;
      return {
        'name': 'Test Customer',
        'email': 'fixture@example.test',
        'role': 'Customer',
      };
    }
    if (['/shops', '/documents', '/orders'].contains(path)) return <Record>[];
    throw StateError('Unexpected fixture request: $path');
  }

  @override
  Future<void> connectEvents() async {}
}

class StartupFixtureStore extends Store {
  final pending = Completer<SessionRestoreResult>();
  bool seen;
  StartupFixtureStore({this.seen = false});
  @override
  Future<SessionRestoreResult> restoreSession() => pending.future;
  @override
  Future<bool> onboardingComplete() async => seen;
  @override
  Future<void> completeOnboarding() async {
    seen = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();

  test(
    'no persisted session is signed out; onboarding persists separately',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SessionFixtureStore();
      addTearDown(store.dispose);
      expect(await store.restoreSession(), SessionRestoreResult.signedOut);
      expect(await store.onboardingComplete(), isFalse);
      await store.completeOnboarding();
      expect(await store.onboardingComplete(), isTrue);
    },
  );

  test('temporary server errors preserve the stored session', () async {
    FlutterSecureStorage.setMockInitialValues({
      'printlabs.session': 'fixture-token',
    });
    final store = SessionFixtureStore()
      ..failure = const ApiRequestException(503, 'Waking');
    addTearDown(store.dispose);
    expect(await store.restoreSession(), SessionRestoreResult.unavailable);
    expect(await storage.read(key: 'printlabs.session'), 'fixture-token');
    expect(store.hasSession, isFalse);
  });

  test('unauthorized session is removed', () async {
    FlutterSecureStorage.setMockInitialValues({
      'printlabs.session': 'expired-fixture-token',
    });
    final store = SessionFixtureStore()
      ..failure = const ApiRequestException(401, 'Unauthorized');
    addTearDown(store.dispose);
    expect(await store.restoreSession(), SessionRestoreResult.signedOut);
    expect(await storage.read(key: 'printlabs.session'), isNull);
  });

  test('valid session restores the account', () async {
    FlutterSecureStorage.setMockInitialValues({
      'printlabs.session': 'fixture-token',
    });
    final store = SessionFixtureStore();
    addTearDown(store.dispose);
    expect(await store.restoreSession(), SessionRestoreResult.authenticated);
    expect(store.hasSession, isTrue);
    expect(store.name, 'Test Customer');
  });

  Future<void> show(WidgetTester tester, StartupFixtureStore store) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(false),
        home: Intro(store: store, toggle: () {}),
      ),
    );
  }

  testWidgets('restoring session does not flash login or onboarding', (
    tester,
  ) async {
    final store = StartupFixtureStore();
    await show(tester, store);
    expect(find.byType(StartupScreen), findsOneWidget);
    expect(find.text('Login'), findsNothing);
    expect(find.text('Upload your files'), findsNothing);
    store.pending.complete(SessionRestoreResult.authenticated);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.byType(Home), findsOneWidget);
    expect(find.text('Login'), findsNothing);
    expect(store.seen, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'first launch shows onboarding once; returning signed-out user skips it',
    (tester) async {
      final store = StartupFixtureStore();
      await show(tester, store);
      store.pending.complete(SessionRestoreResult.signedOut);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.text('Upload your files'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.byType(Auth), findsOneWidget);
      expect(store.seen, isTrue);
      await tester.pumpWidget(const SizedBox());
      final next = StartupFixtureStore(seen: store.seen);
      addTearDown(next.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(false),
          home: Intro(store: next, toggle: () {}),
        ),
      );
      next.pending.complete(SessionRestoreResult.signedOut);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.byType(Auth), findsOneWidget);
      expect(find.text('Upload your files'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('outage shows retry instead of login', (tester) async {
    final store = StartupFixtureStore();
    await show(tester, store);
    store.pending.complete(SessionRestoreResult.unavailable);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('Retry connection'), findsOneWidget);
    expect(find.text('Login'), findsNothing);
  });
}

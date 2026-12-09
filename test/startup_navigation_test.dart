import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/controllers/alarm_controller.dart';
import 'package:riserep/core/app_theme.dart';
import 'package:riserep/models/alarm.dart';
import 'package:riserep/models/exercise.dart';
import 'package:riserep/repositories/alarm_repository.dart';
import 'package:riserep/services/alarm_platform.dart';
import 'package:riserep/services/onboarding_store.dart';
import 'package:riserep/views/home_view.dart';
import 'package:riserep/views/first_run_setup_dialog.dart';
import 'package:riserep/views/onboarding_view.dart';

class StartupPlatform extends AlarmPlatform {
  @override
  bool get supported => true;
  @override
  Future<void> verificationDisplay(bool enabled) async {}
}

class StartupApp extends AlarmController {
  StartupApp(AlarmPlatform platform)
    : super(AlarmRepository(platform), platform);
  @override
  Future<void> refresh() async {
    loading = false;
    notifyListeners();
  }
}

class DelayedOnboardingStore extends OnboardingStore {
  final read = Completer<bool>();
  final setupRead = Completer<bool>();
  bool completedIntro = false;
  bool completedSetup = false;
  @override
  Future<bool> completed() async => completedIntro || await read.future;
  @override
  Future<void> complete() async {
    completedIntro = true;
  }

  @override
  Future<bool> setupCompleted() => setupRead.future;
  @override
  Future<void> completeSetup() async {
    completedSetup = true;
  }
}

void main() {
  testWidgets('an active alarm takes priority over unfinished onboarding', (
    tester,
  ) async {
    final app = StartupApp(StartupPlatform())
      ..activeAlarm = Alarm(
        id: 30,
        hour: 7,
        minute: 0,
        label: 'Wake up',
        exercise: Exercise.armRaises,
        target: 5,
        days: [],
        nextAt: DateTime(2026),
      );
    final store = DelayedOnboardingStore();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HomeView(controller: app, onboardingStore: store),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Time to rise'), findsOneWidget);
    expect(find.byType(OnboardingView), findsNothing);
    expect(find.byType(NavigationBar, skipOffstage: false), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    app.dispose();
  });

  testWidgets(
    'dashboard stays hidden through delayed checks, onboarding and permission setup',
    (tester) async {
      final app = StartupApp(StartupPlatform());
      final store = DelayedOnboardingStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeView(controller: app, onboardingStore: store),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('New alarm'), findsNothing);
      store.read.complete(false);
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingView), findsOneWidget);
      expect(find.byType(NavigationBar, skipOffstage: false), findsNothing);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      store.setupRead.complete(false);
      await tester.tap(find.text('Get started'));
      // The loading indicator remains animated beneath the setup dialog.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(store.completedIntro, true);
      expect(find.byType(FirstRunSetupDialog), findsOneWidget);
      expect(find.byType(NavigationBar, skipOffstage: false), findsNothing);
      await tester.tap(find.text('Maybe later'));
      await tester.pumpAndSettle();
      expect(store.completedSetup, true);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );

  testWidgets(
    'returning user sees dashboard only after startup checks resolve',
    (tester) async {
      final app = StartupApp(StartupPlatform());
      final store = DelayedOnboardingStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomeView(controller: app, onboardingStore: store),
        ),
      );
      store.read.complete(true);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(NavigationBar), findsNothing);
      store.setupRead.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingView), findsNothing);
      expect(find.byType(FirstRunSetupDialog), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/core/app_theme.dart';
import 'package:riserep/controllers/alarm_controller.dart';
import 'package:riserep/controllers/verification_controller.dart';
import 'package:riserep/models/alarm.dart';
import 'package:riserep/models/exercise.dart';
import 'package:riserep/models/session_record.dart';
import 'package:riserep/repositories/alarm_repository.dart';
import 'package:riserep/services/alarm_platform.dart';
import 'package:riserep/services/pose_camera_service.dart';
import 'package:riserep/views/verification_view.dart';
import 'package:riserep/widgets/completion_dialog.dart';

class TestPlatform extends AlarmPlatform {
  bool displayOff = false;
  int pinRequests = 0;
  @override
  Future<String> pinActiveAlarm() async {
    pinRequests++;
    return 'pinned';
  }

  @override
  bool get supported => true;
  @override
  Future<void> verificationDisplay(bool enabled) async {
    displayOff = !enabled;
  }
}

class TestApp extends AlarmController {
  TestApp(TestPlatform platform) : super(AlarmRepository(platform), platform);
  final records = <SessionRecord>[];
  Completer<void>? saving;
  bool failSave = false;
  int? completedAlarmId;
  bool? emergencyStop;
  @override
  Future<void> finish(Alarm alarm, int count, bool emergency) async {
    completedAlarmId = alarm.id;
    emergencyStop = emergency;
  }

  @override
  Future<void> practice(SessionRecord record) async {
    records.add(record);
    if (failSave) throw StateError('Save failed');
    await saving?.future;
  }
}

class IdleCamera extends PoseCameraService {
  @override
  Future<void> close() async {}
}

class StalledCleanup extends VerificationController {
  StalledCleanup() : super(Exercise.armRaises, 5, camera: IdleCamera()) {
    running = true;
  }
  final cleanup = Completer<void>();
  @override
  Future<void> pause() {
    running = false;
    notifyListeners();
    return cleanup.future;
  }

  void reachTarget() {
    counter.count = target;
    notifyListeners();
  }
}

Future<void> openPractice(
  WidgetTester tester,
  TestApp app,
  StalledCleanup verification, {
  Alarm? alarm,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => VerificationView(
                  app: app,
                  alarm: alarm,
                  exercise: Exercise.armRaises,
                  verificationController: verification,
                ),
              ),
            ),
            child: const Text('Open practice'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open practice'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'emergency hold records dismissal without completion celebration',
    (tester) async {
      final app = TestApp(TestPlatform());
      final verification = StalledCleanup();
      verification.cleanup.complete();
      final alarm = Alarm(
        id: 25,
        hour: 7,
        minute: 0,
        label: 'Wake up',
        exercise: Exercise.armRaises,
        target: 5,
        days: [],
        nextAt: DateTime(2026),
      );
      await openPractice(tester, app, verification, alarm: alarm);
      await tester.scrollUntilVisible(
        find.text('Emergency help'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Emergency help'));
      await tester.pumpAndSettle();
      expect(app.completedAlarmId, isNull);
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final hold = await tester.startGesture(
        tester.getCenter(find.text('Hold 5 seconds to stop')),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(app.completedAlarmId, isNull);
      await tester.pump(const Duration(seconds: 1));
      await hold.up();
      await tester.pumpAndSettle();
      expect(app.completedAlarmId, 25);
      expect(app.emergencyStop, true);
      expect(find.text('Completed!'), findsNothing);
      expect(find.text('Open practice'), findsOneWidget);
      app.dispose();
    },
  );

  testWidgets(
    'alarm blocks Back, offers pinning, and leaves after completion',
    (tester) async {
      final platform = TestPlatform();
      final app = TestApp(platform);
      final verification = StalledCleanup();
      verification.cleanup.complete();
      final alarm = Alarm(
        id: 24,
        hour: 7,
        minute: 0,
        label: 'Wake up',
        exercise: Exercise.armRaises,
        target: 5,
        days: [],
        nextAt: DateTime(2026),
      );
      await openPractice(tester, app, verification, alarm: alarm);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Time to rise'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Pin alarm screen'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Pin alarm screen'));
      await tester.pump();
      expect(platform.pinRequests, 1);
      expect(
        find.text('RiseRep is pinned until the alarm is dismissed.'),
        findsOneWidget,
      );
      verification.reachTarget();
      await tester.pumpAndSettle();
      expect(app.completedAlarmId, 24);
      expect(find.text('Completed!'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(CompletionDialog),
          matching: find.text('Back to RiseRep'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open practice'), findsOneWidget);
      app.dispose();
    },
  );

  testWidgets('practice has no alarm-pinning control', (tester) async {
    final platform = TestPlatform();
    final app = TestApp(platform);
    final verification = StalledCleanup();
    verification.cleanup.complete();
    await openPractice(tester, app, verification);
    await tester.scrollUntilVisible(
      find.text('Frames stay on your device. No video is recorded.'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Pin alarm screen'), findsNothing);
    expect(platform.pinRequests, 0);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open practice'), findsOneWidget);
    app.dispose();
  });

  for (final width in [320.0, 412.0, 800.0]) {
    testWidgets('completion content is centered at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: CompletionDialog(count: 5, target: 5, practice: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final celebration = tester.getRect(find.byType(CompletionConfetti));
      expect(celebration.center.dx, closeTo(width / 2, 0.5));
      expect(celebration.center.dy, closeTo(400, 0.5));
      for (final content in [
        find.byIcon(Icons.check_circle_rounded),
        find.text('Completed!'),
        find.text('5 / 5 reps'),
        find.text('Your practice session is saved.'),
        find.byType(FilledButton),
      ]) {
        expect(tester.getCenter(content).dx, closeTo(width / 2, 0.5));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'failed save is retried only by the user with the same session ID',
    (tester) async {
      final app = TestApp(TestPlatform())..failSave = true;
      final verification = StalledCleanup();
      verification.cleanup.complete();
      await openPractice(tester, app, verification);
      verification.reachTarget();
      await tester.pumpAndSettle();
      // Extra completion notifications must not launch repeated save attempts.
      verification.notifyListeners();
      await tester.pump();
      expect(app.records.length, 1);
      expect(find.text('Completed!'), findsNothing);
      app.failSave = false;
      final retry = find.text('Retry saving completion');
      await tester.scrollUntilVisible(
        retry,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(find.text('Completed!'), findsOneWidget);
      expect(app.records.length, 2);
      expect(app.records[0].id, app.records[1].id);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );

  testWidgets('saved practice remains usable when camera cleanup stalls', (
    tester,
  ) async {
    final platform = TestPlatform();
    final app = TestApp(platform);
    final verification = StalledCleanup();
    await openPractice(tester, app, verification);
    verification.reachTarget();
    await tester.pump();
    await tester.pump();
    expect(find.text('Completed!'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CompletionDialog),
        matching: find.text('Back to RiseRep'),
      ),
      findsOneWidget,
    );
    expect(app.records.length, 1);
    expect(app.records.single.count, 5);
    expect(platform.displayOff, true);
    expect(verification.running, false);
    await tester.tap(
      find.descendant(
        of: find.byType(CompletionDialog),
        matching: find.text('Back to RiseRep'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open practice'), findsOneWidget);
    // Finish the bounded cleanup timeout without leaving a pending timer.
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
    app.dispose();
  });

  testWidgets(
    'success appears after persistence, without waiting for cleanup',
    (tester) async {
      final app = TestApp(TestPlatform())..saving = Completer<void>();
      final verification = StalledCleanup();
      await openPractice(tester, app, verification);
      verification.reachTarget();
      await tester.pump();
      expect(find.text('Completed!'), findsNothing);
      await tester.scrollUntilVisible(
        find.byType(CircularProgressIndicator),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      app.saving!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Completed!'), findsOneWidget);
      expect(app.records.length, 1);
      verification.cleanup.complete();
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}

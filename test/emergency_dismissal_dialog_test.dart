import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/widgets/emergency_dismissal_dialog.dart';

Future<void> openEmergency(
  WidgetTester tester,
  List<bool?> results, {
  bool reducedMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              results.add(
                await showDialog<bool>(
                  context: context,
                  builder: (_) => const EmergencyDismissalDialog(),
                ),
              );
            },
            child: const Text('Open emergency'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open emergency'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('holding without acknowledgment cannot stop the alarm', (
    tester,
  ) async {
    final results = <bool?>[];
    await openEmergency(tester, results);
    final hold = await tester.startGesture(
      tester.getCenter(find.text('Hold 5 seconds to stop')),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await hold.up();
    expect(results, isEmpty);
    expect(find.text('Emergency stop'), findsOneWidget);
    await tester.tap(find.text('Continue exercise'));
    await tester.pumpAndSettle();
    expect(results, [false]);
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'requires a full uninterrupted hold, reduced motion: $reduced',
      (tester) async {
        final results = <bool?>[];
        await openEmergency(tester, results, reducedMotion: reduced);
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        final button = find.text('Hold 5 seconds to stop');
        var hold = await tester.startGesture(tester.getCenter(button));
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        await hold.up();
        await tester.pump();
        expect(results, isEmpty);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          0,
        );
        hold = await tester.startGesture(tester.getCenter(button));
        await tester.pump();
        await tester.pump(const Duration(seconds: 4));
        expect(results, isEmpty);
        await tester.pump(const Duration(seconds: 1));
        await hold.up();
        await tester.pumpAndSettle();
        expect(results, [true]);
      },
    );
  }

  testWidgets('leaving the app resets an unfinished hold', (tester) async {
    final results = <bool?>[];
    await openEmergency(tester, results);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    final hold = await tester.startGesture(
      tester.getCenter(find.text('Hold 5 seconds to stop')),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 6));
    expect(results, isEmpty);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0,
    );
    await hold.up();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
  });
}

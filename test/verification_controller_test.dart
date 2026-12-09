import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/controllers/verification_controller.dart';
import 'package:riserep/models/exercise.dart';
import 'package:riserep/models/pose_sample.dart';
import 'package:riserep/services/pose_camera_service.dart';

class ControlledCamera extends PoseCameraService {
  final entered = Completer<void>();
  final opened = Completer<bool>();
  void Function(String)? reportError;
  @override
  Future<bool> start(
    void Function(PoseSample?) onPose,
    void Function(String) onError,
  ) {
    reportError = onError;
    entered.complete();
    return opened.future;
  }

  @override
  Future<void> pause() async {}
  @override
  Future<void> close() async {}
}

void main() {
  test('pause cancels startup without returning to running state', () async {
    final camera = ControlledCamera();
    final controller = VerificationController(
      Exercise.armRaises,
      5,
      camera: camera,
    );
    final starting = controller.start();
    await camera.entered.future;
    await controller.pause();
    camera.opened.complete(true);
    await starting;
    expect(controller.running, false);
    expect(controller.starting, false);
    camera.reportError!('stale error');
    expect(controller.error, isNull);
    controller.dispose();
  });
  test(
    'disposed controller ignores late camera completion and errors',
    () async {
      final camera = ControlledCamera();
      final controller = VerificationController(
        Exercise.pushUps,
        5,
        camera: camera,
      );
      final starting = controller.start();
      await camera.entered.future;
      controller.dispose();
      camera.reportError!('late error');
      camera.opened.complete(true);
      await starting;
      expect(controller.running, false);
      expect(controller.error, isNull);
    },
  );
  test('successful startup and pause update running state', () async {
    final camera = ControlledCamera();
    final controller = VerificationController(
      Exercise.armRaises,
      5,
      camera: camera,
    );
    final starting = controller.start();
    await camera.entered.future;
    camera.opened.complete(true);
    await starting;
    expect(controller.running, true);
    await controller.pause();
    expect(controller.running, false);
    controller.dispose();
  });
}

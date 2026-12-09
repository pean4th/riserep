import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/services/pose_camera_service.dart';

const description = CameraDescription(
  name: 'test',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 90,
);

class CleanupCamera extends CameraController {
  CleanupCamera({this.stall = false})
    : super(description, ResolutionPreset.low) {
    value = CameraValue.uninitialized(description)
        .copyWith(isInitialized: true, isStreamingImages: true);
  }
  final bool stall;
  bool released = false;
  @override
  Future<void> stopImageStream() => stall
      ? Completer<void>().future
      : Future.error(StateError('stream stop failed'));
  @override
  // No native camera was initialized; record disposal without plugin calls.
  // ignore: must_call_super
  Future<void> dispose() async {
    released = true;
  }
}

void main() {
  test('camera is disposed even when stopping its stream fails', () async {
    final camera = CleanupCamera();
    final service = PoseCameraService()..camera = camera;
    await expectLater(service.pause(), throwsStateError);
    expect(camera.released, true);
    expect(service.camera, isNull);
  });
  testWidgets('stalled stream shutdown times out and still attempts disposal', (
    tester,
  ) async {
    final camera = CleanupCamera(stall: true);
    final service = PoseCameraService()..camera = camera;
    Object? error;
    final pausing = service.pause().catchError((Object e) {
      error = e;
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await pausing;
    expect(error, isA<TimeoutException>());
    expect(camera.released, true);
    expect(service.camera, isNull);
  });
}

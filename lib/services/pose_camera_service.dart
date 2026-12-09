import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../models/pose_sample.dart';

class PoseCameraService {
  PoseDetector? _detector;
  CameraController? camera;
  bool _busy = false;
  bool _closed = false;
  Future<void>? _processing;
  int _generation = 0;
  Future<void> _operations = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _operations.then((_) => action());
    _operations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<bool> start(
    void Function(PoseSample?) onPose,
    void Function(String) onError,
  ) {
    final generation = ++_generation;
    return _serialize(() => _start(generation, onPose, onError));
  }

  Future<bool> _start(
    int generation,
    void Function(PoseSample?) onPose,
    void Function(String) onError,
  ) async {
    final cameras = await availableCameras();
    if (_closed || generation != _generation) {
      return false;
    }
    if (cameras.isEmpty) {
      throw StateError('No camera is available on this device.');
    }
    final description = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );
    final next = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );
    camera = next;
    try {
      await next.initialize();
      if (_closed || generation != _generation) {
        camera = null;
        await next.dispose();
        return false;
      }
      await next.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (_closed || generation != _generation) {
        camera = null;
        await next.dispose();
        return false;
      }
      await next.startImageStream((frame) {
        if (_busy || _closed || generation != _generation) {
          return;
        }
        _busy = true;
        _processing = _process(
          frame,
          next,
          description,
          onPose,
          onError,
        ).whenComplete(() => _busy = false);
      });
      return !_closed && generation == _generation;
    } catch (_) {
      camera = null;
      await next.dispose();
      rethrow;
    }
  }

  Future<void> _process(
    CameraImage frame,
    CameraController c,
    CameraDescription d,
    void Function(PoseSample?) onPose,
    void Function(String) onError,
  ) async {
    try {
      final format = InputImageFormatValue.fromRawValue(frame.format.raw);
      if (format != InputImageFormat.nv21 || frame.planes.length != 1) {
        onError(
          'This camera format is unsupported. Try another Android device.',
        );
        return;
      }
      final rotation = InputImageRotationValue.fromRawValue(
        d.sensorOrientation,
      );
      if (rotation == null) return;
      final image = InputImage.fromBytes(
        bytes: frame.planes.first.bytes,
        metadata: InputImageMetadata(
          size: Size(frame.width.toDouble(), frame.height.toDouble()),
          rotation: rotation,
          format: format!,
          bytesPerRow: frame.planes.first.bytesPerRow,
        ),
      );
      final detector = _detector ??= PoseDetector(
        options: PoseDetectorOptions(mode: PoseDetectionMode.stream),
      );
      final poses = await detector.processImage(image);
      if (_closed || camera != c) return;
      if (poses.length != 1) {
        onPose(null);
        return;
      }
      onPose(
        PoseSample.inFrame(
          {
            for (final entry in poses.first.landmarks.entries)
              entry.key.name: BodyPoint(
                entry.value.x,
                entry.value.y,
                entry.value.likelihood,
              ),
          },
          width: (d.sensorOrientation == 90 || d.sensorOrientation == 270)
              ? frame.height.toDouble()
              : frame.width.toDouble(),
          height: (d.sensorOrientation == 90 || d.sensorOrientation == 270)
              ? frame.width.toDouble()
              : frame.height.toDouble(),
        ),
      );
    } catch (_) {
      if (!_closed && camera == c) {
        onError('Camera tracking paused. Please retry.');
      }
    }
  }

  Future<void> pause() {
    _generation++;
    return _serialize(_pause);
  }

  Future<void> _pause() async {
    final c = camera;
    camera = null;
    if (c != null) {
      try {
        // Prevent new work, drain the current detector call, then stop streaming.
        await _processing?.timeout(const Duration(seconds: 3));
        if (c.value.isStreamingImages) {
          await c.stopImageStream().timeout(const Duration(seconds: 3));
        }
      } finally {
        await c.dispose().timeout(const Duration(seconds: 3));
      }
    }
  }

  Future<void> close() async {
    _closed = true;
    try {
      await pause();
    } finally {
      await _detector?.close().timeout(const Duration(seconds: 3));
    }
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/exercise.dart';
import '../services/pose_camera_service.dart';
import '../services/repetition_counter.dart';

class VerificationController extends ChangeNotifier {
  VerificationController(
    Exercise exercise,
    this.target, {
    PoseCameraService? camera,
  }) : counter = RepetitionCounter(exercise),
       camera = camera ?? PoseCameraService();
  final int target;
  final RepetitionCounter counter;
  final PoseCameraService camera;
  bool starting = false;
  bool running = false;
  bool disposed = false;
  String? error;
  int _generation = 0;
  int get count => counter.count;
  bool get complete => count >= target;
  Future<void> start() async {
    if (starting || disposed || complete) return;
    final generation = ++_generation;
    starting = true;
    error = null;
    notifyListeners();
    try {
      await camera.pause();
      if (disposed || generation != _generation) return;
      counter.resetPartial();
      final opened = await camera.start(
        (pose) {
          if (disposed || generation != _generation || complete) return;
          error = null;
          counter.update(pose, DateTime.now());
          notifyListeners();
        },
        (message) {
          if (disposed || generation != _generation) return;
          error = message;
          counter.resetPartial();
          notifyListeners();
        },
      );
      if (!disposed && generation == _generation) running = opened;
    } catch (_) {
      if (disposed || generation != _generation) return;
      error = 'Camera unavailable. Allow camera access in Android settings, then retry.';
      running = false;
    } finally {
      starting = false;
      if (!disposed) notifyListeners();
    }
  }

  Future<void> pause() async {
    _generation++;
    running = false;
    counter.resetPartial();
    if (!disposed) notifyListeners();
    await camera.pause();
    if (!disposed) notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    _generation++;
    unawaited(
      camera.close().catchError((Object error) {
        debugPrint('RiseRep camera close failed: $error');
      }),
    );
    super.dispose();
  }
}

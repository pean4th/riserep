import 'dart:math' as math;

import '../models/exercise.dart';
import '../models/pose_sample.dart';

/// Prototype thresholds; device trials are needed to tune recognition.
class RepetitionCounter {
  RepetitionCounter(this.exercise);
  final Exercise exercise;
  int count = 0;
  int _stage = 0;
  int _stable = 0;
  String? _previousEndpoint;
  DateTime? _lastObservation;
  DateTime? _lastReliable;
  bool _trackingInterrupted = false;
  DateTime? _cycleStart;
  String? _pushUpSide;
  String feedback = 'Step into view';

  void resetPartial() {
    _stage = 0;
    _stable = 0;
    _previousEndpoint = null;
    _lastObservation = null;
    _lastReliable = null;
    _trackingInterrupted = false;
    _cycleStart = null;
    _pushUpSide = null;
  }

  int update(PoseSample? sample, DateTime now) {
    if (_lastObservation != null &&
        (now.isBefore(_lastObservation!) ||
            now.difference(_lastObservation!) > const Duration(seconds: 1))) {
      resetPartial();
    }
    if (_trackingInterrupted &&
        _lastReliable != null &&
        now.difference(_lastReliable!) > const Duration(milliseconds: 500)) {
      resetPartial();
    }
    _lastObservation = now;
    final endpoint = sample == null
        ? 'invalid'
        : exercise == Exercise.armRaises
        ? _arms(sample)
        : _pushUp(sample);
    if (endpoint == 'invalid' &&
        _stage > 0 &&
        _lastReliable != null &&
        now.difference(_lastReliable!) <= const Duration(milliseconds: 500)) {
      _trackingInterrupted = true;
      _stable = 0;
      _previousEndpoint = null;
      feedback =
          'Tracking briefly lost. ${exercise == Exercise.pushUps ? _pushTrackingHint(sample) : _armTrackingHint(sample)}';
      return count;
    }
    if (endpoint == 'invalid' || endpoint == 'alignment') {
      resetPartial();
      feedback = exercise == Exercise.pushUps
          ? endpoint == 'alignment'
                ? 'Joints detected. Keep your torso roughly horizontal and your camera-side hand below your shoulder and hip'
                : _pushTrackingHint(sample)
          : _armTrackingHint(sample);
      return count;
    }
    _lastReliable = now;
    _trackingInterrupted = false;
    if (endpoint == null) {
      _stable = 0;
      _previousEndpoint = null;
      feedback = switch ((exercise, _stage)) {
        (Exercise.armRaises, 0) => 'Begin with both arms at your sides',
        (Exercise.armRaises, 1) => 'Raise both arms overhead',
        (Exercise.armRaises, 2) => 'Lower both arms to your sides',
        (Exercise.pushUps, 0) => 'Begin in the upper push-up position',
        (Exercise.pushUps, 1) => 'Lower your body and bend your elbow',
        _ => 'Push back up and straighten your elbow',
      };
      return count;
    }
    if (endpoint != _previousEndpoint) {
      _stable = 0;
    }
    _stable++;
    _previousEndpoint = endpoint;
    // Two consecutive observations reject isolated pose spikes without
    // requiring the user to hold either endpoint.
    if (_stable < 2) {
      return count;
    }
    if (_stage == 0 && endpoint == 'start') {
      _stage = 1;
      _cycleStart = now;
      feedback = exercise == Exercise.armRaises
          ? 'Raise both arms overhead'
          : 'Lower your body and bend your elbow';
    } else if (_stage == 1 && endpoint == 'end') {
      _stage = 2;
      feedback = exercise == Exercise.armRaises
          ? 'Lower both arms to your sides'
          : 'Push back up and straighten your elbow';
    } else if (_stage == 2 && endpoint == 'start') {
      final elapsed = now.difference(_cycleStart!);
      final accepted =
          elapsed >= const Duration(milliseconds: 300) &&
          elapsed <= const Duration(seconds: 15);
      if (accepted) count++;
      _stage = 1;
      _cycleStart = now;
      feedback = accepted
          ? 'Rep counted. Keep going'
          : 'Move steadily through the full movement';
    }
    return count;
  }

  String _armTrackingHint(PoseSample? sample) {
    if (sample == null) return 'Keep your shoulders, elbows and hips in view';
    final missing = <String>[];
    for (final joint in ['Shoulder', 'Elbow', 'Hip']) {
      for (final side in ['left', 'right']) {
        if ((sample.points['$side$joint']?.confidence ?? 0) < .6) {
          missing.add('$side ${joint.toLowerCase()}');
        }
      }
    }
    if (missing.length > 3) {
      return 'Keep your shoulders, elbows and hips in view';
    }
    return missing.isEmpty
        ? 'Stand upright with both shoulders above your hips'
        : 'Keep ${missing.join(', ')} visible';
  }

  String? _arms(PoseSample s) {
    const names = [
      'leftShoulder',
      'rightShoulder',
      'leftElbow',
      'rightElbow',
      'leftHip',
      'rightHip',
    ];
    if (!s.visible(names, minimumConfidence: .6)) return 'invalid';
    final p = s.points;
    final shoulderY = (p['leftShoulder']!.y + p['rightShoulder']!.y) / 2;
    final hipY = (p['leftHip']!.y + p['rightHip']!.y) / 2;
    final torso = hipY - shoulderY;
    final shoulderX = (p['leftShoulder']!.x + p['rightShoulder']!.x) / 2;
    final hipX = (p['leftHip']!.x + p['rightHip']!.x) / 2;
    if (torso <= .0001 || (shoulderX - hipX).abs() > torso * .5) {
      return 'alignment';
    }
    bool wristVisible(String side) =>
        (p['${side}Wrist']?.confidence ?? 0) >= .6;
    bool down(String side) =>
        wristVisible(side) &&
        p['${side}Elbow']!.y > p['${side}Shoulder']!.y + torso * .25 &&
        p['${side}Wrist']!.y > p['${side}Shoulder']!.y + torso * .5;
    bool overhead(String side) {
      final shoulder = p['${side}Shoulder']!;
      final elbow = p['${side}Elbow']!;
      if (wristVisible(side)) {
        return elbow.y < shoulder.y - torso * .1 &&
            p['${side}Wrist']!.y < shoulder.y - torso * .5;
      }
      // Hands can leave a small-room camera frame at the top. Require a
      // substantially higher, upward upper arm when wrist evidence is absent.
      final rise = shoulder.y - elbow.y;
      return rise >= torso * .35 && (elbow.x - shoulder.x).abs() <= rise * 1.25;
    }

    if (down('left') && down('right')) return 'start';
    if (overhead('left') && overhead('right')) return 'end';
    return null;
  }

  static const _pushJoints = ['Shoulder', 'Elbow', 'Wrist', 'Hip'];

  double _sideConfidence(PoseSample sample, String side) => [
    for (final joint in _pushJoints)
      sample.points['$side$joint']?.confidence ?? 0,
  ].reduce(math.min);

  double _sideVisibility(PoseSample sample, String side) => [
    for (final joint in _pushJoints)
      sample.points['$side$joint']?.confidence ?? 0,
  ].reduce((a, b) => a + b);

  String _pushTrackingHint(PoseSample? sample) {
    if (sample == null) {
      return 'No body detected. Keep one shoulder, elbow, wrist and hip in view';
    }
    final side =
        _pushUpSide ??
        (_sideVisibility(sample, 'left') >= _sideVisibility(sample, 'right')
            ? 'left'
            : 'right');
    final missing = [
      for (final joint in _pushJoints)
        if ((sample.points['$side$joint']?.confidence ?? 0) < .6)
          joint.toLowerCase(),
    ];
    return 'Tracking $side side: keep your ${missing.join(', ')} clearly visible';
  }

  String? _pushUp(PoseSample s) {
    final candidates =
        [
          'left',
          'right',
        ].where((side) => _sideConfidence(s, side) >= .6).toList()..sort(
          (a, b) => _sideConfidence(s, b).compareTo(_sideConfidence(s, a)),
        );
    final side = _pushUpSide ?? (candidates.isEmpty ? null : candidates.first);
    if (side == null || _sideConfidence(s, side) < .6) return 'invalid';
    _pushUpSide = side;
    final shoulder = s.points['${side}Shoulder']!;
    final hip = s.points['${side}Hip']!;
    final wrist = s.points['${side}Wrist']!;
    final torsoWidth = (shoulder.x - hip.x).abs();
    final torsoHeight = (shoulder.y - hip.y).abs();
    final torsoLength = math.sqrt(
      torsoWidth * torsoWidth + torsoHeight * torsoHeight,
    );
    // A compact view needs the arm and hip, not legs outside the room's frame.
    // Horizontal torso and a hand below the shoulder reject upright elbow bends.
    // This verifies repetitions, not the alignment of unseen knees or ankles.
    if (torsoWidth < .0001 ||
        torsoHeight > torsoWidth * .75 ||
        wrist.y - shoulder.y < torsoLength * .1 ||
        wrist.y - hip.y < torsoLength * .1) {
      return 'alignment';
    }
    final elbowAngle = angle(
      shoulder,
      s.points['${side}Elbow']!,
      s.points['${side}Wrist']!,
    );
    if (elbowAngle >= 155) return 'start';
    if (elbowAngle <= 110) return 'end';
    return null;
  }

  static double angle(BodyPoint a, BodyPoint b, BodyPoint c) {
    final ux = a.x - b.x, uy = a.y - b.y, vx = c.x - b.x, vy = c.y - b.y;
    final length = math.sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy));
    if (length < .0001) return 0;
    return math.acos(((ux * vx + uy * vy) / length).clamp(-1.0, 1.0)) *
        180 /
        math.pi;
  }
}

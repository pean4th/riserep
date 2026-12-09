import 'package:flutter_test/flutter_test.dart';
import 'package:riserep/models/alarm.dart';
import 'package:riserep/models/exercise.dart';
import 'package:riserep/models/pose_sample.dart';
import 'package:riserep/services/repetition_counter.dart';

void main() {
  test('one-time alarm advances to tomorrow', () {
    expect(
      Alarm.nextOccurrence(7, 0, [], DateTime(2025, 1, 6, 8)),
      DateTime(2025, 1, 7, 7),
    );
  });
  test('repeating alarm selects the next configured weekday', () {
    expect(
      Alarm.nextOccurrence(7, 30, [3, 5], DateTime(2025, 1, 6, 8)),
      DateTime(2025, 1, 8, 7, 30),
    );
  });
  test('alarm settings survive serialization', () {
    final alarm = Alarm(
      id: 42,
      hour: 7,
      minute: 30,
      label: 'Morning',
      exercise: Exercise.pushUps,
      target: 12,
      days: [1, 3, 5],
      nextAt: DateTime(2025, 1, 8, 7, 30),
    );
    expect(Alarm.fromJson(alarm.toJson()).toJson(), alarm.toJson());
  });
  for (final exercise in Exercise.values) {
    final top = exercise == Exercise.pushUps ? push(false) : arms(false);
    final end = exercise == Exercise.pushUps ? push(true) : arms(true);
    test('${exercise.name}: full stable movement counts once', () {
      final counter = RepetitionCounter(exercise);
      cycle(counter, top, end);
      expect(counter.count, 1);
      observe(counter, top, 1300);
      expect(counter.count, 1);
    });
    test('${exercise.name}: fast reps do not require holding endpoints', () {
      final counter = RepetitionCounter(exercise);
      observeFast(counter, top, 0);
      observeFast(counter, end, 140);
      observeFast(counter, top, 350);
      expect(counter.count, 1);
    });
    test('${exercise.name}: repeated fast reps count once per cycle', () {
      final counter = RepetitionCounter(exercise);
      observeFast(counter, top, 0);
      observeFast(counter, end, 140);
      observeFast(counter, top, 350);
      observeFast(counter, end, 490);
      observeFast(counter, top, 700);
      expect(counter.count, 2);
    });
    test('${exercise.name}: a single opposite-position spike is rejected', () {
      final counter = RepetitionCounter(exercise);
      observeFast(counter, top, 0);
      counter.update(end, time(200));
      observeFast(counter, top, 400);
      expect(counter.count, 0);
    });
    test('${exercise.name}: single-frame endpoint spikes do not count', () {
      final counter = RepetitionCounter(exercise);
      counter.update(top, time(0));
      counter.update(end, time(400));
      counter.update(top, time(800));
      expect(counter.count, 0);
    });
    test(
      '${exercise.name}: prolonged tracking loss resets unfinished movement',
      () {
        final counter = RepetitionCounter(exercise);
        observe(counter, top, 0);
        observe(counter, end, 400);
        counter.update(null, time(650));
        counter.update(null, time(1200));
        observe(counter, top, 1400);
        expect(counter.count, 0);
        cycle(counter, top, end, 1800);
        expect(counter.count, 1);
      },
    );
    test('${exercise.name}: long frame gap cannot complete an old rep', () {
      final counter = RepetitionCounter(exercise);
      observe(counter, top, 0);
      observe(counter, end, 400);
      observe(counter, top, 2500);
      expect(counter.count, 0);
    });
    test('${exercise.name}: low-confidence landmarks are rejected', () {
      final counter = RepetitionCounter(exercise);
      PoseSample weak(PoseSample s) => PoseSample({
        for (final e in s.points.entries)
          e.key: BodyPoint(e.value.x, e.value.y, .2),
      });
      cycle(counter, weak(top), weak(end));
      expect(counter.count, 0);
    });
    test(
      '${exercise.name}: too-fast cycles are rejected without counted feedback',
      () {
        final counter = RepetitionCounter(exercise);
        observeFast(counter, top, 0);
        observeFast(counter, end, 60);
        observeFast(counter, top, 120);
        expect(counter.count, 0);
        expect(counter.feedback, isNot(contains('Rep counted')));
      },
    );
    test(
      '${exercise.name}: returning to start without reaching end is partial',
      () {
        final counter = RepetitionCounter(exercise);
        observe(counter, top, 0);
        observe(counter, top, 800);
        expect(counter.count, 0);
      },
    );
  }
  test('arm raise survives a short dropout on the way overhead', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    observe(counter, arms(false), 0);
    counter.update(null, time(250));
    expect(counter.feedback, contains('Tracking briefly lost'));
    observe(counter, arms(true), 400);
    expect(counter.feedback, 'Lower both arms to your sides');
    observe(counter, arms(false), 800);
    expect(counter.count, 1);
  });
  test('arm raise retains overhead stage through a short lowering dropout', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    observe(counter, arms(false), 0);
    observe(counter, arms(true), 400);
    counter.update(null, time(650));
    observe(counter, arms(false), 800);
    expect(counter.count, 1);
  });
  test('repeated invalid frames cannot extend the recovery window', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    observe(counter, arms(false), 0);
    for (final ms in [200, 300, 400, 500, 700]) {
      counter.update(null, time(ms));
    }
    observe(counter, arms(true), 800);
    observe(counter, arms(false), 1200);
    expect(counter.count, 0);
  });
  test('late recovery cannot complete a stale arm raise', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    observe(counter, arms(false), 0);
    observe(counter, arms(true), 400);
    counter.update(null, time(650));
    observe(counter, arms(false), 1100);
    expect(counter.count, 0);
  });
  test('tracking guidance names missing hips', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final clipped = PoseSample({
      for (final e in arms(false).points.entries)
        if (!e.key.endsWith('Hip')) e.key: e.value,
    });
    counter.update(clipped, time(0));
    expect(counter.feedback, contains('left hip'));
    expect(counter.feedback, contains('right hip'));
  });
  test('brief dropout never substitutes for an overhead position', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    observe(counter, arms(false), 0);
    counter.update(null, time(250));
    observe(counter, arms(false), 400);
    expect(counter.count, 0);
  });
  test('push-up feedback distinguishes alignment from missing joints', () {
    final counter = RepetitionCounter(Exercise.pushUps);
    final upright = PoseSample({
      'leftShoulder': const BodyPoint(.5, .2),
      'leftElbow': const BodyPoint(.5, .4),
      'leftWrist': const BodyPoint(.5, .6),
      'leftHip': const BodyPoint(.5, .6),
      'leftKnee': const BodyPoint(.5, .8),
    });
    counter.update(upright, time(0));
    expect(counter.feedback, startsWith('Joints detected.'));
    final clipped = PoseSample({...push(false).points}..remove('leftWrist'));
    counter.update(clipped, time(100));
    expect(counter.feedback, contains('left side'));
    expect(counter.feedback, contains('wrist'));
    expect(counter.feedback, isNot(contains('shoulder')));
  });
  test('push-up chooses the clearer side instead of always using left', () {
    PoseSample both(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        e.key: BodyPoint(e.value.x, e.value.y, .65),
      for (final e in push(bent).points.entries)
        e.key.replaceFirst('left', 'right'): e.value,
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    observe(counter, both(false), 0);
    final rightOnly = PoseSample({
      for (final e in push(true).points.entries)
        e.key.replaceFirst('left', 'right'): e.value,
    });
    observe(counter, rightOnly, 400);
    observe(counter, both(false), 800);
    expect(counter.count, 1);
  });
  test('push-up retains a partial rep through a brief wrist dropout', () {
    final counter = RepetitionCounter(Exercise.pushUps);
    observe(counter, push(false), 0);
    counter.update(
      PoseSample({...push(true).points}..remove('leftWrist')),
      time(250),
    );
    expect(counter.feedback, contains('Tracking briefly lost'));
    observe(counter, push(true), 400);
    observe(counter, push(false), 800);
    expect(counter.count, 1);
  });
  test('push-up dropout never substitutes for a lowered position', () {
    final counter = RepetitionCounter(Exercise.pushUps);
    observe(counter, push(false), 0);
    counter.update(null, time(250));
    observe(counter, push(false), 400);
    expect(counter.count, 0);
  });
  test('standing elbow bends never count as push-ups', () {
    PoseSample standing(bool bent) => PoseSample({
      'leftShoulder': const BodyPoint(.5, .2),
      'leftElbow': const BodyPoint(.5, .4),
      'leftWrist': bent ? const BodyPoint(.7, .4) : const BodyPoint(.5, .6),
      'leftHip': const BodyPoint(.5, .6),
      'leftAnkle': const BodyPoint(.5, .9),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, standing(false), standing(true));
    expect(counter.count, 0);
  });
  test('push-ups need body landmarks', () {
    PoseSample cropped(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        if (!e.key.endsWith('Hip') && !e.key.endsWith('Ankle')) e.key: e.value,
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, cropped(false), cropped(true));
    expect(counter.count, 0);
  });
  test('push-ups count when a knee is visible and ankle is missing', () {
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, kneePush(false), kneePush(true));
    expect(counter.count, 1);
  });
  test('ankle occlusion during lowering preserves the same repetition', () {
    final counter = RepetitionCounter(Exercise.pushUps);
    observe(counter, push(false), 0);
    observe(counter, kneePush(true, weakAnkle: true), 400);
    observe(counter, push(false), 800);
    expect(counter.count, 1);
  });
  test('mirrored knee push-ups count with no ankle', () {
    PoseSample mirrored(bool bent) => PoseSample({
      for (final e in kneePush(bent).points.entries)
        e.key.replaceFirst('left', 'right'): BodyPoint(
          1 - e.value.x,
          e.value.y,
        ),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, mirrored(false), mirrored(true));
    expect(counter.count, 1);
  });
  test('standing elbow bends still fail with knee fallback', () {
    PoseSample upright(bool bent) => PoseSample({
      'leftShoulder': const BodyPoint(.5, .2),
      'leftElbow': const BodyPoint(.5, .4),
      'leftWrist': bent ? const BodyPoint(.7, .4) : const BodyPoint(.5, .6),
      'leftHip': const BodyPoint(.5, .6),
      'leftKnee': const BodyPoint(.5, .8),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, upright(false), upright(true));
    expect(counter.count, 0);
  });
  test('low-confidence legs do not block a clearly visible arm and torso', () {
    PoseSample weak(bool bent) => PoseSample({
      ...kneePush(bent).points,
      'leftKnee': const BodyPoint(.65, .4, .2),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, weak(false), weak(true));
    expect(counter.count, 1);
  });
  test('compact push-ups count with both legs outside the frame', () {
    PoseSample noLeg(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        if (!e.key.endsWith('Ankle')) e.key: e.value,
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, noLeg(false), noLeg(true));
    expect(counter.count, 1);
  });
  test('compact push-ups still reject upright bends without legs', () {
    PoseSample upright(bool bent) => PoseSample({
      'leftShoulder': const BodyPoint(.5, .2),
      'leftElbow': const BodyPoint(.5, .4),
      'leftWrist': bent ? const BodyPoint(.7, .4) : const BodyPoint(.5, .6),
      'leftHip': const BodyPoint(.5, .6),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, upright(false), upright(true));
    expect(counter.count, 0);
  });
  test('bending forward with a hanging arm is not a supported push-up', () {
    PoseSample hanging(bool bent) =>
        PoseSample({...push(bent).points, 'leftHip': const BodyPoint(.7, .65)});
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, hanging(false), hanging(true));
    expect(counter.count, 0);
  });
  test('a steeper standing lean with cropped legs cannot count', () {
    PoseSample leaning(bool bent) => PoseSample({
      'leftShoulder': const BodyPoint(.2, .2),
      'leftElbow': const BodyPoint(.3, .4),
      'leftWrist': bent ? const BodyPoint(.5, .4) : const BodyPoint(.4, .6),
      'leftHip': const BodyPoint(.5, .6),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, leaning(false), leaning(true));
    expect(counter.count, 0);
  });
  test('compact push-ups reject a hand above the shoulder', () {
    PoseSample raised(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        e.key: BodyPoint(e.value.x, 1 - e.value.y),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, raised(false), raised(true));
    expect(counter.count, 0);
  });
  test('landmarks estimated beyond the camera image are not visible', () {
    final sample = PoseSample.inFrame(
      {
        'leftShoulder': const BodyPoint(40, 50),
        'leftHip': const BodyPoint(120, 60),
        'leftWrist': const BodyPoint(-10, 100),
        'leftKnee': const BodyPoint(100, 200),
      },
      width: 100,
      height: 200,
    );
    expect(sample.visible(['leftShoulder']), true);
    expect(sample.visible(['leftHip']), false);
    expect(sample.visible(['leftWrist']), false);
    expect(sample.visible(['leftKnee']), false);
  });
  test('mirrored push-ups count', () {
    PoseSample mirrored(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        e.key.replaceFirst('left', 'right'): BodyPoint(
          1 - e.value.x,
          e.value.y,
        ),
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    cycle(counter, mirrored(false), mirrored(true));
    expect(counter.count, 1);
  });
  test('changing tracked push-up side resets the partial rep', () {
    PoseSample right(bool bent) => PoseSample({
      for (final e in push(bent).points.entries)
        e.key.replaceFirst('left', 'right'): e.value,
    });
    final counter = RepetitionCounter(Exercise.pushUps);
    observe(counter, push(false), 0);
    observe(counter, right(true), 400);
    observe(counter, right(false), 800);
    expect(counter.count, 0);
  });
  test('shoulder-height arm raises do not count as overhead', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    cycle(counter, arms(false), arms(true, height: .3));
    expect(counter.count, 0);
  });
  test('one raised arm does not complete the movement', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final half = PoseSample({
      ...arms(false).points,
      'leftElbow': const BodyPoint(.3, .2),
      'leftWrist': const BodyPoint(.3, .05),
    });
    cycle(counter, arms(false), half);
    expect(counter.count, 0);
  });
  test(
    'overhead elbows can verify a raise when both wrists leave the frame',
    () {
      final counter = RepetitionCounter(Exercise.armRaises);
      cycle(counter, arms(false), croppedOverhead());
      expect(counter.count, 1);
    },
  );
  test('low-confidence overhead wrists can use clear elbow evidence', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final pose = PoseSample({
      ...croppedOverhead().points,
      'leftWrist': const BodyPoint(.3, .01, .2),
      'rightWrist': const BodyPoint(.7, .01, .2),
    });
    cycle(counter, arms(false), pose);
    expect(counter.count, 1);
  });
  test('one visible wrist and one cropped wrist can complete a raise', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final pose = PoseSample({
      ...croppedOverhead().points,
      'leftWrist': const BodyPoint(.3, .01),
    });
    cycle(counter, arms(false), pose);
    expect(counter.count, 1);
  });
  test('visible lowered wrists contradict overhead elbow inference', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final pose = PoseSample({
      ...croppedOverhead().points,
      'leftWrist': const BodyPoint(.3, .4),
      'rightWrist': const BodyPoint(.7, .4),
    });
    cycle(counter, arms(false), pose);
    expect(counter.count, 0);
  });
  test('cropped hands and low-confidence elbows cannot complete a raise', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final pose = PoseSample({
      ...croppedOverhead().points,
      'leftElbow': const BodyPoint(.3, .12, .2),
    });
    cycle(counter, arms(false), pose);
    expect(counter.count, 0);
  });
  test('occluded wrists with insufficient elbow elevation do not count', () {
    final counter = RepetitionCounter(Exercise.armRaises);
    final hidden = PoseSample({
      ...arms(true).points,
      'leftWrist': const BodyPoint(.3, .05, .1),
    });
    cycle(counter, arms(false), hidden);
    expect(counter.count, 0);
  });
}

DateTime time(int ms) => DateTime(2025).add(Duration(milliseconds: ms));
void observe(RepetitionCounter counter, PoseSample pose, int ms) {
  counter.update(pose, time(ms));
  counter.update(pose, time(ms + 120));
}

void cycle(
  RepetitionCounter counter,
  PoseSample start,
  PoseSample end, [
  int ms = 0,
]) {
  observe(counter, start, ms);
  observe(counter, end, ms + 400);
  observe(counter, start, ms + 800);
}

PoseSample push(bool bent) => PoseSample({
  'leftShoulder': const BodyPoint(.2, .4),
  'leftElbow': bent ? const BodyPoint(.3, .65) : const BodyPoint(.3, .5),
  'leftWrist': const BodyPoint(.4, .6),
  'leftHip': const BodyPoint(.5, .4),
  'leftAnkle': const BodyPoint(.8, .4),
});
PoseSample arms(bool raised, {double? height}) => PoseSample({
  'leftShoulder': const BodyPoint(.4, .3),
  'rightShoulder': const BodyPoint(.6, .3),
  'leftHip': const BodyPoint(.4, .6),
  'rightHip': const BodyPoint(.6, .6),
  'leftElbow': BodyPoint(.3, raised ? (height ?? .2) : .45),
  'rightElbow': BodyPoint(.7, raised ? (height ?? .2) : .45),
  'leftWrist': BodyPoint(.3, raised ? (height ?? .05) : .6),
  'rightWrist': BodyPoint(.7, raised ? (height ?? .05) : .6),
});

PoseSample kneePush(bool bent, {bool weakAnkle = false}) => PoseSample({
  for (final e in push(bent).points.entries)
    if (!e.key.endsWith('Ankle')) e.key: e.value,
  'leftKnee': const BodyPoint(.65, .4),
  if (weakAnkle) 'leftAnkle': const BodyPoint(.8, .4, .2),
});

void observeFast(RepetitionCounter counter, PoseSample pose, int ms) {
  counter.update(pose, time(ms));
  counter.update(pose, time(ms + 30));
}

PoseSample croppedOverhead() => PoseSample({
  for (final e in arms(true).points.entries)
    if (!e.key.endsWith('Wrist')) e.key: e.value,
  'leftElbow': const BodyPoint(.3, .12),
  'rightElbow': const BodyPoint(.7, .12),
});

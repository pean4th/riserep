import 'exercise.dart';

class Alarm {
  const Alarm({
    required this.id,
    required this.hour,
    required this.minute,
    this.label = 'A fresh start',
    this.exercise = Exercise.armRaises,
    this.target = 5,
    this.enabled = true,
    this.days = const [],
    required this.nextAt,
  });
  final int id;
  final int hour;
  final int minute;
  final String label;
  final Exercise exercise;
  final int target;
  final bool enabled;

  /// ISO weekdays: Monday = 1, Sunday = 7. Empty means one time.
  final List<int> days;
  final DateTime nextAt;

  Alarm copyWith({bool? enabled, DateTime? nextAt}) => Alarm(
    id: id,
    hour: hour,
    minute: minute,
    label: label,
    exercise: exercise,
    target: target,
    enabled: enabled ?? this.enabled,
    days: days,
    nextAt: nextAt ?? this.nextAt,
  );

  static DateTime nextOccurrence(
    int hour,
    int minute,
    List<int> days,
    DateTime now,
  ) {
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        hour,
        minute,
      );
      if (candidate.isAfter(now) &&
          (days.isEmpty || days.contains(candidate.weekday))) {
        return candidate;
      }
    }
    throw StateError('No next alarm time');
  }

  String get repeatLabel {
    if (days.isEmpty) {
      return 'Once';
    }
    if (days.length == 7) {
      return 'Every day';
    }
    if (days.length == 5 && [1, 2, 3, 4, 5].every(days.contains)) {
      return 'Weekdays';
    }
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days.map((d) => names[d - 1]).join(', ');
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'label': label,
    'exercise': exercise.id,
    'target': target,
    'enabled': enabled,
    'days': days,
    'nextAt': nextAt.millisecondsSinceEpoch,
  };
  factory Alarm.fromJson(Map<String, dynamic> j) => Alarm(
    id: j['id'] as int,
    hour: j['hour'] as int,
    minute: j['minute'] as int,
    label: j['label'] as String? ?? 'A fresh start',
    exercise: Exercise.fromId(j['exercise'] as String?),
    target: j['target'] as int? ?? 5,
    enabled: j['enabled'] as bool? ?? false,
    days: List<int>.from(j['days'] as List? ?? []),
    nextAt: DateTime.fromMillisecondsSinceEpoch(j['nextAt'] as int),
  );
}

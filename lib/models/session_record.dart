import 'exercise.dart';

enum SessionOutcome { completed, emergency, practice }

class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.exercise,
    required this.count,
    required this.target,
    required this.at,
    required this.outcome,
  });
  final String id;
  final Exercise exercise;
  final int count;
  final int target;
  final DateTime at;
  final SessionOutcome outcome;
  Map<String, dynamic> toJson() => {
    'id': id,
    'exercise': exercise.id,
    'count': count,
    'target': target,
    'at': at.millisecondsSinceEpoch,
    'outcome': outcome.name,
  };
  factory SessionRecord.fromJson(Map<String, dynamic> j) => SessionRecord(
    id: j['id'].toString(),
    exercise: Exercise.fromId(j['exercise'] as String?),
    count: j['count'] as int,
    target: j['target'] as int,
    at: DateTime.fromMillisecondsSinceEpoch(j['at'] as int),
    outcome: SessionOutcome.values.firstWhere(
      (o) => o.name == j['outcome'],
      orElse: () => SessionOutcome.emergency,
    ),
  );
}

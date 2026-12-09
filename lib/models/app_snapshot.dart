import 'alarm.dart';
import 'session_record.dart';

class AppSnapshot {
  const AppSnapshot({this.alarms = const [], this.history = const []});
  final List<Alarm> alarms;
  final List<SessionRecord> history;
  factory AppSnapshot.fromJson(Map<String, dynamic> j) => AppSnapshot(
    alarms: (j['alarms'] as List? ?? [])
        .map((a) => Alarm.fromJson(Map<String, dynamic>.from(a as Map)))
        .toList(),
    history: (j['history'] as List? ?? [])
        .map((a) => SessionRecord.fromJson(Map<String, dynamic>.from(a as Map)))
        .toList(),
  );
  Map<String, dynamic> toJson() => {
    'alarms': alarms.map((a) => a.toJson()).toList(),
    'history': history.map((s) => s.toJson()).toList(),
  };
}

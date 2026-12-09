import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/alarm.dart';
import '../models/app_snapshot.dart';
import '../models/session_record.dart';
import '../services/alarm_platform.dart';

class AlarmRepository {
  AlarmRepository(this.platform);
  final AlarmPlatform platform;
  late final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  static const _key = 'riserep.preview.state.v1';
  Future<AppSnapshot> load() async {
    final String? raw = platform.supported
        ? await AlarmPlatform.channel.invokeMethod<String>('loadState')
        : await _preferences.getString(_key);
    return raw == null
        ? const AppSnapshot()
        : AppSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveAlarm(Alarm alarm) async {
    if (platform.supported) {
      await AlarmPlatform.channel.invokeMethod<void>(
        'saveAlarm',
        alarm.toJson(),
      );
    } else {
      final s = await load();
      await _savePreview(
        AppSnapshot(
          alarms: [...s.alarms.where((a) => a.id != alarm.id), alarm],
          history: s.history,
        ),
      );
    }
  }

  Future<void> deleteAlarm(int id) async {
    if (platform.supported) {
      await AlarmPlatform.channel.invokeMethod<void>('deleteAlarm', id);
    } else {
      final s = await load();
      await _savePreview(
        AppSnapshot(
          alarms: s.alarms.where((a) => a.id != id).toList(),
          history: s.history,
        ),
      );
    }
  }

  Future<void> addPractice(SessionRecord record) async {
    if (platform.supported) {
      await AlarmPlatform.channel.invokeMethod<void>(
        'addPractice',
        record.toJson(),
      );
    } else {
      final s = await load();
      await _savePreview(
        AppSnapshot(
          alarms: s.alarms,
          history: [record, ...s.history].take(200).toList(),
        ),
      );
    }
  }

  Future<void> _savePreview(AppSnapshot snapshot) =>
      _preferences.setString(_key, jsonEncode(snapshot.toJson()));
}

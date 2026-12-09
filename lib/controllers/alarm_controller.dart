import 'package:flutter/foundation.dart';

import '../models/alarm.dart';
import '../models/app_snapshot.dart';
import '../models/session_record.dart';
import '../repositories/alarm_repository.dart';
import '../services/alarm_platform.dart';

class AlarmController extends ChangeNotifier {
  AlarmController(this.repository, this.platform);
  final AlarmRepository repository;
  final AlarmPlatform platform;
  AppSnapshot snapshot = const AppSnapshot();
  AlarmPermissions permissions = const AlarmPermissions();
  Alarm? activeAlarm;
  bool loading = true;
  String? error;
  bool _refreshing = false;

  List<Alarm> get alarms => [
    ...snapshot.alarms,
  ]..sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
  Alarm? get nextAlarm {
    final enabled = alarms.where((a) => a.enabled).toList()
      ..sort((a, b) => a.nextAt.compareTo(b.nextAt));
    return enabled.isEmpty ? null : enabled.first;
  }

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      snapshot = await repository.load();
      permissions = await platform.permissions();
      activeAlarm = await platform.active();
      error = null;
    } catch (_) {
      error = 'RiseRep could not load your alarms. Please try again.';
    } finally {
      loading = false;
      _refreshing = false;
      notifyListeners();
    }
  }

  Future<void> save(Alarm alarm) async {
    if (alarm.enabled && platform.supported) {
      permissions = await platform.permissions();
      if (!permissions.ready) {
        throw StateError(
          'Allow exact alarms and notifications in Settings first.',
        );
      }
    }
    await repository.saveAlarm(alarm);
    await refresh();
  }

  Future<void> toggle(Alarm alarm, bool value) => save(
    alarm.copyWith(
      enabled: value,
      nextAt: Alarm.nextOccurrence(
        alarm.hour,
        alarm.minute,
        alarm.days,
        DateTime.now(),
      ),
    ),
  );
  Future<void> delete(int id) async {
    await repository.deleteAlarm(id);
    await refresh();
  }

  Future<void> finish(Alarm alarm, int count, bool emergency) async {
    await platform.finish(alarm.id, count, emergency);
    await refresh();
  }

  Future<void> practice(SessionRecord record) async {
    await repository.addPractice(record);
    await refresh();
  }
}

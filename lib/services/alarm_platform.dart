import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/alarm.dart';

class AlarmPermissions {
  const AlarmPermissions({
    this.exact = false,
    this.notifications = false,
    this.camera = false,
    this.fullScreen = false,
  });
  final bool exact;
  final bool notifications;
  final bool camera;
  final bool fullScreen;
  bool get ready => exact && notifications;
}

class AlarmPlatform {
  static const channel = MethodChannel('riserep/alarms');
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<AlarmPermissions> permissions() async {
    if (!supported) return const AlarmPermissions();
    final p =
        await channel.invokeMapMethod<String, dynamic>('permissions') ?? {};
    return AlarmPermissions(
      exact: p['exact'] == true,
      notifications: p['notifications'] == true,
      camera: p['camera'] == true,
      fullScreen: p['fullScreen'] == true,
    );
  }

  Future<void> request(String permission) async {
    if (supported) {
      await channel.invokeMethod<void>('requestPermission', permission);
    }
  }

  Future<Alarm?> active() async {
    if (!supported) {
      return null;
    }
    final a = await channel.invokeMapMethod<String, dynamic>('activeAlarm');
    return a == null ? null : Alarm.fromJson(a);
  }

  Future<void> finish(int id, int count, bool emergency) =>
      channel.invokeMethod<void>('finishAlarm', {
        'id': id,
        'count': count,
        'emergency': emergency,
      });
  Future<String> pinActiveAlarm() async {
    if (!supported) return 'unavailable';
    return await channel.invokeMethod<String>('pinActiveAlarm') ??
        'unavailable';
  }

  Future<void> verificationDisplay(bool enabled) async {
    if (supported) {
      await channel.invokeMethod<void>('verificationDisplay', enabled);
    }
  }
}

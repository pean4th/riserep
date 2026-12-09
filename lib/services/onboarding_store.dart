import 'package:shared_preferences/shared_preferences.dart';

class OnboardingStore {
  static const _setupKey = 'riserep.first_run_setup_seen.v1';
  static const _key = 'riserep.onboarding_completed.v1';
  late final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  Future<bool> completed() async => await _preferences.getBool(_key) ?? false;
  Future<void> complete() => _preferences.setBool(_key, true);
  Future<bool> setupCompleted() async =>
      await _preferences.getBool(_setupKey) ?? false;
  Future<void> completeSetup() => _preferences.setBool(_setupKey, true);
}

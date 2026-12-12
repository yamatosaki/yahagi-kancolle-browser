import 'package:shared_preferences/shared_preferences.dart';

abstract interface class DiagnosticSettingsStore {
  Future<bool> loadEnabled();

  Future<void> saveEnabled(bool value);
}

final class SharedPreferencesDiagnosticSettingsStore
    implements DiagnosticSettingsStore {
  static const String _enabledKey = 'diagnostics.enabled';

  @override
  Future<bool> loadEnabled() async {
    final value = (await SharedPreferences.getInstance()).get(_enabledKey);
    // A missing preference keeps the default. Don't enable recording from
    // damaged data or overwrite it before the user makes a new choice.
    return value == null || value == true;
  }

  @override
  Future<void> saveEnabled(bool value) async {
    await (await SharedPreferences.getInstance()).setBool(_enabledKey, value);
  }
}

final class MemoryDiagnosticSettingsStore implements DiagnosticSettingsStore {
  MemoryDiagnosticSettingsStore([this.value = true]);

  bool value;

  @override
  Future<bool> loadEnabled() async => value;

  @override
  Future<void> saveEnabled(bool value) async => this.value = value;
}

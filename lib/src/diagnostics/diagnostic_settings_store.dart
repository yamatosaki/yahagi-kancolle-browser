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
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.get(_enabledKey);
    try {
      if (!await prefs.setBool(_enabledKey, value)) {
        throw StateError('Diagnostic logging preference was not saved');
      }
    } catch (_) {
      // Legacy SharedPreferences updates the cache before the platform replies.
      // Restore only this key. Removing a damaged value would opt the user in.
      try {
        await switch (previous) {
          null => prefs.remove(_enabledKey),
          bool flag => prefs.setBool(_enabledKey, flag),
          int n => prefs.setInt(_enabledKey, n),
          double n => prefs.setDouble(_enabledKey, n),
          String text => prefs.setString(_enabledKey, text),
          List items when items.every((item) => item is String) =>
            prefs.setStringList(_enabledKey, items.cast<String>()),
          _ => prefs.setBool(_enabledKey, false),
        };
      } catch (_) {
        // The platform can reject the rollback too. Surface the original error.
      }
      rethrow;
    }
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

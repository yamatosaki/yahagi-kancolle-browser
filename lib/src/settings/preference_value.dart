import 'package:shared_preferences/shared_preferences.dart';

/// Read an optional UI preference without a downcast on legacy storage.
/// Invalid entries use the caller's missing-value path without rewriting them.
extension PreferenceValue on SharedPreferences {
  T? readValue<T extends Object>(String key) {
    final value = get(key);
    if (value is double && !value.isFinite) return null;
    return value is T ? value : null;
  }

  List<String>? readStringList(String key) {
    final value = get(key);
    if (value is! List || value.any((item) => item is! String)) return null;
    return List<String>.from(value);
  }
}

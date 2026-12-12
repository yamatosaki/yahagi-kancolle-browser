import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_store.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_store.dart';

void main() {
  const diagnostics = 'diagnostics.enabled';
  const network = 'network_settings_v1';
  const gadget = 'gadget_bypass_settings_v1';

  test('absent startup settings retain current defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final n = await SharedPreferencesNetworkSettingsStore().loadSettings();
    final g = await SharedPreferencesGadgetBypassStore().load();
    expect(n.toJson(), const NetworkSettings().toJson());
    expect(g.toJson(), const GadgetBypassSettings().toJson());
    expect(
      await SharedPreferencesDiagnosticSettingsStore().loadEnabled(),
      isTrue,
    );
  });

  test(
    'valid preferences survive the three production startup reads',
    () async {
      SharedPreferences.setMockInitialValues({});
      final n = SharedPreferencesNetworkSettingsStore();
      final g = SharedPreferencesGadgetBypassStore();
      final d = SharedPreferencesDiagnosticSettingsStore();
      const value = NetworkSettings(
        mode: NetworkMode.httpProxy,
        host: 'unit.invalid',
        port: 18080,
      );
      await n.saveSettings(value);
      await g.save(const GadgetBypassSettings(enabled: true));
      await d.saveEnabled(false);
      expect((await n.loadSettings()).toJson(), value.toJson());
      expect((await g.load()).enabled, isTrue);
      expect(await d.loadEnabled(), isFalse);
    },
  );

  test(
    'invalid JSON already falls back without rewriting the saved text',
    () async {
      SharedPreferences.setMockInitialValues({network: '{', gadget: '{'});
      final n = await SharedPreferencesNetworkSettingsStore().loadSettings();
      final g = await SharedPreferencesGadgetBypassStore().load();
      expect(n.toJson(), const NetworkSettings().toJson());
      expect(g.toJson(), const GadgetBypassSettings().toJson());
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get(network), '{');
      expect(prefs.get(gadget), '{');
    },
  );

  test(
    'wrong storage type cannot interrupt startup network settings',
    () async {
      SharedPreferences.setMockInitialValues({network: 7});
      final n = await SharedPreferencesNetworkSettingsStore().loadSettings();
      expect(n.toJson(), const NetworkSettings().toJson());
      expect((await SharedPreferences.getInstance()).get(network), 7);
    },
  );

  test('wrong storage type cannot interrupt startup gadget settings', () async {
    SharedPreferences.setMockInitialValues({gadget: false});
    final g = await SharedPreferencesGadgetBypassStore().load();
    expect(g.toJson(), const GadgetBypassSettings().toJson());
    expect((await SharedPreferences.getInstance()).get(gadget), false);
  });

  test(
    'wrong storage type cannot interrupt startup diagnostics settings',
    () async {
      SharedPreferences.setMockInitialValues({diagnostics: 'damaged'});
      final d = await SharedPreferencesDiagnosticSettingsStore().loadEnabled();
      expect(d, isFalse, reason: 'Corrupt consent must not start diagnostics.');
      expect(
        (await SharedPreferences.getInstance()).get(diagnostics),
        'damaged',
      );
    },
  );
}

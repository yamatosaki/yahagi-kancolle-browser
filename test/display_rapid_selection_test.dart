import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/settings/fleet_display_settings_section.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/module_display_settings.dart';

Future<LayoutSettingsController> _load() async {
  await (await SharedPreferences.getInstance()).reload();
  final c = await LayoutSettingsController.load(
    SharedPreferencesLayoutSettingsStore(),
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> _mount(WidgetTester t, Widget body) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(1350, 1250);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: body),
    ),
  );
  await t.pumpAndSettle();
}

// Both callbacks must use the latest selection even before the next rebuild.
Future<void> _tapPair(WidgetTester t, String first, String second) async {
  await t.tap(find.byKey(Key(first)));
  await t.tap(find.byKey(Key(second)));
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

bool _selected(WidgetTester t, String key) =>
    t.widget<FilterChip>(find.byKey(Key(key))).selected;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const pairs = {
    'land_base': ('portrait', 'bars'),
    'repair': ('portrait', 'empty'),
    'construction': ('portrait', 'empty'),
    'expedition': ('fleet', 'number'),
    'quests': ('type', 'number'),
    'morale_brief': ('portrait', 'fleet'),
  };
  for (final entry in pairs.entries) {
    final module = entry.key;
    testWidgets('$module keeps both distinct edits before the next frame', (
      t,
    ) async {
      final c = await _load();
      await _mount(
        t,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showModuleDisplaySettings(context, c, module),
            child: const Text('Open'),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      final (a, b) = entry.value;
      final first = '$module-display-$a';
      final second = '$module-display-$b';
      final initial = c.moduleDisplayFields(module);
      expect(initial, containsAll([a, b]));
      await _tapPair(t, first, second);
      final want = initial.difference({a, b});
      expect(c.moduleDisplayFields(module), want);
      expect((await _load()).moduleDisplayFields(module), want);
      expect(_selected(t, first), isFalse);
      expect(_selected(t, second), isFalse);
      await _tapPair(t, second, first);
      expect((await _load()).moduleDisplayFields(module), initial);
    });
  }

  for (final hd in [false, true]) {
    Set<String> read(LayoutSettingsController c) =>
        hd ? c.hdFleetDisplayFields : c.fleetDisplayFields;
    Future<void> open(WidgetTester t, LayoutSettingsController c) => _mount(
      t,
      SingleChildScrollView(
        child: FleetDisplaySettingsSection(controller: c, twoColumns: hd),
      ),
    );
    testWidgets('fleet hd=$hd merges rapid edits to different fields', (
      t,
    ) async {
      final c = await _load();
      await open(t, c);
      final initial = read(c);
      expect(initial, containsAll(['portrait', 'equipment']));
      await _tapPair(t, 'fleet-display-portrait', 'fleet-display-equipment');
      final expected = initial.difference({'portrait', 'equipment'});
      expect(read(c), expected);
      expect(read(await _load()), expected);
      expect(_selected(t, 'fleet-display-portrait'), isFalse);
      expect(_selected(t, 'fleet-display-equipment'), isFalse);
    });
    testWidgets(
      'fleet hd=$hd reserves the last summary slot for the first tap',
      (t) async {
        final c = await _load();
        final saved = {
          'speed',
          'total-level',
          'firepower',
          'torpedo',
          if (hd) ...{'anti-air', 'anti-sub'},
        };
        if (hd) {
          await c.setHdFleetDisplayFields(saved);
        } else {
          await c.setFleetDisplayFields(saved);
        }
        await open(t, c);
        expect(read(c), saved);
        await _tapPair(
          t,
          'fleet-display-transport-points',
          'fleet-display-air-power',
        );
        final expected = {...saved, 'transport-points'};
        expect(read(c), expected);
        expect(read(await _load()), expected);
        expect(_selected(t, 'fleet-display-transport-points'), isTrue);
        expect(_selected(t, 'fleet-display-air-power'), isFalse);
      },
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The platform seam exercises the real legacy SharedPreferences Dart cache.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_controller.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_event.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_export_service.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_platform_port.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_recorder.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_storage.dart';
import 'package:yahagi_kancolle_browser/src/settings/about_support_settings_page.dart';

const _key = 'diagnostics.enabled';
const _platformKey = 'flutter.$_key';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => SharedPreferences.setMockInitialValues({}));

  test('accepted diagnostic writes survive a fresh platform read', () async {
    final platform = _install(null);
    final store = SharedPreferencesDiagnosticSettingsStore();
    expect(await store.loadEnabled(), isTrue);
    final prefs = await SharedPreferences.getInstance();
    for (final value in [false, true]) {
      await store.saveEnabled(value);
      expect(await platform.stored(), value);
      await prefs.reload();
      expect(await store.loadEnabled(), value);
    }
  });

  for (final initial in <Object?>[
    null,
    true,
    false,
    'damaged',
    2,
    1.5,
    <String>['bad'],
  ]) {
    test(
      'rejected diagnostic write from $initial preserves prior choice',
      () async {
        final platform = _install(initial)..failure = _Failure.reject;
        final previous = initial == null || initial == true;
        final store = SharedPreferencesDiagnosticSettingsStore();
        expect(await store.loadEnabled(), previous);
        final prefs = await SharedPreferences.getInstance();
        await expectLater(store.saveEnabled(!previous), throwsStateError);
        expect(platform.attempts.first, !previous);
        expect(await platform.stored(), initial);
        // A second store reads the existing singleton, before any reload.
        expect(
          await SharedPreferencesDiagnosticSettingsStore().loadEnabled(),
          previous,
        );
        expect(prefs.get(_key), initial);
        await prefs.reload();
        expect(await store.loadEnabled(), previous);
        platform.failure = _Failure.none;
        await store.saveEnabled(!previous);
        expect(await platform.stored(), !previous);
      },
    );
  }

  test('thrown diagnostic write preserves error and disabled cache', () async {
    final platform = _install(false)..failure = _Failure.raise;
    final store = SharedPreferencesDiagnosticSettingsStore();
    await expectLater(store.saveEnabled(true), throwsA(same(platform.error)));
    expect(await platform.stored(), isFalse);
    expect(await store.loadEnabled(), isFalse);
  });

  for (final previous in [false, true]) {
    test(
      'rejected switch from $previous preserves recorder through clear and retry',
      () async {
        final platform = _install(previous)..failure = _Failure.reject;
        final c = _controller();
        addTearDown(c.dispose);
        await c.initialize();
        final states = <bool>[];
        c.addListener(() => states.add(c.enabled));
        await expectLater(c.setEnabled(!previous), throwsStateError);
        expect(states, isNot(contains(!previous)));
        expect(c.enabled, previous);
        expect(c.recorder.enabled, previous);
        expect(await c.settings.loadEnabled(), previous);
        expect(await platform.stored(), previous);
        await c.clear();
        expect(c.recorder.enabled, previous);
        platform.failure = _Failure.none;
        await c.setEnabled(!previous);
        expect(c.enabled, !previous);
        expect(c.recorder.enabled, !previous);
        expect(await platform.stored(), !previous);
      },
    );
  }

  for (final failure in _Failure.values) {
    testWidgets(
      'about diagnostics switch handles ${failure.name} and permits retry',
      (tester) async {
        final platform = _install(true)..failure = failure;
        final c = _controller();
        await c.initialize();
        try {
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: AboutSupportSettingsPage(
                  currentVersion: 'test',
                  diagnosticController: c,
                ),
              ),
            ),
          );
          final entry = find.byKey(const Key('settings-diagnostics-entry'));
          await tester.ensureVisible(entry);
          await tester.tap(entry);
          await tester.pumpAndSettle();
          final toggle = find.byKey(const Key('diagnosticLoggingSwitch'));
          expect(tester.widget<Switch>(toggle).value, isTrue);
          expect(find.text('正在记录'), findsOneWidget);
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(platform.attempts.first, isFalse);
          expect(tester.takeException(), isNull);
          if (failure != _Failure.none) {
            expect(await platform.stored(), isTrue);
            expect(tester.widget<Switch>(toggle).value, isTrue);
            expect(c.recorder.enabled, isTrue);
            expect(find.text('正在记录'), findsOneWidget);
            expect(find.text('已停止记录'), findsNothing);
            expect(
              find.textContaining(RegExp('未保存|保存失败|无法保存|保存.*失败|无法.*保存')),
              findsWidgets,
            );
            // Allow transient feedback to leave before the retry.
            await tester.pump(const Duration(seconds: 6));
            await tester.pumpAndSettle();
            platform.failure = _Failure.none;
            await tester.tap(toggle);
            await tester.pumpAndSettle();
          }
          expect(tester.widget<Switch>(toggle).value, isFalse);
          expect(c.recorder.enabled, isFalse);
          expect(find.text('已停止记录'), findsOneWidget);
          expect(await platform.stored(), isFalse);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          c.dispose();
          await c.recorder.idle;
        }
      },
    );
  }
}

enum _Failure { none, reject, raise }

_Preferences _install(Object? initial) {
  final platform = _Preferences({_platformKey: ?initial});
  SharedPreferencesStorePlatform.instance = platform;
  return platform;
}

final class _Preferences extends InMemorySharedPreferencesStore {
  _Preferences(super.data) : super.withData();

  _Failure failure = _Failure.none;
  final error = StateError('Synthetic preference rejection');
  final attempts = <Object>[];

  Future<Object?> stored() async => (await getAll())[_platformKey];

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key == _platformKey) {
      attempts.add(value);
      if (failure == _Failure.reject) return false;
      if (failure == _Failure.raise) throw error;
    }
    return super.setValue(valueType, key, value);
  }
}

DiagnosticController _controller() {
  final directory = _EmptyDirectory();
  final storage = DiagnosticStorage(directory: directory);
  return DiagnosticController(
    settings: SharedPreferencesDiagnosticSettingsStore(),
    storage: storage,
    recorder: DiagnosticRecorder(sink: _Sink(), enabled: false),
    exporter: DiagnosticExportService(
      storage: storage,
      exportDirectory: directory,
      platform: _UnusedPlatform(),
      appVersion: 'test',
    ),
    manageGlobalErrors: false,
  );
}

// No real files, platform requests or diagnostic exports are used.
final class _EmptyDirectory extends Fake implements Directory {
  @override
  Future<bool> exists() async => false;
}

final class _UnusedPlatform extends Fake implements DiagnosticPlatformPort {}

final class _Sink implements DiagnosticSink {
  @override
  Future<void> appendAll(List<DiagnosticEvent> events) async {}
}

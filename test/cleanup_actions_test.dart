import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_controller.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_event.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_export_service.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_platform_port.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_recorder.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_storage.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/settings/diagnostic_user_section.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

import 'cleanup_fixture.dart';

void main() {
  testWidgets('BACKUP-021 cancel preserves all data, confirm awaits web only', (
    tester,
  ) async {
    final gate = Completer<void>();
    final web = BrowserProbe(() => gate.future);
    final resources = ResourceProbe();
    final session = AccountSession(initialMemberId: 85001);
    addTearDown(session.dispose);
    final scope = session.current;
    final browser = await pumpWebSettings(
      tester,
      port: web,
      resources: resources,
      session: session,
    );
    final url = browser.displayAddress;
    final strings = await openWebConfirmation(tester);
    expect(web.calls, isEmpty);
    expect(resources.clearCalls, 0);
    expect(find.text(strings.webCacheCleared), findsNothing);
    await tester.tap(dialogText(strings.cancel));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(web.calls, isEmpty);
    expect(resources.clearCalls, 0);
    expect(session.isCurrent(scope), isTrue);
    expect(find.byKey(topNoticeKey), findsNothing);

    await openWebConfirmation(tester);
    await tester.tap(dialogText(strings.confirmClear));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(web.calls, ['web']);
    expect(find.text(strings.webCacheCleared), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(web.calls, ['web']);
    expect(resources.clearCalls, 0);
    expect(session.isCurrent(scope), isTrue);
    expect(browser.displayAddress, url);
    expect(
      find.text(strings.gameResourceCacheStoredSize('3.20 GB')),
      findsOneWidget,
    );
    expect(browser.hasAttachedPort, isTrue);
    expect(find.text(strings.webCacheCleared), findsOneWidget);
    expect(find.byKey(topNoticeKey), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final enabled in [false, true]) {
    testWidgets(
      'PRIVACY-016 cancel then clear only internal diagnostics, enabled=$enabled',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('yahagi-ui-diag-');
        final logs = Directory('${root.path}/logs')..createSync();
        final exports = Directory('${root.path}/exports')..createSync();
        final gamePath = '${root.path}/game.sqlite';
        final storage = DiagnosticStorage(directory: logs);
        final settings = MemoryDiagnosticSettingsStore(enabled);
        final recorder = DiagnosticRecorder(sink: storage, enabled: enabled);
        final platform = _NoExport();
        final controller = DiagnosticController(
          settings: settings,
          storage: storage,
          recorder: recorder,
          exporter: DiagnosticExportService(
            storage: storage,
            exportDirectory: exports,
            platform: platform,
            appVersion: 'synthetic',
          ),
          manageGlobalErrors: false,
        );
        try {
          final event = DiagnosticEvent.lifecycle(
            occurredAt: DateTime.utc(2026, 1, 1),
            state: DiagnosticLifecycleState.paused,
            uptimeMs: 12,
          );
          final original = '${jsonEncode(event.toJson())}\n';
          final segment = File('${logs.path}/diagnostic-42-0.jsonl')
            ..writeAsStringSync(original);
          const generated = 'Yahagi-Diagnostics-20260101-123456.json';
          final copy = File('${exports.path}/$generated')
            ..writeAsStringSync('{"records":[]}');
          final saved = File('${root.path}/$generated')
            ..writeAsStringSync('{"saved":true}');
          final unrelated = File('${exports.path}/preferences.json')
            ..writeAsStringSync('{"locale":"ja"}');
          await tester.runAsync(() async {
            final db = await LogbookDatabase.openForTesting(path: gamePath);
            try {
              await db.insertRetirementRecord(
                timestamp: 11,
                type: 'sample',
                shipType: 'sample',
                shipName: 'fixture-ship',
                level: 8,
              );
              expect(await db.getRetirementRecords(), hasLength(1));
            } finally {
              await db.close();
            }
            await controller.initialize();
          });
          final before = controller.storageBytes;
          expect(before, segment.lengthSync());
          expect(before, greaterThan(0));
          expect(controller.enabled, enabled);
          expect(recorder.enabled, enabled);
          final buffered = recorder.bufferedEventCount;
          if (enabled) expect(buffered, greaterThan(0));
          await tester.pumpWidget(
            cleanupHost(DiagnosticUserSection(controller: controller)),
          );
          final button = find.byKey(const Key('clearDiagnosticDataButton'));
          final context = tester.element(button);
          final strings = AppLocalizations.of(context)!;
          final cancel = MaterialLocalizations.of(context).cancelButtonLabel;

          Future<void> open() async {
            await tester.ensureVisible(button);
            await tester.tap(button);
            await tester.pumpAndSettle();
            expect(
              dialogText(strings.diagnosticClearConfirmTitle),
              findsOneWidget,
            );
            expect(
              dialogText(strings.diagnosticClearConfirmDesc),
              findsOneWidget,
            );
            expect(segment.readAsStringSync(), original);
            expect(copy.existsSync(), isTrue);
          }

          await open();
          await tester.tap(dialogText(cancel));
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(segment.readAsStringSync(), original);
          expect(copy.readAsStringSync(), '{"records":[]}');
          expect(recorder.bufferedEventCount, buffered);
          expect(controller.storageBytes, before);
          expect(controller.enabled, enabled);
          expect(settings.value, enabled);

          await open();
          await tester.tap(dialogText(strings.clearDiagnosticData));
          await tester.pumpAndSettle();
          // Wait for real file I/O while pumping the widget test's microtasks.
          for (var i = 0; i < 200; i++) {
            if (controller.storageBytes == 0 && recorder.enabled == enabled) {
              break;
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
          await tester.pump();
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.text(strings.diagnosticClearFailed), findsNothing);
          expect(
            find.text(strings.diagnosticStorageUsage('0 B')),
            findsOneWidget,
          );
          expect(segment.existsSync(), isFalse);
          expect(copy.existsSync(), isFalse);
          expect(saved.readAsStringSync(), '{"saved":true}');
          expect(unrelated.readAsStringSync(), '{"locale":"ja"}');
          expect(controller.storageBytes, 0);
          expect(controller.oldestRecordAt, isNull);
          expect(recorder.bufferedEventCount, 0);
          expect(recorder.droppedEventCount, 0);
          expect(controller.enabled, enabled);
          expect(recorder.enabled, enabled);
          expect(settings.value, enabled);
          expect(platform.calls, isEmpty);
          await tester.runAsync(() async {
            expect((await storage.inspect()).segmentCount, 0);
            final db = await LogbookDatabase.openForTesting(path: gamePath);
            try {
              final rows = await db.getRetirementRecords();
              expect(rows.single['ship_name'], 'fixture-ship');
              expect(rows.single['level'], 8);
              expect(rows.single['timestamp'], 11);
            } finally {
              await db.close();
            }
          });
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          controller.dispose();
          await recorder.dispose();
          await tester.runAsync(() async {
            if (await root.exists()) await root.delete(recursive: true);
          });
        }
      },
    );
  }
}

final class _NoExport extends Fake implements DiagnosticPlatformPort {
  final calls = <String>[];

  @override
  Future<String?> saveJson(String path) async {
    calls.add('save');
    return null;
  }

  @override
  Future<void> shareJson(String path) async {
    calls.add('share');
  }
}

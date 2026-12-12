import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/backup/record_backup.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_channel.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_store.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_surface_boundary.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/notice/game_info_notice_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_completion_drawer.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/composition_record_store.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

// The painter is a synthetic Flutter surface. The pumps assert ordering and
// liveness during blocked I/O. They cannot measure HTML5 or device performance.
void main() {
  testWidgets(
    'CROSS-004 synthetic repaint and header notice precede cache and backup release',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final root = Directory.systemTemp.createTempSync('yahagi-overlap-');
      final session = AccountSession(initialMemberId: 9811);
      final layout = await LayoutSettingsController.load(
        SharedPreferencesLayoutSettingsStore(),
      );
      await layout.setLocaleCode('zh');
      final header = TopNoticeController();
      final info = GameInfoNoticeController(
        stateProvider: () => GameState.empty,
        topNoticeController: header,
        layoutSettingsController: layout,
        accountSession: session,
      );
      final pipeline = GameApiEventPipeline(consumers: [info]);
      final tick = ValueNotifier<int>(0);
      final painter = _PaintProbe(tick);
      final download = _Download(File('${root.path}/cache.bin'));
      final cache = GameResourceCacheController(
        port: download,
        store: _FullMode(),
      );
      _BackupWork? active;
      try {
        await cache.initialize();
        expect(cache.initialized, isTrue);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: QuestCompletionDrawerHost(
                controller: header,
                child: Column(
                  children: [
                    const SizedBox(
                      height: 44,
                      child: QuestCompletionHeaderSlot(
                        child: SizedBox.expand(),
                      ),
                    ),
                    Expanded(
                      child: GameSurfaceBoundary(
                        child: CustomPaint(
                          painter: painter,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final surface = find.byType(GameSurfaceBoundary);
        final initial = tester.element(surface);
        expect(painter.frames, contains(0));
        final transfer = cache.startDownload();
        await download.started.future;
        expect(cache.busy, isTrue);
        expect(download.file.readAsBytesSync(), [11, 22]);
        final backup = (await tester.runAsync(
          () => _BackupWork.open(root, session),
        ))!;
        active = backup;
        expect(backup.service.busy, isTrue);
        expect(backup.port.release.isCompleted, isFalse);

        final event = CapturedApiEvent(
          path: '/kcsapi/api_req_kousyou/remodel_slot',
          responseBody:
              'svdata={"api_result":1,"api_data":{"api_remodel_flag":1}}',
          statusCode: 200,
          source: CaptureSource.xhr,
          sourceOrigin: 'https://fixture.invalid',
          capturedAt: DateTime.utc(2026, 1, 1),
          captureSessionId: 'local',
          captureDocumentId: 'fixture',
          captureDocumentStartedAtEpochMs: 1000,
          sequence: 1,
        );
        pipeline.add(event);
        pipeline.add(event);
        await pipeline.idle;
        expect(pipeline.pendingEventCount, 0);
        expect(header.notices.single.tone, TopNoticeTone.success);
        tick.value = 1;
        await tester.pump();
        expect(find.text('装备改修成功'), findsOneWidget);
        tick.value = 2;
        await tester.pump(const Duration(milliseconds: 250));
        expect(painter.frames, containsAllInOrder([0, 1, 2]));
        expect(tester.element(surface), same(initial));
        expect(find.text('装备改修成功'), findsOneWidget);
        expect(cache.busy, isTrue);
        expect(backup.service.busy, isTrue);
        expect(download.release.isCompleted, isFalse);
        expect(backup.port.release.isCompleted, isFalse);

        await tester.runAsync(() => backup.insert(3));
        download.release.complete();
        expect(await transfer, isTrue);
        expect(cache.status.state, GameResourceCacheState.complete);
        expect(cache.status.cachedBytes, 4);
        expect(download.file.readAsBytesSync(), [11, 22, 33, 44]);
        await tester.runAsync(backup.finish);
        expect(backup.service.pending, isFalse);
        expect(backup.service.lastError, isNull);
        final saved = BackupArchive.decode(backup.port.file.readAsBytesSync());
        expect(saved.memberId, session.current.memberId);
        final rows = saved.tables['retirement_logs']!;
        expect(
          rows.map((row) => (row['timestamp'], row['ship_name'], row['level'])),
          unorderedEquals([
            (1, 'local-1', 11),
            (2, 'local-2', 12),
            (3, 'local-3', 13),
          ]),
        );
        expect(header.notices, hasLength(1));
        expect(tester.takeException(), isNull);
      } finally {
        if (!download.release.isCompleted) download.release.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        cache.dispose();
        tick.dispose();
        info.dispose();
        header.dispose();
        layout.dispose();
        await tester.runAsync(() async {
          await active?.close();
          if (await root.exists()) await root.delete(recursive: true);
        });
        session.dispose();
      }
    },
  );
}

final class _PaintProbe extends CustomPainter {
  _PaintProbe(this.tick) : super(repaint: tick);

  final ValueNotifier<int> tick;
  final frames = <int>[];

  @override
  void paint(Canvas canvas, Size size) {
    frames.add(tick.value);
    canvas.drawColor(Colors.blue, BlendMode.src);
    canvas.drawCircle(Offset(40 + tick.value * 10.0, 40), 10, Paint());
  }

  @override
  bool shouldRepaint(_PaintProbe oldDelegate) => oldDelegate.tick != tick;
}

final class _FullMode extends Fake implements GameResourceCacheStore {
  @override
  Future<GameResourceCacheMode> load() async => GameResourceCacheMode.full;
}

final class _Download extends Fake implements GameResourceCachePort {
  _Download(this.file);

  final File file;
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<bool> configure(GameResourceCacheMode mode) async => true;

  @override
  Future<bool> startDownload({bool allowMetered = false}) async {
    file.writeAsBytesSync([11, 22]);
    started.complete();
    await release.future;
    file.writeAsBytesSync([33, 44], mode: FileMode.append);
    return true;
  }

  @override
  Future<GameResourceCacheStatus> status() async {
    final bytes = file.existsSync() ? file.lengthSync() : 0;
    return GameResourceCacheStatus(
      mode: GameResourceCacheMode.full,
      state: bytes == 4
          ? GameResourceCacheState.complete
          : GameResourceCacheState.idle,
      cachedBytes: bytes,
      fileCount: bytes == 4 ? 1 : 0,
      maxBytes: 64,
      targetBytes: 4,
      downloadedBytes: bytes,
      bytesPerSecond: 0,
      remainingSeconds: null,
      missingCount: 0,
      damagedCount: 0,
      capacityBlocked: false,
    );
  }
}

final class _Folder extends Fake implements BackupDocumentPort {
  _Folder(this.file);

  final File file;
  final entered = Completer<void>();
  final release = Completer<void>();
  bool hold = false;

  @override
  Future<bool> hasDirectory() async => true;

  @override
  Future<Uint8List?> readLive(int memberId, String suggestedName) async {
    return await file.exists() ? await file.readAsBytes() : null;
  }

  @override
  Future<void> writeLive(int memberId, String name, Uint8List bytes) async {
    if (hold && !entered.isCompleted) {
      entered.complete();
      await release.future;
    }
    await file.writeAsBytes(bytes, flush: true);
  }
}

// Keep service creation, file I/O and continuations in the real async zone.
final class _BackupWork {
  _BackupWork(this.db, this.service, this.port);

  final LogbookDatabase db;
  final RecordBackupService service;
  final _Folder port;
  late final Future<void> syncing;

  static Future<_BackupWork> open(
    Directory root,
    AccountSession session,
  ) async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesRecordBackupEnabledStore.key: true,
    });
    final db = await LogbookDatabase.openForTesting();
    final port = _Folder(File('${root.path}/local.yhb'));
    final service = RecordBackupService(
      session: session,
      port: port,
      installationId: 'local-ui-fixture',
      databaseFor: (_) => db,
      compositionStore: FileCompositionRecordStore(
        rootDirectory: () async => root,
      ),
      autoSyncDelay: const Duration(days: 1),
    );
    final task = _BackupWork(db, service, port);
    try {
      await task.insert(1);
      await service.sync();
      await service.flush();
      final initial = BackupArchive.decode(await port.file.readAsBytes());
      expect(initial.tables['retirement_logs'], hasLength(1));
      port.hold = true;
      await task.insert(2);
      task.syncing = service.sync();
      final awaitingWrite = await Future.any<bool>([
        port.entered.future.then((_) => true),
        task.syncing.then((_) => false),
      ]).timeout(const Duration(seconds: 10));
      expect(awaitingWrite, isTrue, reason: 'Missing local archive write');
      return task;
    } catch (_) {
      await task.close();
      rethrow;
    }
  }

  Future<void> insert(int id) => db.insertRetirementRecord(
    timestamp: id,
    type: 'sample',
    shipType: 'sample',
    shipName: 'local-$id',
    level: 10 + id,
  );

  Future<void> finish() async {
    port.release.complete();
    await syncing;
    await service.flush();
    expect(await db.getRetirementRecords(), hasLength(3));
  }

  Future<void> close() async {
    if (!port.release.isCompleted) port.release.complete();
    await service.close();
    await db.close();
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/backup/record_backup.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/composition_record_store.dart';

class _PendingDisable implements RecordBackupEnabledStore {
  final started = Completer<void>();
  final finish = Completer<void>();

  @override
  Future<bool> load() async => true;

  @override
  Future<void> save(bool enabled) async {
    expect(enabled, isFalse);
    started.complete();
    await finish.future;
  }
}

class _MemoryFolder implements BackupDocumentPort {
  final Map<int, Uint8List> backups = {};
  @override
  Future<bool> hasDirectory() async => true;
  @override
  Future<Uint8List?> readLive(int memberId, String name) async =>
      backups[memberId];
  @override
  Future<void> writeLive(int memberId, String name, Uint8List bytes) async {
    backups[memberId] = Uint8List.fromList(bytes);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final scenario in [
    'logbook',
    'composition',
    'legacy',
    'sync',
    'export',
    'import',
    'restore',
    'confirmed-records',
    'confirmed-policy',
    'confirmed-session',
    'queued-disable',
  ]) {
    test(
      'cleanup is fenced by starting account and archived records ($scenario)',
      () async {
        final interactive = scenario.startsWith('confirmed-');
        final enableBackup =
            !interactive && !['logbook', 'composition'].contains(scenario);
        SharedPreferences.setMockInitialValues({
          SharedPreferencesRecordBackupEnabledStore.key: enableBackup,
        });
        final root = await Directory.systemTemp.createTemp('b-isolated-backup');
        final session = AccountSession(initialMemberId: 1);
        final port = _MemoryFolder();
        final store = FileCompositionRecordStore(
          rootDirectory: () async => root,
        );
        final dbs = <int, LogbookDatabase>{};
        for (final id in [1, 2]) {
          final db = await LogbookDatabase.openForTesting(
            path: '${root.path}/synthetic$id.db',
          );
          dbs[id] = db;
          await db.insertRetirementRecord(
            timestamp: 100,
            type: 'sample',
            shipType: 'sample',
            shipName: 'sample',
            level: 1,
          );
          await store.create(
            memberId: id,
            png: Uint8List.fromList([1]),
            note: 'legacy',
            name: 'legacy',
            fleetForm: '',
            targetMap: '',
            fleetIds: const [],
            landBaseCount: 0,
            createdAt: DateTime.utc(2026),
          );
        }
        final pending = scenario == 'queued-disable' ? _PendingDisable() : null;
        final service = RecordBackupService(
          session: session,
          enabledStore:
              pending ?? const SharedPreferencesRecordBackupEnabledStore(),
          port: port,
          compositionStore: store,
          databaseFor: (id) => dbs[id]!,
          installationId: 'synthetic',
        );
        addTearDown(() async {
          if (pending != null && !pending.finish.isCompleted) {
            pending.finish.complete();
          }
          await service.close();
          session.dispose();
          for (final db in dbs.values) {
            await db.close();
          }
          if (root.absolute.path.startsWith(
            '${Directory.systemTemp.absolute.path}${Platform.pathSeparator}b-isolated-backup',
          )) {
            await root.delete(recursive: true);
          }
        });
        await service.start();
        await service.flush();
        if (pending != null) {
          final tables = await dbs[1]!.backupSnapshot();
          final scope = session.current;
          final disable = service.setEnabled(false);
          await pending.started.future.timeout(const Duration(seconds: 5));
          expect(service.enabled && service.hasDirectory, isTrue);
          final cleanup = service.clearLogbookMain(
            confirmation: (scope: scope, backedUp: true, tables: tables),
          );
          final rejected = expectLater(cleanup, throwsStateError);
          await Future<void>.delayed(Duration.zero);
          pending.finish.complete();
          await disable;
          await rejected;
          expect(service.enabled, isFalse);
          expect(await dbs[1]!.backupSnapshot(), tables);
          return;
        }
        if (interactive) {
          final scope = session.current;
          final db = dbs[1]!;
          final tables = await db.backupSnapshot();
          final records = await store.load(1);
          final backedUp = scenario == 'confirmed-policy';
          expect(service.enabled, isFalse);
          if (scenario == 'confirmed-session') {
            session.selectMember(2);
            session.selectMember(1);
          } else if (scenario == 'confirmed-records') {
            await store.updateNote(1, records.single.id, 'new note');
            await db.insertRetirementRecord(
              timestamp: 101,
              type: 'sample',
              shipType: 'sample',
              shipName: 'after confirmation',
              level: 1,
            );
          }
          await expectLater(
            service.clearLogbookMain(
              confirmation: (scope: scope, backedUp: backedUp, tables: tables),
            ),
            throwsStateError,
          );
          await expectLater(
            service.clearCompositionMain(
              confirmation: (
                scope: scope,
                backedUp: backedUp,
                records: records,
              ),
            ),
            throwsStateError,
          );
          final updated = scenario == 'confirmed-records';
          expect(
            (await store.load(1)).single.note,
            updated ? 'new note' : 'legacy',
          );
          expect(
            (await db.getRetirementRecords()).map((r) => r['ship_name']),
            unorderedEquals(['sample', if (updated) 'after confirmation']),
          );
          expect((await store.load(2)).single.note, 'legacy');
          expect(await dbs[2]!.getRetirementRecords(), hasLength(1));
          expect(port.backups, isEmpty);
          return;
        }
        if (enableBackup && scenario != 'legacy') {
          final accountOne = BackupArchive.decode(port.backups[1]!);
          final Future<dynamic> operation = switch (scenario) {
            'sync' => service.sync(),
            'export' => service.export(),
            'import' => service.selectImport(),
            _ => service.restore(accountOne),
          };
          session.selectMember(2);
          if (scenario == 'restore') session.selectMember(1);
          await expectLater(
            operation,
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'reason',
                'Game account changed',
              ),
            ),
          );
          return;
        }
        if (enableBackup) {
          final old = (await store.load(1)).single;
          expect(old.snapshotJson, isNull);
          try {
            await service.clearCompositionMain();
          } on StateError {
            /* Rejecting unsafe cleanup is acceptable. */
          }
          final kept = (await store.load(1)).any((r) => r.id == old.id);
          final recoverable = BackupArchive.decode(
            port.backups[1]!,
          ).compositions.any((r) => r.id == old.id);
          expect(
            kept || recoverable,
            isTrue,
            reason:
                'A sync-before-cleanup must preserve a legacy composition in at least one recoverable location.',
          );
          if (kept) expect(await store.readPng(1, old.id), [1]);
          return;
        }
        final cleanup = scenario == 'logbook'
            ? service.clearLogbookMain()
            : service.clearCompositionMain();
        session.selectMember(2);
        try {
          await cleanup;
        } on StateError {
          /* Account changed; retaining both accounts is acceptable. */
        }
        expect(
          await dbs[2]!.getRetirementRecords(),
          hasLength(1),
          reason: 'Account 2 never requested a logbook deletion.',
        );
        expect(
          await store.load(2),
          hasLength(1),
          reason: 'Account 2 never requested a composition deletion.',
        );
      },
    );
  }
}

// Isolated LB-04 probe, synthetic events and in-memory backup ports.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profile_capture_gate.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/backup/record_backup.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/composition_record_store.dart';

final class _Documents extends Fake implements BackupDocumentPort {
  late Uint8List picked;
  Uint8List? live;
  @override
  Future<bool> hasDirectory() async => true;
  @override
  Future<Uint8List?> pickImport() async => Uint8List.fromList(picked);
  @override
  Future<Uint8List?> readLive(int memberId, String name) async => live;
  @override
  Future<void> writeLive(int memberId, String name, Uint8List bytes) async {
    live = Uint8List.fromList(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var nextOwner = 920000;
  for (final route in ['kdock', 'getship']) {
    for (final scenario in [
      'same controller',
      'fresh controller',
      'other dock',
      'remapped pending',
      'no import',
    ]) {
      final owner = ++nextOwner;
      test(
        'LB-04 $route updates only its own construction ($scenario)',
        () async {
          expect(Platform.environment.containsKey('FLUTTER_TEST'), isTrue);
          SharedPreferences.setMockInitialValues({
            SharedPreferencesRecordBackupEnabledStore.key: true,
          });
          final temp = await Directory.systemTemp.createTemp(
            'yahagi-audit-lb04-',
          );
          addTearDown(() async {
            final parent = await Directory.systemTemp.resolveSymbolicLinks();
            final actual = await temp.resolveSymbolicLinks();
            if (Directory(actual).parent.path != parent ||
                !actual.startsWith(
                  '$parent${Platform.pathSeparator}yahagi-audit-lb04-',
                )) {
              throw StateError('Unexpected temporary directory');
            }
            await temp.delete(recursive: true);
          });
          final db = LogbookDatabase.forAccount(owner);
          addTearDown(db.close);
          final donor = await LogbookDatabase.openForTesting(
            path: '${temp.path}${Platform.pathSeparator}donor.sqlite',
          );
          addTearDown(donor.close);
          final profiles = await AccountProfilesController.load(
            store: MemoryAccountProfilesStore(),
            runtime: AccountProfileRuntime(
              switchTo: (_) async {},
              clear: (_) async {},
            ),
            available: true,
          );
          addTearDown(profiles.dispose);
          final session = AccountSession();
          addTearDown(session.dispose);
          final gate = AccountProfileCaptureGate(
            accounts: profiles,
            surfaceAvailable: () => true,
            captureSessionId: () => 'fixture',
          );
          late GameStateController state;
          late GameApiEventPipeline pipe;
          Future<void> initController() async {
            state = GameStateController(accountSession: session);
            await state.initialize();
            pipe = GameApiEventPipeline(
              acceptForAccount: gate.accept,
              consumers: [session, state],
              settleGameState: () => state.idle,
            );
          }

          await initController();
          addTearDown(() => state.dispose());
          final docs = _Documents();
          final service = RecordBackupService(
            session: session,
            port: docs,
            compositionStore: FileCompositionRecordStore(
              rootDirectory: () async => temp,
            ),
            installationId: 'synthetic-local',
            autoSyncDelay: const Duration(minutes: 1),
          );
          addTearDown(service.close);
          var starts = 0;
          var ends = 0;
          service.configureMaintenance(
            begin: () async {
              starts++;
              pipe.pauseForMaintenance();
              await pipe.idle;
              await state.logbookIdle;
            },
            end: () {
              pipe.resumeAfterMaintenance();
              ends++;
            },
            blocked: (error) => fail('Maintenance blocked $error'),
          );
          await service.start();
          final started = DateTime.now().toUtc().subtract(
            const Duration(minutes: 31),
          );
          final endMs = started
              .add(const Duration(minutes: 30))
              .millisecondsSinceEpoch;
          final donorMs = started
              .subtract(const Duration(days: 30))
              .millisecondsSinceEpoch;
          const recipe = {
            'api_item1': 30,
            'api_item2': 30,
            'api_item3': 30,
            'api_item4': 30,
            'api_item5': 1,
          };
          final activeDock = {
            'api_id': 2,
            'api_created_ship_id': 222,
            'api_state': 3,
            'api_complete_time': endMs,
            ...recipe,
          };
          final oldStart = started.subtract(const Duration(minutes: 3));
          var document = 'before-import';
          var docTime = oldStart.millisecondsSinceEpoch.toDouble();
          var sequence = 0;
          Future<void> send(
            String path,
            Object data, {
            Map<String, Object?> params = const {},
            DateTime? when,
            bool accepted = true,
          }) async {
            final event = CapturedApiEvent(
              path: '/kcsapi/$path',
              source: CaptureSource.xhr,
              statusCode: 200,
              sourceOrigin: 'https://synthetic.kancolle-server.com',
              capturedAt: when ?? DateTime.now().toUtc(),
              captureSessionId: 'fixture',
              captureDocumentId: document,
              captureDocumentStartedAtEpochMs: docTime,
              sequence: ++sequence,
              requestParams: params,
              responseBody: jsonEncode({'api_result': 1, 'api_data': data}),
            );
            pipe.add(event);
            await pipe.idle;
            await state.logbookIdle;
            expect(pipe.wasEventAccepted(event), accepted, reason: path);
            expect(state.lastLogbookError, isNull, reason: path);
            expect(state.lastError, isNull, reason: path);
          }

          Future<void> login({required bool after}) async {
            DateTime time(int offset) => after
                ? DateTime.now().toUtc()
                : oldStart.add(Duration(seconds: offset));
            await send('api_start2/getData', {
              'api_mst_stype': [
                {'api_id': 2, 'api_name': 'TypeB'},
              ],
              'api_mst_ship': [
                {
                  'api_id': 222,
                  'api_name': 'NewShip',
                  'api_stype': 2,
                  'api_buildtime': 30,
                },
              ],
            }, when: time(1));
            expect(session.current.isKnown, isFalse);
            await send('api_get_member/require_info', {
              'api_kdock': [if (after) activeDock],
            }, when: time(2));
            await send('api_port/port', {
              'api_basic': {
                'api_member_id': owner,
                'api_nickname': 'synthetic',
              },
              'api_ship': [
                {
                  'api_id': 33,
                  'api_ship_id': 222,
                  'api_nowhp': 10,
                  'api_maxhp': 10,
                  'api_slot': [-1],
                  'api_slot_ex': 0,
                },
              ],
              'api_deck_port': [
                {
                  'api_id': 1,
                  'api_ship': [33],
                  'api_mission': [0, 0, 0],
                },
              ],
            }, when: time(3));
            expect(profiles.currentVerified, isTrue);
            expect(session.current.memberId, owner);
            expect(state.state.memberId, owner);
            expect(state.state.masterShips[222]?.buildTimeMinutes, 30);
            if (after) {
              expect(
                state.state.constructionDocks.single.createdShipMasterId,
                222,
              );
              expect(state.state.constructionDocks.single.isBuilding, isTrue);
            }
          }

          await login(after: false);
          final initialScope = session.current;
          await send(
            'api_req_kousyou/createship',
            {},
            when: started,
            params: {
              'api_kdock_id': '2',
              'api_large_flag': '0',
              for (final e in recipe.entries) e.key: e.value.toString(),
            },
          );
          final pending = await db.getPendingConstructionRecordForDock(2);
          expect(pending?['id'], 1);
          expect(pending?['timestamp'], started.millisecondsSinceEpoch);
          await service.sync();

          Future<void> reveal() => send('api_get_member/kdock', [activeDock]);
          Future<void> collect() => send(
            'api_req_kousyou/getship',
            {
              'api_ship': {'api_id': 44, 'api_ship_id': 222},
              'api_kdock': [
                {'api_id': 2, 'api_state': 0, 'api_created_ship_id': 0},
              ],
            },
            params: {'api_kdock_id': '2'},
          );

          Future<void> settleAndCheck(int expectedId, String secretary) async {
            if (route == 'kdock') {
              await reveal();
              final pending = await db.getPendingConstructionRecordForDock(2);
              expect(pending?['id'], expectedId);
              expect(pending?['ship_id'], 222);
              await service.sync();
              final interim = BackupArchive.decode(docs.live!).tables;
              expect(
                interim['pending_construction_logs']!.single['record_id'],
                expectedId,
              );
              expect(
                interim['construction_logs']!.singleWhere(
                  (r) => r['id'] == expectedId,
                )['ship_id'],
                222,
              );
            }
            await collect();
            await service.sync();
            expect(await db.getPendingConstructionRecordForDock(2), isNull);
            final finalRows = await db.getConstructionRecords();
            expect(finalRows, hasLength(expectedId));
            final result = finalRows.singleWhere((r) => r['id'] == expectedId);
            expect(result['timestamp'], started.millisecondsSinceEpoch);
            expect(result['ship_id'], 222);
            expect(result['fuel'], 30);
            expect(result['secretary_name'], secretary);
            final saved = BackupArchive.decode(docs.live!).tables;
            expect(saved['pending_construction_logs'], isEmpty);
            expect(saved['construction_logs'], unorderedEquals(finalRows));
          }

          if (scenario == 'no import') {
            await settleAndCheck(1, pending!['secretary_name'] as String);
            return;
          }

          // A different installation naturally allocated the same row number.
          final importedDock = scenario == 'other dock' ? 1 : 2;
          final donorId = await donor.insertConstructionStartRecord(
            dockId: importedDock,
            timestamp: donorMs,
            constructionType: '普通建造',
            shipId: null,
            shipName: 'building',
            shipType: 'unknown',
            fuel: 250,
            ammo: 130,
            steel: 200,
            bauxite: 30,
            developmentMaterial: 1,
            secretaryName: 'OtherSecretary',
          );
          expect(donorId, pending?['id']);
          expect(
            await donor.updateConstructionResult(
              recordId: donorId,
              dockId: importedDock,
              shipId: 111,
              shipName: 'ArchivedShip',
              shipType: 'TypeA',
              markCollected: true,
            ),
            isTrue,
          );
          final preserved = Map<String, Object?>.from(
            (await donor.getConstructionRecords()).single,
          );
          expect(
            await donor.getPendingConstructionRecordForDock(importedDock),
            isNull,
          );
          final remapped = scenario == 'remapped pending';
          if (remapped) {
            // The restored database assigns the active construction ID 2.
            final newId = await donor.insertConstructionStartRecord(
              dockId: 2,
              timestamp: started.millisecondsSinceEpoch,
              constructionType: '普通建造',
              shipId: null,
              shipName: 'building',
              shipType: 'unknown',
              fuel: 30,
              ammo: 30,
              steel: 30,
              bauxite: 30,
              developmentMaterial: 1,
              secretaryName: 'RestoredSecretary',
            );
            expect(newId, 2);
          }
          final imported = await donor.backupSnapshot();
          final expectedRows = imported['construction_logs']!;
          docs.picked = BackupArchive(
            memberId: owner,
            writerId: 'synthetic-remote',
            tables: imported,
            compositions: const [],
            rowIds: {
              'construction_logs': {'1': 1, if (remapped) '2': 2},
            },
          ).encode();
          if (scenario == 'fresh controller') {
            state.dispose();
            await initController();
          }
          final picked = (await service.selectImport())!;
          expect(picked.writerId, 'synthetic-remote');
          await service.restore(picked);
          expect([starts, ends], [1, 1]);
          expect(service.maintenanceActive, isFalse);
          expect(
            (await db.getPendingConstructionRecordForDock(2))?['id'],
            remapped ? 2 : null,
          );
          expect(
            await db.getConstructionRecords(),
            unorderedEquals(expectedRows),
          );
          expect(
            BackupArchive.decode(docs.live!).tables['construction_logs'],
            unorderedEquals(expectedRows),
          );

          await send('api_get_member/kdock', [activeDock], accepted: false);
          expect(
            await db.getConstructionRecords(),
            unorderedEquals(expectedRows),
          );
          // Use a new document that started strictly after the maintenance cutoff.
          final resumed = DateTime.now().millisecondsSinceEpoch;
          while (DateTime.now().millisecondsSinceEpoch <= resumed) {
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
          document = 'after-import';
          docTime = DateTime.now().millisecondsSinceEpoch.toDouble();
          sequence = 0;
          await login(after: true);
          expect(
            session.current.generation,
            greaterThan(initialScope.generation),
          );
          expect(
            await db.getConstructionRecords(),
            unorderedEquals(expectedRows),
          );
          expect(
            (await db.getPendingConstructionRecordForDock(2))?['id'],
            remapped ? 2 : null,
          );
          if (remapped) {
            await settleAndCheck(2, 'RestoredSecretary');
          } else if (route == 'kdock') {
            await reveal();
          } else {
            await collect();
          }
          final rows = await db.getConstructionRecords();
          await service.sync();
          final live = BackupArchive.decode(
            docs.live!,
          ).tables['construction_logs']!;
          final original = rows.singleWhere((r) => r['id'] == donorId);
          expect(
            BackupArchive.decode(docs.picked).tables['construction_logs'],
            expectedRows,
          );
          expect(
            original,
            preserved,
            reason: 'Imported complete row must survive a fresh login',
          );
          expect(rows, hasLength(route == 'kdock' && !remapped ? 1 : 2));
          expect(live, unorderedEquals(rows));
          if (route == 'getship') {
            expect(
              rows.any((r) => r['ship_id'] == 222 && r['fuel'] == 30),
              isTrue,
            );
          }
        },
      );
    }
  }

  test(
    'LB-04 never rewrite a collected row through an obsolete pending ID',
    () async {
      final db = await LogbookDatabase.openForTesting();
      addTearDown(db.close);
      final id = await db.insertConstructionStartRecord(
        dockId: 2,
        timestamp: 1000,
        constructionType: '普通建造',
        shipId: 111,
        shipName: 'ArchivedShip',
        shipType: 'TypeA',
        fuel: 250,
        ammo: 130,
        steel: 200,
        bauxite: 30,
        developmentMaterial: 1,
        secretaryName: 'OtherSecretary',
      );
      final before = await db.getConstructionRecords();
      expect(
        await db.updateConstructionResult(
          recordId: id,
          dockId: 2,
          shipId: 111,
          shipName: 'WrongStart',
          shipType: 'TypeA',
          markCollected: true,
          expectedPendingTimestamp: 999,
        ),
        isFalse,
      );
      expect((await db.getPendingConstructionRecordForDock(2))?['id'], id);
      expect(
        await db.updateConstructionResult(
          recordId: id,
          dockId: 2,
          shipId: 222,
          shipName: 'NewShip',
          shipType: 'TypeB',
          markCollected: true,
        ),
        isFalse,
      );
      expect((await db.getPendingConstructionRecordForDock(2))?['id'], id);
      expect(
        await db.updateConstructionResult(
          recordId: id,
          dockId: 2,
          shipId: 111,
          shipName: 'ArchivedShip',
          shipType: 'TypeA',
          markCollected: true,
        ),
        isTrue,
      );
      expect(
        await db.updateConstructionResult(
          recordId: id,
          dockId: 2,
          shipId: 111,
          shipName: 'DifferentName',
          shipType: 'TypeB',
        ),
        isFalse,
      );
      expect(await db.getConstructionRecords(), before);
    },
  );
}

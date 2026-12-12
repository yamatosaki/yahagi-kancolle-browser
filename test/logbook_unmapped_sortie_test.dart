import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_page.dart';

import 'capture_state_integrity_test.dart' as fixture;

const _practiceDay = 'api_req_practice/battle';
const _sortieName = 'Synthetic 502';
const _result = {
  'api_win_rank': 'B',
  'api_mvp': 1,
  'api_enemy_info': {'api_deck_name': _sortieName},
};
final _opponent = <String, Object?>{
  ...fixture.battleData,
  'api_ship_ke': [502],
  'api_e_nowhps': [15],
};

({BattleController battle, GameApiEventPipeline pipeline}) _open() {
  // Do not invoke automatic account persistence. Use only the memory DB below.
  final battle = BattleController(
    gameState: () => fixture.initial.copyWith(memberId: 0),
    predictionExecutor: const ImmediateBattlePredictionExecutor(),
  );
  addTearDown(battle.dispose);
  return (
    battle: battle,
    pipeline: GameApiEventPipeline(
      consumers: [battle],
      settleGameState: () => battle.idle,
    ),
  );
}

Future<Map<String, Object?>> _roundTrip(
  BattleRecord record, {
  String mapName = '',
}) async {
  final db = await LogbookDatabase.openForTesting();
  addTearDown(db.close);
  await db.insertBattleRecord(record, mapName: mapName);
  final rows = await db.getBattleRecords();
  expect(rows, hasLength(1));
  return rows.single;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (locale, unknown, practice, node) in const [
    (Locale('zh'), '未知海域', '演习', '节点未知'),
    (
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      '未知海域',
      '演習',
      '節點未知',
    ),
    (Locale('en'), 'Unknown map', 'Exercise', 'Unknown sortie node'),
    (Locale('ja'), '海域不明', '演習', 'マス不明'),
    (Locale('ko'), '미확인 해역', '연습전', '지점 미확인'),
  ]) {
    testWidgets(
      'unknown sortie and legacy practice remain separate in the log and map filter ($locale)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(2100, 780);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final h = _open();
        h.pipeline.add(fixture.evt(1, fixture.day, _opponent));
        h.pipeline.add(fixture.evt(2, fixture.result, _result));
        await h.pipeline.idle;
        final db = await LogbookDatabase.openForTesting();
        addTearDown(db.close);
        await db.insertBattleRecord(h.battle.records.single);
        // Legacy records did not positively identify a sortie on a missing map.
        await db.insertBattleRecord(
          BattleRecord(
            battle: const LiveBattle(
              context: BattleContext(),
              rank: BattleRank.s,
              enemyFleetName: 'Private opponent',
            ),
            completedAt: DateTime.utc(2026, 10, 17),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: LogbookPage(battleController: h.battle, database: db),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(unknown), findsOneWidget);
        expect(find.text(practice), findsOneWidget);
        expect(find.text(_sortieName), findsOneWidget);
        expect(find.text('Private opponent'), findsNothing);
        await tester.tap(find.byKey(const Key('logbook-filter-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logbook-filter-field-map')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(unknown).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logbook-filter-apply')));
        await tester.pumpAndSettle();
        expect(find.text(unknown), findsOneWidget);
        expect(find.text(practice), findsNothing);
        expect(find.text(node), findsOneWidget);
        expect(find.text(_sortieName), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test(
    'a combined sortie result retains the enemy even without navigation',
    () async {
      final h = _open();
      h.pipeline.add(
        fixture.evt(1, 'api_req_combined_battle/battle', _opponent),
      );
      h.pipeline.add(
        fixture.evt(2, 'api_req_combined_battle/battleresult', _result),
      );
      await h.pipeline.idle;
      final record = h.battle.records.single;
      expect(record.hasSortieResult, isTrue);
      final row = await _roundTrip(record);
      expect(row['map_name'], '未知海域');
      expect(row['node_type'], '节点未知');
      expect(row['enemy_fleet_name'], _sortieName);
    },
  );

  test(
    'ST05 control: practice keeps its label and masks the opponent',
    () async {
      final h = _open();
      h.pipeline.add(fixture.evt(1, _practiceDay, fixture.battleData));
      h.pipeline.add(fixture.evt(2, fixture.practice, _result));
      await h.pipeline.idle;
      expect(h.battle.lastError, isNull);
      final record = h.battle.records.single;
      expect(record.battle.context.practice, isTrue);
      expect(record.hasSortieResult, isFalse);
      expect(record.battle.enemyFleetName, _sortieName);
      final row = await _roundTrip(record);
      expect(row['map_name'], '演习');
      expect(row['enemy_fleet_name'], '-');
      expect(row['node_label'], '-');
    },
  );

  test('ST05 control: mapped sortie keeps its map and opponent', () async {
    final h = _open();
    h.pipeline.add(fixture.evt(1, fixture.start, fixture.navigation));
    h.pipeline.add(fixture.evt(2, fixture.day, _opponent));
    h.pipeline.add(fixture.evt(3, fixture.result, _result));
    await h.pipeline.idle;
    expect(h.battle.lastError, isNull);
    final record = h.battle.records.single;
    expect(record.battle.context.practice, isFalse);
    final row = await _roundTrip(record, mapName: 'Synthetic map');
    expect(row['map_area'], 1);
    expect(row['map_no'], 1);
    expect(row['node'], 1);
    expect(row['map_name'], 'Synthetic map');
    expect(row['enemy_fleet_name'], _sortieName);
  });

  for (final afterPractice in [false, true]) {
    test('ST05 a settled sortie with no map is not stored as practice '
        '(previous practice and gap=$afterPractice)', () async {
      final h = _open();
      if (afterPractice) {
        h.pipeline.add(fixture.evt(1, _practiceDay, fixture.battleData));
        h.pipeline.add(
          fixture.evt(2, fixture.practice, {'api_win_rank': 'B', 'api_mvp': 1}),
        );
        await h.pipeline.idle;
        final previous = h.battle.records.single.battle;
        expect(previous.context.practice, isTrue);
        expect(previous.enemyMain.single.masterId, 501);
        h.pipeline.invalidateQueuedEvents();
        h.battle.invalidateCaptureContinuity();
      }

      // Both paths explicitly identify a sortie, even without a map packet.
      final phase = fixture.evt(afterPractice ? 3 : 1, fixture.day, _opponent);
      final result = fixture.evt(
        afterPractice ? 4 : 2,
        fixture.result,
        _result,
      );
      h.pipeline.add(phase);
      h.pipeline.add(result);
      await h.pipeline.idle;
      expect(h.pipeline.wasEventAccepted(phase), isTrue);
      expect(h.pipeline.wasEventAccepted(result), isTrue);
      expect(h.battle.lastError, isNull);
      expect(h.battle.records, hasLength(afterPractice ? 2 : 1));
      final record = h.battle.records.first;
      expect(record.rank, BattleRank.b);
      expect(record.battle.context.practice, isFalse);
      expect(record.battle.context.mapAreaId, 0);
      expect(record.battle.context.mapInfoNo, 0);
      expect(record.battle.enemyMain.single.masterId, 502);
      expect(record.battle.enemyFleetName, _sortieName);

      final row = await _roundTrip(record);
      expect(row['map_area'], 0);
      expect(row['map_no'], 0);
      expect(row['map_name'], '未知海域');
      expect(row['node_type'], '节点未知');
      expect(
        [row['map_name'] == '演习', row['enemy_fleet_name']],
        [false, _sortieName],
        reason:
            'Unknown map must not turn a confirmed sortie into '
            'practice or erase its enemy fleet name.',
      );
    });
  }
}

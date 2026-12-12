import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/formation_memory.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';

import 'capture_state_integrity_test.dart' as fixture;

const _practiceDay = 'api_req_practice/battle';
const _next = 'api_req_map/next';
const _rank = {'api_win_rank': 'B', 'api_mvp': 1};
final _newOpponent = {
  ...fixture.battleData,
  'api_ship_ke': [502],
  'api_e_nowhps': [15],
};

class _TransientStore implements FormationMemoryStore {
  bool _first = true;
  Map<String, int> _saved = {};

  @override
  Future<Map<String, int>> load() async => Map.of(_saved);

  @override
  Future<void> save(Map<String, int> formations) async {
    if (_first) {
      _first = false;
      throw StateError('isolated formation save failure');
    }
    _saved = Map.of(formations);
  }
}

({BattleController battle, GameApiEventPipeline pipeline}) _open({
  FormationMemoryController? memory,
}) {
  final battle = BattleController(
    gameState: () => fixture.initial.copyWith(memberId: 0),
    predictionExecutor: const ImmediateBattlePredictionExecutor(),
    formationMemory: memory,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'ST01 a formation save failure cannot block the next battle or port',
    () async {
      final memory = await FormationMemoryController.load(_TransientStore());
      addTearDown(memory.dispose);
      final h = _open(memory: memory);
      h.pipeline.add(fixture.evt(1, fixture.start, fixture.navigation));
      h.pipeline.add(
        fixture.evt(2, fixture.day, {
          ...fixture.battleData,
          'api_formation': [1, 1, 1],
        }),
      );
      h.pipeline.add(fixture.evt(3, fixture.result, _rank));
      await h.pipeline.idle;
      expect(h.battle.records, hasLength(1));
      expect(h.battle.records.single.battle.friendFormation, 1);
      h.pipeline.add(
        fixture.evt(4, _next, {...fixture.navigation, 'api_no': 2}),
      );
      h.pipeline.add(fixture.evt(5, fixture.day, _newOpponent));
      h.pipeline.add(fixture.evt(6, fixture.result, _rank));
      await h.pipeline.idle;
      expect(h.battle.lastError, isNull);
      expect(h.battle.records, hasLength(2));
      expect(h.battle.current?.context.node, 2);
      expect(h.battle.current?.enemyMain.single.masterId, 502);
      h.pipeline.add(fixture.evt(7, fixture.port, {}));
      await h.pipeline.idle;
      expect(h.battle.current, isNull);
    },
  );

  test(
    'ST02 a new exercise opponent cannot inherit an unranked opponent',
    () async {
      final h = _open();
      h.pipeline.add(fixture.evt(1, _practiceDay, fixture.battleData));
      h.pipeline.add(fixture.evt(2, fixture.practice, {'api_win_rank': '?'}));
      await h.pipeline.idle;
      expect(h.battle.current?.enemyMain.single.masterId, 501);
      h.pipeline.add(fixture.evt(3, _practiceDay, _newOpponent));
      h.pipeline.add(fixture.evt(4, fixture.practice, _rank));
      await h.pipeline.idle;
      expect(h.battle.lastError, isNull);
      expect(h.battle.current?.enemyMain.single.masterId, 502);
      expect(h.battle.current?.enemyMain.single.currentHp, 15);
      expect(h.battle.records.single.battle.enemyMain.single.masterId, 502);
    },
  );

  for (final practice in [false, true]) {
    test('ST03 identical encounters on two established boundaries '
        'must both count (practice=$practice)', () async {
      final h = _open();
      for (final n in [0, 4]) {
        if (!practice) {
          h.pipeline.add(
            fixture.evt(n + 1, n == 0 ? fixture.start : _next, {
              ...fixture.navigation,
              'api_no': n == 0 ? 1 : 2,
            }),
          );
        }
        final path = practice ? fixture.practice : fixture.result;
        h.pipeline.add(
          fixture.evt(
            n + 2,
            practice ? _practiceDay : fixture.day,
            fixture.battleData,
          ),
        );
        h.pipeline.add(fixture.evt(n + 3, path, _rank));
        h.pipeline.add(fixture.evt(n + 4, path, _rank));
      }
      await h.pipeline.idle;
      expect(h.battle.lastError, isNull);
      expect(h.battle.records, hasLength(2));
      expect(h.battle.recentSessions, hasLength(2));
      expect(
        h.battle.recentSessions.every((s) => s.packets.length == 2),
        isTrue,
      );
    });
  }

  for (final resultPath in [
    fixture.result,
    'api_req_combined_battle/battleresult',
    fixture.practice,
  ]) {
    test(
      'ST04 an empty XP list cannot consume a later rank on $resultPath',
      () async {
        final h = _open();
        final practice = resultPath == fixture.practice;
        final combined = resultPath.contains('combined_battle');
        if (!practice) {
          h.pipeline.add(fixture.evt(1, fixture.start, fixture.navigation));
        }
        final path = practice
            ? _practiceDay
            : combined
            ? 'api_req_combined_battle/ec_battle'
            : fixture.day;
        h.pipeline.add(fixture.evt(2, path, fixture.battleData));
        h.pipeline.add(fixture.evt(3, resultPath, {'api_get_ship_exp': []}));
        h.pipeline.add(fixture.evt(4, resultPath, _rank));
        h.pipeline.add(fixture.evt(5, resultPath, _rank));
        await h.pipeline.idle;
        expect(h.battle.lastError, isNull);
        expect(h.battle.current?.rank, BattleRank.b);
        expect(h.battle.records.single.rank, BattleRank.b);
      },
    );
  }

  for (final settled in [false, true]) {
    test(
      'lost navigation cannot reuse an old enemy or turn a sortie into practice (settled=$settled)',
      () async {
        final h = _open();
        h.pipeline.add(fixture.evt(1, fixture.start, fixture.navigation));
        h.pipeline.add(fixture.evt(2, fixture.day, fixture.battleData));
        if (settled) {
          h.pipeline.add(fixture.evt(3, fixture.result, _rank));
        }
        await h.pipeline.idle;
        h.pipeline.invalidateQueuedEvents();
        h.battle.invalidateCaptureContinuity();
        final stale = fixture.evt(4, fixture.day, fixture.battleData);
        h.pipeline.add(stale);
        h.pipeline.add(fixture.evt(5, fixture.day, _newOpponent));
        h.pipeline.add(fixture.evt(6, fixture.result, _rank));
        await h.pipeline.idle;
        expect(h.pipeline.wasEventAccepted(stale), isFalse);
        final record = h.battle.records.first.battle;
        expect(record.enemyMain.single.masterId, 502);
        expect(record.context.practice, isFalse);
        expect(record.context.mapAreaId, 1);
        expect(record.context.mapInfoNo, 1);
        expect(record.context.node, 0);
        expect(h.battle.isPredictionConfirmed, isFalse);
      },
    );
  }

  // A gap makes the new node unknowable. No assertion on node number, rank,
  // persistent writes or quest counts until a reliable boundary is supplied.
  test('ST05 recovery policy probe: a fresh phase after a missed next '
      'must permit conservative HP updates', () async {
    final h = _open();
    h.pipeline.add(fixture.evt(1, fixture.start, fixture.navigation));
    h.pipeline.add(fixture.evt(2, fixture.day, fixture.battleData));
    h.pipeline.add(fixture.evt(3, fixture.result, _rank));
    await h.pipeline.idle;
    expect(h.battle.current?.friendMain.last.currentHp, 5);
    h.pipeline.invalidateQueuedEvents();
    h.battle.invalidateCaptureContinuity();
    final fresh = fixture.evt(5, fixture.day, {
      ..._newOpponent,
      'api_hougeki1': {
        'api_at_eflag': [1],
        'api_at_list': [0],
        'api_df_list': [
          [1],
        ],
        'api_damage': [
          [3],
        ],
      },
    });
    h.pipeline.add(fresh);
    await h.pipeline.idle;
    expect(h.battle.isDamageControlStateTrusted, isFalse);
    expect(h.battle.isPredictionConfirmed, isFalse);
    expect(h.battle.current?.friendMain.last.currentHp, 2);
    expect(h.battle.current?.enemyMain.single.masterId, 502);
    expect(h.pipeline.wasEventAccepted(fresh), isTrue);
  });
}

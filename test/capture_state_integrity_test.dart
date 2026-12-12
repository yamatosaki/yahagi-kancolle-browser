import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profile_capture_gate.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/capture/advance_warning_details.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_store.dart';

const initial = GameState(
  memberId: 11,
  hasPortData: true,
  hasEquipmentInventory: true,
  ships: {
    1: OwnedShip(id: 1, masterId: 1, level: 1, currentHp: 30, maxHp: 30),
    2: OwnedShip(
      id: 2,
      masterId: 2,
      level: 1,
      currentHp: 5,
      maxHp: 30,
      slotIds: [51],
    ),
  },
  slotItems: {51: OwnedSlotItem(instanceId: 51, masterSlotItemId: 43)},
  fleets: [
    Fleet(id: 1, name: 'mock', shipIds: [1, 2]),
  ],
);
const navigation = {'api_maparea_id': 1, 'api_mapinfo_no': 1, 'api_no': 1};
const battleData = {
  'api_deck_id': 1,
  'api_f_nowhps': [30, 5],
  'api_f_maxhps': [30, 30],
  'api_ship_ke': [501],
  'api_e_nowhps': [20],
  'api_e_maxhps': [20],
};
const start = 'api_req_map/start',
    day = 'api_req_sortie/battle',
    result = 'api_req_sortie/battleresult',
    practice = 'api_req_practice/battle_result',
    basic = 'api_get_member/basic',
    port = 'api_port/port';
CapturedApiEvent evt(int n, String path, Object? data) => CapturedApiEvent(
  path: '/kcsapi/$path',
  responseBody: jsonEncode({'api_result': 1, 'api_data': data}),
  requestParams: const {'api_deck_id': 1},
  source: CaptureSource.xhr,
  sourceOrigin: 'https://w01y.kancolle-server.com',
  captureSessionId: 'mock',
  captureDocumentId: 'mock-doc',
  captureDocumentStartedAtEpochMs: 1,
  sequence: n,
  capturedAt: DateTime.utc(2026, 12, 12, 0, 0, n),
);
Future<AccountProfileCaptureGate> gate({required bool available}) async {
  final profiles = await AccountProfilesController.load(
    store: MemoryAccountProfilesStore(),
    available: available,
    runtime: AccountProfileRuntime(switchTo: (_) async {}, clear: (_) async {}),
  );
  addTearDown(profiles.dispose);
  return AccountProfileCaptureGate(
    accounts: profiles,
    surfaceAvailable: () => true,
    captureSessionId: () => 'mock',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final sameTime in [false, true]) {
    test(
      'A01 same timestamp $sameTime rejected port after a gap cannot confirm a formerly equipped item',
      () async {
        final session = AccountSession(initialMemberId: 11);
        final state = GameStateController(
          initialState: sameTime
              ? initial.copyWith(updatedAt: evt(2, port, {}).capturedAt)
              : initial,
          accountSession: session,
        );
        await state.initialize();
        final battle = BattleController(
          gameState: () => state.state,
          waitForGameState: () => state.idle,
          didApplyPort: state.didApplyPort,
          accountSession: session,
          predictionExecutor: const ImmediateBattlePredictionExecutor(),
        );
        addTearDown(() {
          battle.dispose();
          state.dispose();
          session.dispose();
        });
        final pipeline = GameApiEventPipeline(
          consumers: [session, state, battle],
          acceptForAccount: (await gate(available: true)).accept,
          settleGameState: () async {
            await state.idle;
            await battle.idle;
            await state.idle;
          },
        );
        if (!sameTime) {
          pipeline.add(evt(1, start, navigation));
        }
        await pipeline.idle;
        if (!sameTime) {
          expect(battle.isDamageControlStateTrusted, isTrue);
        }
        pipeline.invalidateQueuedEvents();
        battle.invalidateCaptureContinuity();
        expect(battle.isDamageControlStateTrusted, isFalse);
        pipeline.add(
          evt(2, port, {
            'api_basic': {'api_member_id': 11},
            'api_ship': [
              for (final id in [1, 2])
                {
                  'api_id': id,
                  'api_ship_id': id,
                  'api_nowhp': 30,
                  'api_maxhp': 30,
                  'api_slot': [-1],
                  'api_slot_ex': -1,
                },
            ],
            'api_deck_port': [
              for (final id in [1, 1])
                {
                  'api_id': id,
                  'api_ship': [1, 2],
                },
            ],
          }),
        );
        await pipeline.idle;

        pipeline.add(evt(3, start, navigation));
        await pipeline.idle;
        final threats = collectAdvanceWarningShips(
          state.state,
          damageControlStateTrusted: battle.isDamageControlStateTrusted,
        );

        expect(threats.any((t) => t.hasConfirmedDamageControl), isFalse);
        expect(battle.isDamageControlStateTrusted, isFalse);
      },
    );
  }
  test(
    'unknown settlement cannot consume a later valid rank or duplicate a report',
    () async {
      final battle = BattleController(
        gameState: () => initial.copyWith(memberId: 0),
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
      );
      addTearDown(battle.dispose);
      final pipeline = GameApiEventPipeline(
        consumers: [battle],
        settleGameState: () => battle.idle,
      );
      pipeline.add(evt(1, start, navigation));
      pipeline.add(evt(2, day, battleData));
      pipeline.add(evt(3, result, {'api_win_rank': '?'}));
      await pipeline.idle;
      expect(battle.records, isEmpty);
      pipeline.add(evt(4, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      pipeline.add(evt(5, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      await pipeline.idle;
      expect(battle.current?.rank, BattleRank.b);
      expect(battle.records, hasLength(1));
    },
  );
  for (final mismatch in [false, true]) {
    test(
      mismatch
          ? 'A03 practice result cannot settle an active sortie'
          : 'A02 redelivered result with a new sequence is idempotent',
      () async {
        final battle = BattleController(
          gameState: () => initial.copyWith(memberId: 0),
          predictionExecutor: const ImmediateBattlePredictionExecutor(),
        );
        addTearDown(battle.dispose);
        final pipeline = GameApiEventPipeline(
          consumers: [battle],
          settleGameState: () => battle.idle,
        );
        pipeline.add(evt(1, start, navigation));
        pipeline.add(evt(2, day, battleData));
        await pipeline.idle;
        expect(battle.current?.displayStage, BattleDisplayStage.battle);
        expect(battle.lastError, isNull);
        if (!mismatch) {
          pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
        }
        pipeline.add(
          evt(4, mismatch ? practice : result, {
            'api_win_rank': 'B',
            'api_mvp': 1,
          }),
        );
        await pipeline.idle;
        expect(battle.records, hasLength(mismatch ? 0 : 1));
        expect(
          battle.current?.displayStage,
          mismatch ? BattleDisplayStage.battle : BattleDisplayStage.result,
        );
      },
    );
  }
  test(
    'A04 invalid basic must not carry ships across a confirmed account change',
    () async {
      final session = AccountSession(initialMemberId: 11);
      final store = GameStateStore();
      final state = GameStateController(
        initialState: initial,
        accountSession: session,
        gameStateStore: store,
      );
      await state.initialize();
      addTearDown(() {
        state.dispose();
        session.dispose();
      });
      final pipeline = GameApiEventPipeline(
        consumers: [session, state],
        acceptForAccount: (await gate(available: false)).accept,
        settleGameState: () => state.idle,
      );
      pipeline.add(evt(1, basic, {'api_level': 3}));
      await pipeline.idle;

      pipeline.add(evt(2, basic, {'api_member_id': 22, 'api_level': 2}));
      await pipeline.idle;
      final restored = await store.loadForAccount(22);

      expect(session.current.memberId, 22);
      expect(state.state.memberId, 22);
      expect(state.state.ships, isEmpty);
      expect(restored.ships, isEmpty);
    },
  );

  test(
    'A05 consecutive practice battles must not use the previous opponent or archive',
    () async {
      final battle = BattleController(
        gameState: () => initial.copyWith(memberId: 0),
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
      );
      addTearDown(battle.dispose);
      final pipeline = GameApiEventPipeline(
        consumers: [battle],
        settleGameState: () => battle.idle,
      );
      pipeline.add(evt(1, 'api_req_practice/battle', battleData));
      pipeline.add(evt(2, practice, {'api_win_rank': 'B', 'api_mvp': 1}));
      await pipeline.idle;
      final first = battle.recentSessions.single;
      expect(first.packets, hasLength(2));
      expect(battle.records, hasLength(1));
      pipeline.add(
        evt(3, 'api_req_practice/battle', {
          ...battleData,
          'api_ship_ke': [502],
          'api_e_nowhps': [15],
        }),
      );
      await pipeline.idle;

      expect(battle.current!.enemyMain.single.masterId, 502);
      expect(battle.current!.enemyMain.single.currentHp, 15);
      expect(first.packets, hasLength(2));
      expect(battle.session, isNot(same(first)));
      pipeline.add(evt(4, practice, {'api_win_rank': 'A', 'api_mvp': 2}));
      await pipeline.idle;
      expect(battle.records, hasLength(2));
    },
  );
  for (final bad in ['absent damage', 'truncated row']) {
    test(
      'A06 malformed shell attack cannot confirm remaining gear ($bad)',
      () async {
        final battle = BattleController(
          gameState: () => initial.copyWith(memberId: 0),
          predictionExecutor: const ImmediateBattlePredictionExecutor(),
        );
        addTearDown(battle.dispose);
        final pipeline = GameApiEventPipeline(
          consumers: [battle],
          settleGameState: () => battle.idle,
        );
        pipeline.add(evt(1, start, navigation));
        pipeline.add(
          evt(2, day, {
            ...battleData,
            'api_hougeki1': {
              'api_at_eflag': [1],
              'api_at_list': [0],
              'api_df_list': [
                [1],
              ],
              if (bad == 'truncated row') 'api_damage': [[]],
            },
          }),
        );
        await pipeline.idle;

        expect(battle.isDamageControlStateTrusted, isFalse);
        expect(battle.isPredictionConfirmed, isFalse);
      },
    );
  }
  test(
    'A07 a replayed battle packet after settlement must not re-open a closed node',
    () async {
      final battle = BattleController(
        gameState: () => initial.copyWith(memberId: 0),
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
      );
      addTearDown(battle.dispose);
      final pipeline = GameApiEventPipeline(
        consumers: [battle],
        settleGameState: () => battle.idle,
      );
      final attack = {
        ...battleData,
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
      };
      pipeline.add(evt(1, start, navigation));
      pipeline.add(evt(2, day, attack));
      pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      await pipeline.idle;
      expect(battle.current?.displayStage, BattleDisplayStage.result);
      expect(battle.current?.friendMain.last.currentHp, 2);
      pipeline.add(evt(4, day, attack));
      await pipeline.idle;

      expect(battle.current?.displayStage, BattleDisplayStage.result);
      expect(battle.current?.friendMain.last.currentHp, 2);
      expect(battle.current?.friendMain.last.usedDamageControlItemIds, isEmpty);
    },
  );

  Future<
    ({
      GameStateController state,
      BattleController battle,
      GameApiEventPipeline pipeline,
    })
  >
  setup() async {
    final state = GameStateController(
      initialState: initial.copyWith(memberId: 0),
    );
    await state.initialize();
    final battle = BattleController(
      gameState: () => state.state,
      waitForGameState: () => state.idle,
      onFriendlyHpUpdated: state.applyFriendlyBattleHp,
      onDamageControlConsumed: state.applyDamageControlConsumption,
      predictionExecutor: const ImmediateBattlePredictionExecutor(),
    );
    addTearDown(() {
      battle.dispose();
      state.dispose();
    });
    final pipeline = GameApiEventPipeline(
      consumers: [state, battle],
      settleGameState: () async {
        await state.idle;
        await battle.idle;
        await state.idle;
      },
    );
    pipeline.add(evt(1, start, navigation));
    await pipeline.idle;
    expect(state.state.combatState.isActive, isTrue);
    return (state: state, battle: battle, pipeline: pipeline);
  }

  for (final after in [false, true]) {
    test(
      'A07 actual HP remains 2 and inventory stays intact when replayed afterResult=$after',
      () async {
        final h = await setup();
        final attack = {
          ...battleData,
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
        };
        h.pipeline.add(evt(2, day, attack));
        if (after) {
          h.pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
        }
        await h.pipeline.idle;
        expect(h.state.state.ships[2]!.currentHp, 2);
        expect(h.state.state.slotItems.containsKey(51), isTrue);
        h.pipeline.add(evt(4, day, attack));
        await h.pipeline.idle;

        expect(h.state.state.ships[2]!.currentHp, 2);
        expect(h.state.state.slotItems.containsKey(51), isTrue);
      },
    );
  }
  test(
    'A08 omitted map IDs on next do not suppress a valid post-battle warning',
    () async {
      final h = await setup();
      h.pipeline.add(evt(2, 'api_req_map/next', {'api_no': 2, 'api_next': 1}));
      h.pipeline.add(evt(3, day, battleData));
      final finish = evt(4, result, {'api_win_rank': 'B', 'api_mvp': 1});
      h.pipeline.add(finish);
      await h.pipeline.idle;
      expect(h.pipeline.wasEventAccepted(finish), isTrue);
      expect(h.battle.lastError, isNull);
      expect(h.battle.current?.displayStage, BattleDisplayStage.result);
      expect(
        collectAdvanceWarningShips(
          h.state.state,
          damageControlStateTrusted: h.battle.isDamageControlStateTrusted,
        ),
        hasLength(1),
      );
      final combat = h.state.state.combatState, ctx = h.battle.current!.context;

      expect((combat.mapArea, combat.mapInfo, combat.currentNode), (1, 1, 2));
      expect(
        (combat.mapArea, combat.mapInfo, combat.currentNode),
        (ctx.mapAreaId, ctx.mapInfoNo, ctx.node),
      );
    },
  );
  test(
    'A09 archive replay cannot activate a single damage control twice',
    () async {
      final h = await setup();
      h.pipeline.add(
        evt(2, day, {
          ...battleData,
          'api_hougeki1': {
            'api_at_eflag': [1, 1],
            'api_at_list': [0, 0],
            'api_df_list': [
              [1],
              [1],
            ],
            'api_damage': [
              [6],
              [32],
            ],
          },
        }),
      );
      h.pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      await h.pipeline.idle;
      final record = h.battle.records.single;
      final attacks = record.detail!.stages.single.attacks;

      expect(record.battle.friendMain.last.currentHp, 0);
      expect(attacks.where((a) => a.damageControlName != null), hasLength(1));
      expect(record.detail!.fleets.first.ships.last.finalHp, 0);
    },
  );
  test(
    'A10 stored enemy level and gear match the captured encounter',
    () async {
      final h = await setup();
      h.pipeline.add(
        evt(2, day, {
          ...battleData,
          'api_ship_lv': [18],
          'api_eSlot': [
            [81, 81, -1],
          ],
        }),
      );
      h.pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      await h.pipeline.idle;
      final record = h.battle.records.single;
      final seen = record.battle.enemyMain.single.details!;
      final saved = record.detail!.fleets[2].ships.single;

      expect(seen.equipment!.map((e) => e.masterId), [81, 81]);
      expect(saved.equipment.map((e) => e.masterId), [81, 81]);
      expect(saved.level, 18);
    },
  );
  test(
    'A11 legacy damage sentinel yields same aerial loss in archive and prediction',
    () async {
      final h = await setup();
      h.pipeline.add(
        evt(2, day, {
          ...battleData,
          'api_kouku': {
            'api_stage3': {
              'api_fdam': [-1, 0, 2],
              'api_fbak_flag': [0, 1],
              'api_frai_flag': [0, 0],
            },
          },
        }),
      );
      h.pipeline.add(evt(3, result, {'api_win_rank': 'B', 'api_mvp': 1}));
      await h.pipeline.idle;
      final record = h.battle.records.single;

      expect(record.battle.friendMain.last.currentHp, 3);
      expect(record.detail!.fleets.first.ships.last.finalHp, 3);
    },
  );
}

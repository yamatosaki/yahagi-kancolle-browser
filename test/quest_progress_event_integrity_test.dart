import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_dataset.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_engine.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_rules.dart';

import 'fixtures/kcsapi_fixtures.dart';
import 'quest_progress_engine_test.dart'
    show Harness, MemoryProgress, rules, sample;

final beforeReset = DateTime.utc(2026, 12, 11, 19, 55);
final afterReset = DateTime.utc(2026, 12, 11, 20, 5);

class _Session {
  _Session(GameState state, {MemoryProgress? storage, DateTime? startedAt})
    : storage = storage ?? MemoryProgress(),
      startedAt = startedAt ?? beforeReset {
    engine = QuestProgressEngine(goals: rules(), storage: this.storage);
    controller = GameStateController(
      initialState: state,
      questProgress: engine,
    );
    pipeline = GameApiEventPipeline(consumers: [controller]);
  }

  late final QuestProgressEngine engine;
  late final GameStateController controller;
  late final GameApiEventPipeline pipeline;
  final MemoryProgress storage;
  final DateTime startedAt;
  int sequence = 0;

  Future<void> event(
    String path,
    Map<String, Object?> data, {
    DateTime? time,
    Map<String, Object?> params = const {},
  }) async {
    pipeline.add(
      kcsapiEvent(
        '/kcsapi/$path',
        data,
        requestParams: params,
        capturedAt: time ?? startedAt,
        sequence: ++sequence,
      ),
    );
    await pipeline.idle;
    expect(controller.lastError, isNull);
  }

  Future<void> mapBoss(int map, {int deck = 1, DateTime? time}) => event(
    'api_req_map/start',
    {
      'api_maparea_id': map ~/ 10,
      'api_mapinfo_no': map % 10,
      'api_no': 13,
      'api_event_id': 5,
    },
    time: time,
    params: {'api_deck_id': deck},
  );

  Future<void> finish({String rank = 'S', DateTime? time}) =>
      event('api_req_sortie/battleresult', {'api_win_rank': rank}, time: time);

  Future<void> practice({int deck = 1, DateTime? time}) async {
    await event('api_req_practice/battle', {'api_deck_id': deck}, time: time);
    await event('api_req_practice/battle_result', {
      'api_win_rank': 'S',
    }, time: time);
  }

  int count(int id, String description) => engine
      .stepsFor(id)
      .singleWhere((step) => step.description == description)
      .count;
}

_Session _c15({MemoryProgress? storage, DateTime? startedAt}) => _Session(
  sample(beforeReset, id: 317, type: 5).copyWith(
    fleets: const [
      Fleet(id: 1, name: 'first', shipIds: [1, 2]),
      Fleet(id: 2, name: 'second', shipIds: [3, 4]),
    ],
    ships: const {
      1: OwnedShip(id: 1, masterId: 1001, level: 30),
      2: OwnedShip(id: 2, masterId: 1002, level: 30),
      3: OwnedShip(id: 3, masterId: 1001, level: 30),
      4: OwnedShip(id: 4, masterId: 1002, level: 30),
    },
    masterShips: const {
      1001: MasterShip(id: 1001, name: '陽炎', shipTypeId: 2, classTypeId: 30),
      1002: MasterShip(id: 1002, name: '夕雲', shipTypeId: 2, classTypeId: 38),
    },
  ),
  storage: storage,
  startedAt: startedAt,
);

void main() {
  // ignore: invalid_use_of_visible_for_testing_member
  setUp(() => GameStateController.disableTimerForTest = true);
  // ignore: invalid_use_of_visible_for_testing_member
  tearDown(() => GameStateController.disableTimerForTest = false);

  test(
    'B182 uninterrupted 4-5 S adds one and repeated result stays one',
    () async {
      final now = DateTime.now().toUtc();
      final session = _Session(sample(now), startedAt: now);
      addTearDown(session.controller.dispose);
      await session.mapBoss(45);
      await session.finish();
      await session.finish();
      expect(session.count(977, '4-5 S'), 1);
    },
  );

  test('B182 capture gap must not credit a result to the old 4-5 node', () async {
    final now = DateTime.now().toUtc();
    final session = _Session(sample(now), startedAt: now);
    addTearDown(session.controller.dispose);
    await session.mapBoss(45);
    expect(session.count(977, '4-5 S'), 0);

    // The old sortie exits and a new battle starts while capture is interrupted.
    // The receiving pipeline sees only the subsequent battle result.
    session.pipeline.invalidateQueuedEvents();
    await session.finish();

    expect(session.count(977, '4-5 S'), 0);
    await session.mapBoss(45);
    await session.finish();
    expect(session.count(977, '4-5 S'), 1);
  });

  test('B182 restarts without using the last unfinished battle', () async {
    final now = DateTime.now().toUtc();
    final first = _Session(sample(now), startedAt: now);
    addTearDown(first.controller.dispose);
    await first.mapBoss(45);
    await first.finish();
    await first.mapBoss(53);
    final later = now.add(const Duration(seconds: 1));
    final reopened = _Session(
      first.controller.state,
      storage: first.storage,
      startedAt: later,
    );
    addTearDown(reopened.controller.dispose);
    await reopened.finish();
    expect(reopened.count(977, '4-5 S'), 1);
    expect(reopened.count(977, '5-3 S'), 0);
    await reopened.mapBoss(53);
    await reopened.finish();
    expect(reopened.count(977, '5-3 S'), 1);
  });

  test('C15 must not credit 2-2 before three practice wins', () async {
    final session = _c15();
    addTearDown(session.controller.dispose);
    await session.mapBoss(22);
    await session.finish(rank: 'A');
    expect(session.count(317, '2-2 A'), 0);
  });

  test(
    'C15 must preserve finished practice and sortie when crossing 05:00 JST',
    () async {
      final session = _c15();
      addTearDown(session.controller.dispose);
      for (var i = 0; i < 3; i++) {
        await session.practice();
      }
      await session.mapBoss(22);
      await session.finish(rank: 'A');
      expect(session.count(317, '演習勝利 S'), 3);
      expect(session.count(317, '2-2 A'), 1);

      await session.mapBoss(23, time: afterReset);
      await session.finish(rank: 'A', time: afterReset);
      expect(
        [
          for (final key in ['演習勝利 S', '2-2 A', '2-3 A'])
            session.count(317, key),
        ],
        [3, 1, 1],
      );
    },
  );

  test('C15 must require the first fleet for the practice phase', () async {
    final session = _c15();
    addTearDown(session.controller.dispose);
    await session.practice(deck: 2);
    expect(session.count(317, '演習勝利 S'), 0);
  });

  test(
    'C15 keeps a completed practice phase through restart but requires the first fleet to sortie',
    () async {
      final session = _c15();
      addTearDown(session.controller.dispose);
      for (var i = 0; i < 3; i++) {
        await session.practice();
      }
      final reopened = _Session(
        session.controller.state,
        storage: session.storage,
        startedAt: afterReset,
      );
      addTearDown(reopened.controller.dispose);
      await reopened.mapBoss(22, deck: 2);
      await reopened.finish(rank: 'A');
      expect(reopened.count(317, '演習勝利 S'), 3);
      expect(reopened.count(317, '2-2 A'), 0);
      await reopened.mapBoss(22);
      await reopened.finish(rank: 'A');
      expect(reopened.count(317, '2-2 A'), 1);
    },
  );

  test('C15 resets an unfinished practice phase across 05:00 JST', () async {
    final session = _c15();
    addTearDown(session.controller.dispose);
    await session.practice();
    await session.practice();
    await session.practice(time: afterReset);
    expect(session.count(317, '演習勝利 S'), 1);
    await session.mapBoss(22, time: afterReset);
    await session.finish(rank: 'A', time: afterReset);
    expect(session.count(317, '2-2 A'), 0);
  });

  test(
    'C15 recovers the practice phase from a cached game milestone only',
    () async {
      final storage = MemoryProgress()
        ..values[100] = jsonEncode({
          'account': 100,
          'records': {
            '317': {
              'period': 'once',
              'countPeriod': questPeriodKey(1, 5, beforeReset),
              'type': 5,
              'resetInterval': 1,
              'counts': {'battle_boss_win_rank_a@22': 1},
            },
          },
          'active': [
            {
              'id': 317,
              'type': 5,
              'state': 2,
              'flag': 1,
              'updated': beforeReset.toIso8601String(),
            },
          ],
        });
      final session = _c15(storage: storage, startedAt: afterReset);
      addTearDown(session.controller.dispose);
      await session.controller.initialize();
      expect(session.count(317, '演習勝利 S'), 3);
      expect(session.count(317, '2-2 A'), 0);
      await session.mapBoss(23);
      await session.finish(rank: 'A');
      expect(session.count(317, '2-3 A'), 1);
    },
  );

  test(
    'Cq2 discards old cross-day total but can complete a new three-win streak',
    () async {
      const id = 337;
      final period = questPeriodKey(4, 5, beforeReset);
      final storage = MemoryProgress()
        ..values[100] = jsonEncode({
          'account': 100,
          'records': {
            '$id': {
              'period': period,
              'countPeriod': 'once',
              'type': 5,
              'ruleType': 4,
              'ruleRevision': 1,
              'counts': {'practice_win_s': 3},
            },
          },
          'active': [
            {
              'id': id,
              'type': 5,
              'state': 2,
              'updated': beforeReset.toIso8601String(),
            },
          ],
        });
      final engine = QuestProgressEngine(goals: rules(), storage: storage);
      const allowed = [48, 49, 17, 18];
      final state = sample(afterReset, id: id, type: 5).copyWith(
        fleets: const [Fleet(id: 1, name: 'first', shipIds: allowed)],
        ships: {
          for (final id in allowed)
            id: OwnedShip(id: id, masterId: id, level: 50),
        },
        masterShips: {
          for (final id in allowed)
            id: MasterShip(id: id, name: '$id', shipTypeId: 2),
        },
      );
      final restored = await engine.restore(state, afterReset);
      expect(restored.quests[id]?.progressCurrent, 0);
      expect(restored.quests[id]?.isLocallyCompleted, isFalse);
      final session = Harness(engine, restored, afterReset);
      session.state = session.state.copyWith(
        ships: {
          ...session.state.ships,
          18: const OwnedShip(id: 18, masterId: 48, level: 50),
        },
      );
      await session.event('api_req_practice/battle', {'api_deck_id': 1});
      await session.event('api_req_practice/battle_result', {
        'api_win_rank': 'S',
      });
      expect(session.state.quests[id]?.progressCurrent, 0);
      session.state = session.state.copyWith(ships: restored.ships);
      for (var i = 0; i < 3; i++) {
        await session.event('api_req_practice/battle', {'api_deck_id': 1});
        await session.event('api_req_practice/battle_result', {
          'api_win_rank': 'S',
        });
        expect(session.state.quests[id]?.progressCurrent, i + 1);
      }
      expect(session.state.quests[id]?.isLocallyCompleted, isTrue);
    },
  );

  test('Cq1 preserves narrower online formation conditions', () {
    final dataset = QuestProgressDataset.parsePayload(
      jsonEncode({
        'meta': {'name': 'questgoal', 'version': '2026/12/07/01'},
        'data': {
          '330': {
            'type': 4,
            'practice_win': {
              'description': '演習勝利',
              'required': 4,
              'flagshiptype': [11],
              'escortshiptype': [
                [
                  [7, 11, 18],
                  2,
                ],
                [
                  [2],
                  2,
                ],
                [
                  [3],
                  1,
                  true,
                ],
              ],
            },
          },
        },
      }),
    );
    final goal = dataset.goals[330]!;
    expect(goal.raw['resetInterval'], 1);
    final step = goal.steps['practice_win']!;
    const carrier = MasterShip(id: 1, name: '空母', shipTypeId: 11);
    const lightCarrier = MasterShip(id: 2, name: '軽空母', shipTypeId: 7);
    const destroyers = [
      MasterShip(id: 3, name: '駆逐A', shipTypeId: 2),
      MasterShip(id: 4, name: '駆逐B', shipTypeId: 2),
    ];
    const cruiser = MasterShip(id: 5, name: '軽巡', shipTypeId: 3);
    expect(
      matchesQuestFleet(step, const [
        carrier,
        lightCarrier,
        ...destroyers,
        cruiser,
      ]),
      isTrue,
    );
    expect(
      matchesQuestFleet(step, const [
        lightCarrier,
        carrier,
        ...destroyers,
        cruiser,
      ]),
      isFalse,
    );
    expect(
      matchesQuestFleet(step, const [carrier, lightCarrier, ...destroyers]),
      isFalse,
    );
  });
}

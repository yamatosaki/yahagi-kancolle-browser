import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_dataset.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_engine.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_rules.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuestProgressDataset bundled;
  setUpAll(() async => bundled = await QuestProgressDataset.loadBundled());

  test(
    'different remodels of one ship do not fill two named positions',
    () async {
      const fubuki = MasterShip(
        id: 9,
        name: '吹雪',
        shipTypeId: 2,
        afterShipId: 201,
      );
      for (final (id, map, allowed, duplicate) in [
        (249, 25, [62, 63, 65], [62, 62, 65]),
        (267, 23, [9, 10, 11, 32], [9, 201, 10, 32]),
        (268, 15, [9, 10, 11, 32], [9, 201, 10, 32]),
      ]) {
        final rejected = _Replay(
          bundled.goals[id]!,
          duplicate,
          extra: {9: fubuki},
        );
        expect(rejected.eligibleFleets, isEmpty, reason: '$id duplicate');
        await rejected.complete(map);
        expect(rejected.count, 0, reason: '$id duplicate');

        final accepted = _Replay(bundled.goals[id]!, allowed);
        expect(accepted.eligibleFleets, [1], reason: '$id distinct');
        await accepted.complete(map);
        expect(accepted.count, 1, reason: '$id distinct');
      }
    },
  );

  test(
    'B129 and B130 require both ships in the first two slots of fleet one',
    () async {
      for (final (id, map) in [(281, 22), (282, 25)]) {
        for (final (fleet, ships, expected) in [
          (1, [541, 573], true),
          (1, [573, 541], true),
          (1, [541, 541, 573], false),
          (2, [541, 573], false),
        ]) {
          final replay = _Replay(bundled.goals[id]!, ships, fleet: fleet);
          expect(replay.eligibleFleets, expected ? [1] : isEmpty);
          await replay.complete(map);
          expect(replay.count, expected ? 1 : 0);
        }
      }
    },
  );

  test(
    'B106 accepts Saratoga Mk.II and rejects the Mod.2 conversion',
    () async {
      const variants = {
        545: MasterShip(
          id: 545,
          name: 'Saratoga Mk.II',
          shipTypeId: 11,
          afterShipId: 550,
        ),
        550: MasterShip(
          id: 550,
          name: 'Saratoga Mk.II Mod.2',
          shipTypeId: 18,
          afterShipId: 545,
        ),
      };
      for (final (ship, fleet, expected) in [
        (545, 1, true),
        (550, 1, false),
        (545, 2, false),
      ]) {
        final replay = _Replay(
          bundled.goals[865]!,
          [ship],
          fleet: fleet,
          extra: variants,
        );
        expect(replay.eligibleFleets, expected ? [1] : isEmpty);
        await replay.complete(65);
        expect(replay.count, expected ? 1 : 0);
      }
    },
  );

  test('C is the lowest accepted result for the four boss battles', () async {
    for (final (id, map, ships) in [
      (244, 32, [1, 2, 164, 31]),
      (248, 15, [1, 165, 164, 31]),
      (268, 15, [9, 10, 32, 33]),
      (274, 15, [34, 35, 36, 37]),
    ]) {
      final replay = _Replay(bundled.goals[id]!, ships);
      await replay.complete(map, rank: 'D');
      await replay.complete(map, rank: 'E');
      expect(replay.count, 0, reason: '$id D/E');
      await replay.complete(map, rank: 'C');
      expect(replay.count, 1, reason: '$id C');
    }
  });

  test('B191 checks each of the three alternatives at every goal', () async {
    for (final (types, expected) in [
      ([1, 1, 1], true),
      ([2, 2, 2, 2], true),
      ([16, 16], true),
      ([1, 1, 2, 2, 2, 16], false),
    ]) {
      final masters = {
        for (final (index, type) in types.indexed)
          index + 1: MasterShip(
            id: index + 1,
            name: 'Ship $index',
            shipTypeId: type,
          ),
      };
      final replay = _Replay(
        bundled.goals[997]!,
        masters.keys.toList(),
        extra: masters,
      );
      expect(replay.eligibleFleets, expected ? [1] : isEmpty);
      for (final map in [13, 15, 16, 22]) {
        await replay.complete(map);
      }
      expect(replay.count, expected ? 4 : 0);
    }
  });

  test(
    'a newer unpatched payload and its cache retain verified sortie constraints',
    () {
      final unpatched = QuestProgressDataset.parsePayload(bundled.rawJson);
      final source = jsonDecode(bundled.rawJson) as Map<String, dynamic>;
      source['meta']['version'] = '2026/12/12/01';
      final updated = QuestProgressDataset.parsePayload(
        jsonEncode(source),
      ).overlayOn(bundled);
      final restored = QuestProgressDataset.parsePayload(
        jsonEncode({
          'meta': source['meta'],
          'data': {
            for (final id in [244, 249, 268, 281, 282, 865, 997])
              '$id': updated.goals[id]!.raw,
          },
        }),
      );
      for (final id in restored.goals.keys) {
        expect(
          restored.goals[id]!.raw,
          unpatched.goals[id]!.raw,
          reason: '$id',
        );
        expect(restored.goals[id]!.revision, greaterThanOrEqualTo(1));
      }
      expect(restored.goals[244]!.steps.values.single['minRank'], 'C');
      expect(
        restored.goals[249]!.steps.values.single['distinctShipId'],
        isNotNull,
      );
      expect(restored.goals[281]!.steps.values.first['fleetId'], [1]);
      expect(restored.goals[865]!.steps.values.single['flagshipExactId'], [
        545,
      ]);
      expect(
        restored.goals[997]!.steps.values.last['escortshiptypeAny'],
        hasLength(3),
      );
    },
  );
}

class _Replay {
  _Replay(
    QuestProgressGoal goal,
    List<int> ships, {
    this.fleet = 1,
    Map<int, MasterShip> extra = const {},
  }) : id = goal.id,
       engine = QuestProgressEngine(
         goals: {goal.id: goal},
         storage: _MemoryStorage(),
       ) {
    final owned = {
      for (final (index, id) in ships.indexed)
        index + 1: OwnedShip(id: index + 1, masterId: id, level: 99),
    };
    state = GameState.empty.copyWith(
      memberId: 100,
      quests: {
        id: GameQuest(
          id: id,
          title: 'Quest $id',
          detail: '',
          category: 2,
          type: 4,
          state: 2,
          progressFlag: 0,
          updatedAt: _time,
        ),
      },
      fleets: [
        Fleet(id: fleet, name: 'Fleet $fleet', shipIds: owned.keys.toList()),
      ],
      ships: owned,
      masterShips: {
        for (final id in ships)
          id: MasterShip(id: id, name: 'Ship $id', shipTypeId: 2),
        ...extra,
      },
    );
  }

  static final _time = DateTime.utc(2026, 12, 12, 12);
  final int fleet;
  final int id;
  final QuestProgressEngine engine;
  late GameState state;
  int sequence = 0;

  List<int>? get eligibleFleets => engine.qualifyingFleetIds(id, state);
  int get count => engine.stepsFor(id).fold(0, (sum, step) => sum + step.count);

  Future<void> send(
    String path,
    Map<String, Object?> data, {
    Map<String, Object?> params = const {},
  }) async {
    state = await engine.process(
      state,
      state,
      kcsapiEvent(
        '/kcsapi/$path',
        data,
        sequence: ++sequence,
        capturedAt: _time.add(Duration(milliseconds: sequence)),
        requestParams: params,
      ),
    );
  }

  Future<void> complete(int map, {String rank = 'S'}) async {
    final voyage = map == 16;
    await send(
      'api_req_map/start',
      {
        'api_maparea_id': map ~/ 10,
        'api_mapinfo_no': map % 10,
        'api_no': voyage ? 1 : 5,
        if (!voyage) ...{'api_bosscell_no': 5, 'api_event_id': 5},
      },
      params: {'api_deck_id': fleet},
    );
    if (voyage) {
      await send('api_req_map/next', {
        'api_maparea_id': 1,
        'api_mapinfo_no': 6,
        'api_no': 14,
      });
    } else {
      await send('api_req_sortie/battleresult', {'api_win_rank': rank});
    }
  }
}

class _MemoryStorage implements QuestProgressStorage {
  String? value;

  @override
  Future<String?> read(int account) async => value;

  @override
  Future<void> write(int account, String value) async => this.value = value;
}

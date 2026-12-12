import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/game_state/fleet_metrics.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_reducer.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  test('ST11 an invalid slot index must not expand the inventory', () {
    final reducer = GameStateReducer();
    const initial = GameState(
      masterShips: {
        1: MasterShip(id: 1, name: 'A', shipTypeId: 2, slotCount: 2),
      },
      ships: {
        5: OwnedShip(id: 5, masterId: 1, level: 1, slotIds: [31, -1]),
      },
    );
    GameState applySlot(GameState state, int index) => reducer.reduce(
      state,
      kcsapiEvent(
        '/kcsapi/api_req_kaisou/slotset',
        {},
        requestParams: {
          'api_id': '5',
          'api_item_id': '32',
          'api_slot_idx': '$index',
        },
      ),
    );
    expect(applySlot(initial, 1).ships[5]?.slotIds, [31, 32]);
    final invalid = applySlot(initial, 32);
    expect(invalid.ships[5]?.slotIds, [31, -1]);
    expect(invalid.pendingExportShipIds, isEmpty);
    expect(applySlot(initial, 2).ships[5]?.slotIds, [31, -1]);
    final partial = initial.copyWith(
      ships: const {
        5: OwnedShip(id: 5, masterId: 1, level: 1, slotIds: [31]),
      },
    );
    expect(applySlot(partial, 1).ships[5]?.slotIds, [31, 32]);
  });

  test(
    'ST12 replaying a stopped quest cannot remove another accepted count',
    () {
      final reducer = GameStateReducer();
      var state = reducer.reduce(
        GameState.empty,
        kcsapiEvent(
          '/kcsapi/api_get_member/questlist',
          {
            'api_count': 2,
            'api_exec_count': 2,
            'api_page_count': 1,
            'api_list': [
              for (final id in [201, 210]) {'api_no': id, 'api_state': 2},
            ],
          },
          requestParams: {'api_tab_id': 0},
        ),
      );
      for (final sequence in [2, 3]) {
        state = reducer.reduce(
          state,
          kcsapiEvent(
            '/kcsapi/api_req_quest/stop',
            {},
            requestParams: {'api_quest_id': '201'},
            sequence: sequence,
          ),
        );
        expect(state.quests.keys, [210]);
        expect(state.availableQuests[201]?.isAccepted, isFalse);
        expect(state.activeQuestCount, 1);
      }
      state = reducer.reduce(
        state,
        kcsapiEvent(
          '/kcsapi/api_req_quest/start',
          {},
          requestParams: {'api_quest_id': '201'},
          sequence: 4,
        ),
      );
      expect(state.activeQuestCount, 2);
      state = reducer.reduce(
        state,
        kcsapiEvent(
          '/kcsapi/api_req_quest/stop',
          {},
          requestParams: {'api_quest_id': '201'},
          sequence: 5,
        ),
      );
      expect(state.activeQuestCount, 1);
    },
  );

  for (final extra in [false, true]) {
    test(
      'ST13 unresolved equipment gives no precise Formula 33 (extra=$extra)',
      () {
        const fleet = Fleet(id: 1, name: 'A', shipIds: [5]);
        final state = GameState(
          admiralLevel: 120,
          fleets: const [fleet],
          ships: {
            5: OwnedShip(
              id: 5,
              masterId: 1,
              level: 1,
              lineOfSight: 22,
              slotIds: [extra ? -1 : 31],
              extraSlotId: extra ? 31 : -1,
            ),
          },
        );
        final noMaster = state.copyWith(
          slotItems: const {
            31: OwnedSlotItem(instanceId: 31, masterSlotItemId: 5),
          },
        );
        expect(FleetMetrics.fromState(noMaster, fleet).formula33, isEmpty);
        expect(FleetMetrics.fromState(state, fleet).formula33, isEmpty);
        final complete = noMaster.copyWith(
          masterSlotItems: const {
            5: MasterSlotItem(id: 5, name: 'B', lineOfSight: 1),
          },
        );
        expect(FleetMetrics.fromState(complete, fleet).formula33, hasLength(4));
      },
    );
  }

  test('ST14 missing map rank cannot split the rank and map difficulty', () {
    final reducer = GameStateReducer();
    const state = GameState(
      mapDifficulties: {6201: 4},
      memberMapInfos: {
        6201: MemberMapInfo(
          id: 621,
          mapAreaId: 62,
          mapNo: 1,
          selectedRank: 4,
          isEvent: true,
        ),
      },
    );
    final next = reducer.reduce(
      state,
      kcsapiEvent(
        '/kcsapi/api_req_map/select_eventmap_rank',
        {},
        requestParams: {'api_maparea_id': '62', 'api_map_no': '1'},
      ),
    );
    expect(
      next.memberMapInfos[6201]?.selectedRank ?? 0,
      next.mapDifficulty(62, 1),
    );
    expect(next.mapDifficulty(62, 1), 4);
  });

  test(
    'ST15 a stale result for a different mission must not clear a new one',
    () {
      final reducer = GameStateReducer();
      const initial = GameState(
        fleets: [
          Fleet(id: 2, name: 'A', shipIds: [5]),
        ],
      );
      final started = reducer.reduce(
        initial,
        kcsapiEvent(
          '/kcsapi/api_req_mission/start',
          {
            'api_complatetime': DateTime.utc(
              2026,
              7,
              30,
              11,
            ).millisecondsSinceEpoch,
          },
          requestParams: {'api_deck_id': '2', 'api_mission_id': '6'},
        ),
      );
      expect(started.fleets.single.mission.isActive, isTrue);
      GameState settle(int missionId) => reducer.reduce(
        started,
        kcsapiEvent(
          '/kcsapi/api_req_mission/result',
          {'api_clear_result': 1},
          requestParams: {'api_deck_id': '2', 'api_mission_id': '$missionId'},
          sequence: 2,
        ),
      );
      expect(settle(6).fleets.single.mission.isActive, isFalse);
      final stale = settle(5);
      expect(stale.fleets.single.mission.isActive, isTrue);
      expect(stale.fleets.single.mission.missionId, 6);
      expect(stale.pendingExpeditionSupplyShipIds, isEmpty);
      final deckOnly = reducer.reduce(
        started,
        kcsapiEvent(
          '/kcsapi/api_req_mission/result',
          {'api_clear_result': 1},
          requestParams: {'api_deck_id': '2'},
          sequence: 3,
        ),
      );
      expect(deckOnly.fleets.single.mission.isActive, isFalse);
      expect(deckOnly.pendingExpeditionSupplyShipIds[2], {5});
    },
  );
}

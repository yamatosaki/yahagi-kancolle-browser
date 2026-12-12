import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/game_state/combat_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_page.dart';

const _port = '/kcsapi/api_port/port';
const _shipDeck = '/kcsapi/api_get_member/ship_deck';
const _fleetDeck = '/kcsapi/api_get_member/deck';
const _formation = '/kcsapi/api_req_hensei/change';
const _sortie = '/kcsapi/api_req_map/start';
const _presetDeck = '/kcsapi/api_get_member/preset_deck';
const _presetDelete = '/kcsapi/api_req_hensei/preset_delete';
const _fleetId = 'fleet:1';
const _presetId = 'preset:work';

void main() {
  test(
    'defaults to 49 and estimates at the exact deadline without duplicating',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.port({1: 43, 2: 46});
      expect(rig.team(_fleetId).threshold, 49);
      rig.controller.setTracked(_fleetId, true);
      rig.advance(180);
      expect(rig.team(_fleetId).minimumMorale, 46);
      expect(rig.notices, isEmpty);
      rig.advance(179);
      expect(rig.team(_fleetId).remaining, const Duration(seconds: 1));
      expect(rig.notices, isEmpty);
      rig.advance(1);
      expect(rig.team(_fleetId).minimumMorale, 49);
      expect(rig.notices.single.estimated, isTrue);

      await rig.port({1: 49, 2: 49});
      expect(rig.notices, hasLength(1));
      expect(rig.team(_fleetId).remaining, Duration.zero);
    },
  );

  test('saved 46 survives while absent thresholds default to 49', () async {
    SharedPreferences.setMockInitialValues({
      'account.101.moraleLookup.rules.v1': jsonEncode({
        _fleetId: {'tracked': true, 'threshold': 46},
        _presetId: {'tracked': true},
      }),
    });
    final rig = _Rig(preferences: await SharedPreferences.getInstance());
    addTearDown(rig.dispose);
    await rig.event(_presetDeck, {});
    await rig.port({1: 43, 2: 49});

    expect(rig.team(_fleetId).threshold, 46);
    expect(rig.team(_fleetId).tracked, isTrue);
    expect(rig.team(_presetId).threshold, 49);
    expect(rig.team(_presetId).tracked, isTrue);
    rig.advance(180);
    expect(rig.notices.single.teamId, _fleetId);
    expect(rig.notices.single.minimumCondition, 46);
    rig.advance(180);
    expect(rig.notices.last.teamId, _presetId);
    expect(rig.notices.last.minimumCondition, 49);
    expect(rig.notices, hasLength(2));
  });

  test('a contradictory port sample re-arms the correct team', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    await rig.port({1: 43, 2: 46});
    rig.controller.setTracked(_fleetId, true);
    rig.advance(360);
    await rig.port({1: 40, 2: 49});
    expect(rig.cleared, contains(_fleetId));
    expect(rig.team(_fleetId).minimumMorale, 40);
    expect(rig.team(_fleetId).remaining, const Duration(minutes: 9));
    rig.advance(60);
    await rig.port({1: 48, 2: 49});
    expect(rig.notices, hasLength(1));
    await rig.port({1: 49, 2: 49});
    expect(rig.notices, hasLength(2));
    expect(rig.notices.last.estimated, isFalse);
  });

  test(
    'matching port samples preserve the clock phase; slowest ship wins',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.port({1: 41, 2: 44});
      rig.advance(85);
      await rig.port({1: 41, 2: 44});
      expect(rig.team(_fleetId).remaining, const Duration(seconds: 455));
      await rig.event(_shipDeck, shipRows({2: 42}));
      final team = rig.team(_fleetId);
      expect(team.minimumMorale, 41);
      expect(team.remaining, const Duration(minutes: 9));
      expect(team.ships.first.remaining, const Duration(seconds: 455));
    },
  );

  test(
    'shared preset ships are unavailable on sortie until a fresh reading',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.event(_presetDeck, {});
      await rig.port({1: 43, 2: 46});
      rig.controller.setTracked(_fleetId, true);
      rig.controller.setTracked(_presetId, true);
      rig.state = rig.state.copyWith(
        combatState: const CombatState(isActive: true, sortieFleetId: 1),
      );
      await rig.event(_sortie, {});
      rig.advance(1200);
      expect(rig.team(_fleetId).activity, MoraleLookupActivity.sortie);
      expect(rig.team(_presetId).activity, MoraleLookupActivity.sortie);
      expect(
        rig.team(_presetId).ships.single.activity,
        MoraleLookupActivity.sortie,
      );
      expect(rig.team(_presetId).remaining, isNull);
      expect(rig.notices, isEmpty);

      rig.state = rig.state.copyWith(combatState: CombatState.empty);
      await rig.port({1: null, 2: 49});
      expect(rig.team(_fleetId).remaining, isNull);
      expect(rig.notices, isEmpty);
      await rig.port({1: 43, 2: 49});
      expect(rig.team(_presetId).remaining, const Duration(minutes: 6));
    },
  );

  test(
    'a partially deployed preset retains idle ship data and waits for a fresh return',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      rig.state = rig.state.copyWith(
        fleetPresets: const [
          FleetPreset(
            slot: 1,
            name: 'Recorded',
            shipIds: [1, 2],
            trackingId: 'work',
          ),
        ],
      );
      await rig.event(_presetDeck, {});
      await rig.port({1: 43, 2: 47});
      rig.controller.setTracked(_presetId, true);
      final idleFleet = rig.state.fleets.single;
      rig.state = rig.state.copyWith(
        fleets: const [
          Fleet(
            id: 2,
            name: 'Mission',
            shipIds: [1],
            mission: FleetMission(state: 1, missionId: 5),
          ),
          Fleet(id: 1, name: 'Patrol', shipIds: [2]),
        ],
      );
      await rig.event('/kcsapi/api_req_mission/start', {});
      final deployed = rig.team(_presetId);
      expect(deployed.activity, MoraleLookupActivity.expedition);
      expect(deployed.minimumMorale, isNull);
      expect(deployed.remaining, isNull);
      expect(deployed.ships.map((ship) => ship.activity), [
        MoraleLookupActivity.expedition,
        MoraleLookupActivity.idle,
      ]);
      expect(deployed.ships.map((ship) => ship.morale), [null, 47]);
      expect(deployed.ships.last.remaining, const Duration(minutes: 3));
      rig.advance(180);
      expect(rig.notices, isEmpty);

      rig.state = rig.state.copyWith(fleets: [idleFleet]);
      await rig.event('/kcsapi/api_req_mission/result', {});
      expect(rig.team(_presetId).activity, MoraleLookupActivity.idle);
      expect(rig.team(_presetId).minimumMorale, isNull);
      expect(rig.notices, isEmpty);
      await rig.port({1: 46, 2: 49});
      expect(rig.team(_presetId).minimumMorale, 46);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 3));
      expect(rig.notices, isEmpty);
      await rig.port({1: 49, 2: 49});
      expect(rig.team(_presetId).remaining, Duration.zero);
      expect(rig.notices.single.estimated, isFalse);
    },
  );

  test('sortie takes precedence in a mixed preset', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    rig.state = rig.state.copyWith(
      combatState: const CombatState(isActive: true, sortieFleetId: 1),
      fleets: const [
        Fleet(
          id: 2,
          name: 'Mission',
          shipIds: [2],
          mission: FleetMission(state: 1, missionId: 5),
        ),
        Fleet(id: 1, name: 'Patrol', shipIds: [1]),
      ],
      fleetPresets: const [
        FleetPreset(
          slot: 1,
          name: 'Recorded',
          shipIds: [2, 1, 3],
          trackingId: 'work',
        ),
      ],
    );
    await rig.event(_presetDeck, {});
    await rig.port({1: 43, 2: 44, 3: 45});
    final mixed = rig.team(_presetId);
    expect(mixed.activity, MoraleLookupActivity.sortie);
    expect(mixed.ships.map((ship) => ship.activity), [
      MoraleLookupActivity.expedition,
      MoraleLookupActivity.sortie,
      MoraleLookupActivity.idle,
    ]);
    expect(mixed.ships.map((ship) => ship.morale), [null, null, 45]);
    expect(mixed.ships.last.remaining, const Duration(minutes: 6));
    expect(mixed.remaining, isNull);
  });

  test(
    'replacing the crew re-baselines without pretending they recovered',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.event(_presetDeck, {});
      await rig.port({1: 43, 2: 49, 3: 55});
      rig.controller.setTracked(_fleetId, true);
      rig.state = rig.state.copyWith(
        fleets: const [
          Fleet(id: 1, name: 'Patrol', shipIds: [3, 2]),
        ],
      );
      await rig.event(_formation, {});
      expect(rig.team(_fleetId).remaining, Duration.zero);
      expect(rig.team(_presetId).minimumMorale, 43);
      expect(rig.notices, isEmpty);
    },
  );

  test('fractional matching samples do not push back a deadline', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    await rig.port({1: 43, 2: 46});
    rig.now = rig.now.add(const Duration(milliseconds: 900));
    await rig.port({1: 43, 2: 46});
    rig.now = rig.now.add(const Duration(milliseconds: 900));
    await rig.port({1: 43, 2: 46});
    expect(rig.team(_fleetId).remaining, const Duration(milliseconds: 358200));
  });

  test('display recovery continues past a lower reminder threshold', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    await rig.port({1: 43, 2: 49});
    rig.controller.setThreshold(_fleetId, 46);
    Duration displayRemaining() =>
        rig.controller.displayRefreshRemaining(rig.team(_fleetId));

    expect(rig.team(_fleetId).remaining, const Duration(minutes: 3));
    expect(displayRemaining(), const Duration(minutes: 6));
    rig.advance(180);
    expect(rig.team(_fleetId).minimumMorale, 46);
    expect(rig.team(_fleetId).remaining, Duration.zero);
    expect(displayRemaining(), const Duration(minutes: 3));
    rig.advance(180);
    expect(rig.team(_fleetId).minimumMorale, 49);
    expect(displayRemaining(), Duration.zero);
  });

  test('an older unusable port preserves a newer observation', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    final older = rig.now;
    rig.advance(60);
    await rig.port({1: 43, 2: 49});
    await rig.event(_port, const {'api_ship': null}, capturedAt: older);
    expect(rig.team(_fleetId).minimumMorale, 43);
    expect(rig.team(_fleetId).remaining, const Duration(minutes: 6));
  });

  test(
    'a port discarded by the capture gate cannot publish an old estimate',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.port({1: 43, 2: 49});
      rig.controller.setTracked(_fleetId, true);
      rig.controller.discardInvalidPort(
        rig.now.subtract(const Duration(seconds: 1)),
      );
      expect(rig.team(_fleetId).minimumMorale, 43);

      rig.now = rig.now.add(const Duration(minutes: 6));
      rig.controller.discardInvalidPort(
        rig.now.add(const Duration(seconds: 30)),
      );
      expect(rig.team(_fleetId).minimumMorale, isNull);
      expect(rig.team(_fleetId).remaining, isNull);
      expect(rig.notices, isEmpty);
    },
  );

  test(
    'ship readings after a gap cannot re-arm a fleet notification',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.port({1: 43, 2: 49});
      rig.controller.setTracked(_fleetId, true);

      rig.controller.interruptCaptureContinuity();
      await rig.event(_shipDeck, shipRows({1: 43, 2: 49}));
      expect(rig.team(_fleetId).remaining, const Duration(minutes: 6));
      rig.advance(360);
      expect(rig.team(_fleetId).minimumMorale, 49);
      expect(rig.notices, isEmpty);

      rig.state = rig.state.copyWith(
        fleets: [
          Fleet(
            id: 1,
            name: 'Patrol',
            shipIds: const [1, 2],
            mission: FleetMission(completionTime: rig.now),
          ),
        ],
      );
      await rig.port({1: 46, 2: 49});
      rig.advance(180);
      expect(rig.notices.single.teamId, _fleetId);
    },
  );

  test(
    'entering an expedition clears a visible estimate without replaying it',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.port({1: 43, 2: 46});
      rig.controller.setTracked(_fleetId, true);
      rig.advance(360);
      expect(rig.notices, hasLength(1));
      rig.cleared.clear();
      rig.state = rig.state.copyWith(
        fleets: [
          Fleet(
            id: 1,
            name: 'Patrol',
            shipIds: const [1, 2],
            mission: FleetMission(
              state: 1,
              missionId: 2,
              completionTime: rig.now.add(const Duration(hours: 1)),
            ),
          ),
        ],
      );
      await rig.event('/kcsapi/api_req_mission/start', {});
      expect(rig.team(_fleetId).activity, MoraleLookupActivity.expedition);
      rig.advance(600);
      expect(rig.cleared, [_fleetId]);
      expect(rig.notices, hasLength(1));
      rig.state = rig.state.copyWith(
        fleets: const [
          Fleet(id: 1, name: 'Patrol', shipIds: [1, 2]),
        ],
      );
      await rig.port({1: 49, 2: 49});
      expect(rig.team(_fleetId).remaining, Duration.zero);
      expect(rig.notices, hasLength(1));
    },
  );

  test(
    'cached presets display fresh port values but never replay ready on confirm',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      rig.state = rig.state.copyWith(hasLiveFleetPresets: false);
      await rig.event(_formation, {});
      rig.controller.setTracked(_presetId, true);

      expect(rig.controller.presetsLoaded, isFalse);
      expect(rig.team(_presetId).minimumMorale, isNull);
      expect(rig.team(_presetId).remaining, isNull);
      expect(rig.team(_presetId).ships.single.morale, isNull);

      await rig.port({1: 43, 2: 49});
      expect(rig.controller.presetsLoaded, isFalse);
      expect(rig.team(_presetId).minimumMorale, 43);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 6));
      expect(rig.team(_presetId).ships.single.morale, 43);
      rig.advance(180);
      expect(rig.team(_presetId).minimumMorale, 46);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 3));
      rig.advance(180);
      expect(rig.team(_presetId).minimumMorale, 49);
      expect(rig.team(_presetId).remaining, Duration.zero);
      expect(rig.notices, isEmpty);

      rig.state = rig.state.copyWith(hasLiveFleetPresets: true);
      await rig.event(_presetDeck, {});
      expect(rig.controller.presetsLoaded, isTrue);
      expect(rig.team(_presetId).remaining, Duration.zero);
      expect(rig.notices, isEmpty);
    },
  );

  test(
    'a confirmed cached preset still cooling can notify at its original deadline',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      rig.state = rig.state.copyWith(hasLiveFleetPresets: false);
      await rig.port({1: 43, 2: 49});
      rig.controller.setTracked(_presetId, true);
      rig.advance(180);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 3));
      expect(rig.notices, isEmpty);

      rig.state = rig.state.copyWith(hasLiveFleetPresets: true);
      await rig.event(_presetDeck, {});
      expect(rig.team(_presetId).remaining, const Duration(minutes: 3));
      expect(rig.notices, isEmpty);
      rig.advance(179);
      expect(rig.notices, isEmpty);
      rig.advance(1);
      expect(rig.notices.single.teamId, _presetId);
      expect(rig.notices.single.minimumCondition, 49);
      expect(rig.notices.single.estimated, isTrue);
      await rig.port({1: 49, 2: 49});
      expect(rig.notices, hasLength(1));
    },
  );

  test(
    'cached roster aggregation requires a fresh observation for every ship',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      rig.state = rig.state.copyWith(
        hasLiveFleetPresets: false,
        fleetPresets: const [
          FleetPreset(
            slot: 1,
            name: 'Recorded',
            shipIds: [1, 3],
            trackingId: 'work',
          ),
        ],
      );
      await rig.port({1: 46, 3: 44});
      expect(rig.team(_presetId).minimumMorale, 44);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 6));

      await rig.port({3: 44});
      expect(rig.team(_presetId).minimumMorale, isNull);
      expect(rig.team(_presetId).remaining, isNull);
      expect(rig.team(_presetId).ships.map((ship) => ship.morale), [null, 44]);
      await rig.event(_shipDeck, shipRows({1: 47}));
      expect(rig.team(_presetId).minimumMorale, 44);
      expect(rig.team(_presetId).remaining, const Duration(minutes: 6));

      rig.controller.interruptCaptureContinuity();
      expect(rig.team(_presetId).minimumMorale, isNull);
      expect(rig.team(_presetId).remaining, isNull);
      expect(rig.team(_presetId).ships.map((ship) => ship.morale), [
        null,
        null,
      ]);
    },
  );

  test(
    'a capture gap hides sortie until there is a fresh sortie start',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      rig.state = rig.state.copyWith(
        combatState: const CombatState(isActive: true, sortieFleetId: 1),
      );
      await rig.event(_presetDeck, {});
      expect(rig.team(_presetId).activity, MoraleLookupActivity.sortie);

      rig.controller.interruptCaptureContinuity();
      expect(rig.team(_presetId).activity, MoraleLookupActivity.idle);
      await rig.event(_formation, {});
      await rig.event(_shipDeck, shipRows({1: 43}));
      expect(rig.team(_presetId).activity, MoraleLookupActivity.idle);
      expect(rig.team(_presetId).remaining, isNull);

      rig.state = rig.state.copyWith(
        combatState: const CombatState(
          isActive: true,
          sortieFleetId: 1,
          mapArea: 2,
        ),
      );
      await rig.event(_sortie, {});
      expect(rig.team(_presetId).activity, MoraleLookupActivity.sortie);
      expect(rig.team(_fleetId).activity, MoraleLookupActivity.sortie);
      expect(rig.controller.presetsLoaded, isFalse);
      expect(rig.notices, isEmpty);
    },
  );

  test('only a freshly observed fleet regains an expedition badge', () async {
    final rig = _Rig();
    addTearDown(rig.dispose);
    const oldFleet = Fleet(
      id: 1,
      name: 'Patrol',
      shipIds: [1, 2],
      mission: FleetMission(state: 1, missionId: 5),
    );
    rig.state = rig.state.copyWith(fleets: const [oldFleet]);
    await rig.event(_presetDeck, {});
    expect(rig.team(_presetId).activity, MoraleLookupActivity.expedition);

    rig.controller.interruptCaptureContinuity();
    expect(rig.team(_presetId).activity, MoraleLookupActivity.idle);
    const otherFleet = Fleet(
      id: 2,
      name: 'Escort',
      shipIds: [3],
      mission: FleetMission(state: 1, missionId: 6),
    );
    rig.state = rig.state.copyWith(fleets: const [oldFleet, otherFleet]);
    await rig.event('/kcsapi/api_req_mission/start', {});
    expect(rig.team('fleet:2').activity, MoraleLookupActivity.expedition);
    expect(rig.team(_presetId).activity, MoraleLookupActivity.idle);

    final freshFleet = Fleet(
      id: 1,
      name: 'Patrol',
      shipIds: const [1, 2],
      mission: FleetMission(state: 1, missionId: 5, completionTime: rig.now),
    );
    rig.state = rig.state.copyWith(fleets: [freshFleet, otherFleet]);
    await rig.event(_fleetDeck, {});
    expect(rig.team(_presetId).activity, MoraleLookupActivity.expedition);
    expect(rig.team(_fleetId).activity, MoraleLookupActivity.expedition);
    expect(rig.controller.presetsLoaded, isFalse);
    expect(rig.notices, isEmpty);
  });

  test(
    'invalidating a live preset keeps its rule and projection without notifying',
    () async {
      final rig = _Rig();
      addTearDown(rig.dispose);
      await rig.event(_presetDeck, {});
      await rig.port({1: 43, 2: 46});
      rig.controller.setTracked(_presetId, true);
      rig.state = rig.state.copyWith(hasLiveFleetPresets: false);
      await rig.event('/kcsapi/api_req_hensei/preset_register', {});
      rig.advance(360);
      expect(rig.controller.presetsLoaded, isFalse);
      expect(rig.team(_presetId).minimumMorale, 49);
      expect(rig.team(_presetId).remaining, Duration.zero);
      expect(rig.team(_presetId).tracked, isTrue);
      expect(rig.notices, isEmpty);
      rig.state = rig.state.copyWith(hasLiveFleetPresets: true);
      await rig.event(_presetDeck, {});
      expect(rig.team(_presetId).remaining, Duration.zero);
      expect(rig.notices, isEmpty);
    },
  );

  test(
    'preset rules survive reorder, but deletion and account changes separate them',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final rig = _Rig(preferences: prefs);
      addTearDown(rig.dispose);
      await rig.event(_presetDeck, {});
      await rig.port({1: 30, 2: 46});
      rig.controller.setThreshold(_presetId, 46);
      rig.controller.setTracked(_presetId, true);
      rig.state = rig.state.copyWith(
        fleetPresets: const [
          FleetPreset(
            slot: 9,
            name: 'Recorded',
            shipIds: [1],
            trackingId: 'work',
          ),
        ],
      );
      await rig.event('/kcsapi/api_req_hensei/preset_order_change', {});
      expect(rig.team(_presetId).threshold, 46);
      expect(rig.team(_presetId).tracked, isTrue);
      rig.state = rig.state.copyWith(fleetPresets: const []);
      await rig.event(_presetDelete, {});
      expect(rig.controller.teams.any((team) => team.id == _presetId), isFalse);
      expect(rig.cleared, contains(_presetId));
      rig.session.selectMember(202);
      rig.state = rig.state.copyWith(memberId: 202);
      await rig.port({1: 43, 2: 46});
      expect(rig.team(_fleetId).tracked, isFalse);
      expect(rig.notices, isEmpty);
    },
  );
}

List<Map<String, Object?>> shipRows(Map<int, int?> conditions) => [
  for (final entry in conditions.entries)
    {'api_id': entry.key, if (entry.value != null) 'api_cond': entry.value},
];

final class _Rig {
  _Rig({SharedPreferences? preferences}) {
    controller = MoraleLookupController(
      accountSession: session,
      stateProvider: () => state,
      waitForGameState: () async {},
      preferences: preferences,
      clock: () => now,
      onRecovery: notices.add,
      onClearTeam: cleared.add,
    );
  }

  final AccountSession session = AccountSession(initialMemberId: 101);
  final notices = <MoraleLookupNotice>[];
  final cleared = <String>[];
  DateTime now = DateTime.utc(2026, 12, 10, 18);
  late final MoraleLookupController controller;
  GameState state = const GameState(
    memberId: 101,
    hasPortData: true,
    hasLiveFleetPresets: true,
    fleets: [
      Fleet(id: 1, name: 'Patrol', shipIds: [1, 2]),
    ],
    fleetPresets: [
      FleetPreset(slot: 1, name: 'Recorded', shipIds: [1], trackingId: 'work'),
    ],
    ships: {
      1: OwnedShip(id: 1, masterId: 1, level: 99),
      2: OwnedShip(id: 2, masterId: 2, level: 99),
      3: OwnedShip(id: 3, masterId: 3, level: 99),
    },
  );

  Future<void> port(Map<int, int?> conditions) =>
      event(_port, {'api_ship': shipRows(conditions)});

  Future<void> event(String path, Object data, {DateTime? capturedAt}) async {
    controller.accept(
      CapturedApiEvent(
        path: path,
        responseBody: jsonEncode({'api_result': 1, 'api_data': data}),
        source: CaptureSource.manual,
        capturedAt: capturedAt ?? now,
      ),
    );
    await controller.idle;
  }

  MoraleLookupTeamView team(String id) =>
      controller.teams.firstWhere((team) => team.id == id);

  void advance(int seconds) {
    now = now.add(Duration(seconds: seconds));
    controller.refresh();
  }

  void dispose() {
    controller.dispose();
    session.dispose();
  }
}

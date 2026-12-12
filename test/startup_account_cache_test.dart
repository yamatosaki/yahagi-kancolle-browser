import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_serializer.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_store.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_engine.dart';
import 'package:yahagi_kancolle_browser/src/quest/shared_preferences_quest_store.dart';

const _shared = 'game_state.shared.v1';
const _personal = 'account.17.game_state.v1';
const _another = 'account.23.game_state.v1';
const _quests = 'account.17.quests.v1';
const _otherQuests = 'account.23.quests.v1';
const _otherData = '{"memberId":23,"admiralLevel":19}';
const _otherList = '[{"id":911,"title":"Other"}]';
const _preset = {
  'slot': 2,
  'name': 'Saved fleet',
  'shipIds': [701, 702],
  'trackingId': 'synthetic-17',
};

final _validAccount = jsonEncode(
  GameStateSerializer.personalData(
    const GameState(
      memberId: 17,
      admiralLevel: 8,
      fleetPresetCapacity: 4,
      fleetPresets: [
        FleetPreset(
          slot: 2,
          name: 'Saved fleet',
          shipIds: [701, 702],
          trackingId: 'synthetic-17',
        ),
      ],
      // This stale inventory is not a source of live safety information.
      ships: {900: OwnedShip(id: 900, masterId: 1, level: 30)},
      quests: {
        101: GameQuest(
          id: 101,
          title: 'Fallback',
          detail: 'Synthetic',
          category: 1,
          type: 1,
          state: 2,
          progressFlag: 0,
        ),
      },
    ),
  ),
);

final _validShared = jsonEncode(
  GameStateSerializer.sharedData(
    const GameState(
      hasMasterData: true,
      masterShips: {1: MasterShip(id: 1, name: 'Master', shipTypeId: 2)},
    ),
  ),
);

const _validQuestList =
    '[{"id":102,"title":"Dedicated","detail":"Synthetic",'
    '"category":1,"type":1,"state":2,"progressFlag":0}]';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    final previous = GameStateController.disableTimerForTest;
    GameStateController.disableTimerForTest = true;
    addTearDown(() => GameStateController.disableTimerForTest = previous);
  });

  for (final (label, value) in <(String, Object?)>[
    ('missing', null),
    ('valid', _validShared),
    ('unexpected boolean', true),
    ('truncated JSON', '{"masterShips":'),
    ('JSON list', '[]'),
    ('invalid nested master', '{"masterShips":false}'),
    ('overflowing master', '{"masterShips":1e999}'),
    ('overflowing nested master', '{"masterShips":{"4":{"sortNo":-1e999}}}'),
  ]) {
    test(
      'Private preset survives a $label shared cache and the next save',
      () async {
        final prefs = await _seed(shared: value, quests: _validQuestList);
        final store = GameStateStore();
        final before = await store.loadForAccount(17);
        expect(prefs.get(_personal), _validAccount);
        expect(prefs.get(_shared), value);
        final controller = await _connect(store);

        // A live port without a preset list must not replace good private
        // presets with the result of a failed shared-cache decode.
        await store.flush();
        final written = jsonDecode(prefs.getString(_personal)!) as Map;
        expect(written['memberId'], 17);
        expect(written['admiralLevel'], 72);
        expect(written['fleetPresets'], [_preset]);
        expect(written['fleetPresetCapacity'], 4);
        expect(prefs.get(_quests), _validQuestList);
        _checkOther(prefs);
        _checkPreset(before);
        _checkPreset(controller.state);
        expect(controller.state.quests[102]?.title, 'Dedicated');
        final restored = await GameStateStore().loadForAccount(17);
        _checkPreset(restored);
        expect(restored.admiralLevel, 72);
        if (value == _validShared) {
          expect(before.masterShips[1]?.name, 'Master');
          expect(restored.masterShips[1]?.name, 'Master');
        } else {
          expect(before.masterShips, isEmpty);
          expect(prefs.get(_shared), value);
        }
      },
    );
  }

  for (final (label, raw, id, title) in <(String, Object?, int, String)>[
    ('absent', null, 101, 'Fallback'),
    ('valid', _validQuestList, 102, 'Dedicated'),
    ('broken JSON', '[', 101, 'Fallback'),
    ('unexpected integer', 999, 101, 'Fallback'),
    ('unexpected bool', false, 101, 'Fallback'),
  ]) {
    test('First live port applies with $label dedicated quest cache', () async {
      final prefs = await _seed(quests: raw);
      final store = GameStateStore();
      final controller = await _connect(store);
      await store.flush();

      expect(controller.state.quests.keys, unorderedEquals([id]));
      expect(controller.state.quests[id]?.title, title);
      _checkPreset(controller.state);
      // A port is not an authoritative quest list.
      expect(prefs.containsKey(_quests), raw != null);
      expect(prefs.get(_quests), raw);
      _checkOther(prefs);
      final restored = await GameStateStore().loadForAccount(17);
      expect(restored.quests[id]?.title, title);
      _checkPreset(restored);
    });
  }

  test('Shared data cannot supply another owner’s private fields', () async {
    final polluted = jsonEncode({
      ...jsonDecode(_validShared) as Map,
      ...jsonDecode(_validAccount) as Map,
      'memberId': 23,
    });
    final prefs = await _seed(shared: polluted);
    await prefs.setString(_personal, '{"memberId":17,"admiralLevel":1}');
    final state = await GameStateStore().loadForAccount(17);
    expect(state.memberId, 17);
    expect(state.masterShips[1]?.name, 'Master');
    expect(state.fleetPresets, isNull);
    expect(state.quests, isEmpty);
    expect(state.ships, isEmpty);
    expect(prefs.get(_shared), polluted);
    _checkOther(prefs);
  });

  test('Shared cache failure never admits a different owner', () async {
    final prefs = await _seed(shared: true);
    await prefs.setString(_personal, _otherData);
    final result = await GameStateStore().loadForAccount(17);
    expect(result.memberId, 0);
    expect(result.admiralLevel, 0);
    expect(result.fleetPresets, isNull);
    expect(prefs.get(_personal), _otherData);
    _checkOther(prefs);
  });
}

Future<SharedPreferences> _seed({Object? shared, Object? quests}) async {
  SharedPreferences.setMockInitialValues({
    'game_state.legacy_migrated.v1': true,
    _personal: _validAccount,
    _shared: ?shared,
    _quests: ?quests,
    _another: _otherData,
    _otherQuests: _otherList,
  });
  return SharedPreferences.getInstance();
}

Future<GameStateController> _connect(GameStateStore store) async {
  final session = AccountSession();
  addTearDown(session.dispose);
  final controller = GameStateController(
    accountSession: session,
    gameStateStore: store,
    questStore: SharedPreferencesQuestStore(accountSession: session),
    questProgress: QuestProgressEngine(
      goals: const {},
      storage: PreferencesQuestProgressStorage(),
    ),
  );
  addTearDown(() async {
    controller.dispose();
    await store.flush();
  });
  await controller.initialize();
  expect(controller.state.memberId, 0);
  expect(controller.state.fleetPresets, isNull);
  expect(controller.state.quests, isEmpty);
  expect(controller.state.ships, isEmpty);

  // Keep the same event instance for the controller's identity check.
  final event = CapturedApiEvent(
    path: '/kcsapi/api_port/port',
    responseBody: jsonEncode({
      'api_result': 1,
      'api_data': {
        'api_basic': {'api_member_id': 17, 'api_level': 72},
        'api_ship': [],
        'api_deck_port': [],
      },
    }),
    source: CaptureSource.manual,
    capturedAt: DateTime.utc(2026, 12, 12),
    sequence: 1,
  );
  session.accept(event);
  expect(session.current.memberId, 17);
  controller.accept(event);
  await controller.idle;
  expect(controller.lastError, isNull);
  expect(controller.didApplyPort(event), isTrue);
  expect(controller.state.memberId, 17);
  expect(controller.state.hasPortData, isTrue);
  expect(controller.state.admiralLevel, 72);
  expect(controller.state.ships, isEmpty);
  return controller;
}

void _checkPreset(GameState value) {
  expect(value.memberId, 17);
  expect(value.fleetPresetCapacity, 4);
  expect(value.hasLiveFleetPresets, isFalse);
  expect(value.fleetPresets, hasLength(1));
  final preset = value.fleetPresets!.single;
  expect(preset.slot, 2);
  expect(preset.trackingId, 'synthetic-17');
  expect(preset.shipIds, [701, 702]);
  expect(preset.name, 'Saved fleet');
}

void _checkOther(SharedPreferences prefs) {
  expect(prefs.get(_another), _otherData);
  expect(prefs.get(_otherQuests), _otherList);
}

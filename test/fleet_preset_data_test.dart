import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/native_game_capture_script.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_reducer.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_serializer.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_store.dart';

import 'fixtures/kcsapi_fixtures.dart';

const _list = '/kcsapi/api_get_member/preset_deck';
const _register = '/kcsapi/api_req_hensei/preset_register';
const _delete = '/kcsapi/api_req_hensei/preset_delete';
const _reorder = '/kcsapi/api_req_hensei/preset_order_change';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved preset paths reach the renderer bridge and reducer', () {
    final script = buildNativeGameCaptureScript();
    final reducer = GameStateReducer();
    for (final path in [_list, _register, _delete, _reorder]) {
      expect(script, contains(path));
      expect(reducer.supportsPath(path), isTrue);
    }
  });

  test('only a valid list distinguishes empty slots from unknown presets', () {
    final reducer = GameStateReducer();
    expect(GameState.empty.fleetPresets, isNull);
    final populated = _snapshot(reducer, GameState.empty, [
      _record(2, '7图', [101, 102, -1]),
      _record(1, '3图', [103]),
    ]);
    expect(populated.fleetPresetCapacity, 12);
    expect(populated.hasLiveFleetPresets, isTrue);
    expect(populated.fleetPresets?.map((preset) => preset.slot), [1, 2]);
    expect(populated.fleetPresets?.last.shipIds, [101, 102]);
    expect(
      reducer.reduce(populated, kcsapiEvent(_list, {'api_max_num': 12})),
      same(populated),
    );
    expect(
      _snapshot(reducer, populated, [
        _record(1, 'Bad roster', [0, -2]),
      ]),
      same(populated),
    );
    final empty = _snapshot(reducer, populated, []);
    expect(empty.fleetPresets, isEmpty);
    expect(empty.hasLiveFleetPresets, isTrue);
  });

  test(
    'observed reorder moves identities and registration updates the roster',
    () {
      final reducer = GameStateReducer();
      final populated = _snapshot(reducer, GameState.empty, [
        _record(1, '3图', [103]),
        _record(2, '7图', [101, 102]),
      ]);
      final firstId = populated.fleetPresets!.first.trackingId;
      final secondId = populated.fleetPresets!.last.trackingId;
      final reordered = reducer.reduce(
        populated,
        kcsapiEvent(
          _reorder,
          null,
          includeApiData: false,
          requestParams: {'api_preset_from': '1', 'api_preset_to': '2'},
        ),
      );
      expect(reordered.fleetPresets?.map((preset) => preset.trackingId), [
        secondId,
        firstId,
      ]);
      final replaced = reducer.reduce(
        reordered,
        kcsapiEvent(_register, _record(1, '7图更新', [102, 109])),
      );
      expect(replaced.fleetPresets?.first.trackingId, secondId);
      expect(replaced.fleetPresets?.first.name, '7图更新');
      expect(replaced.fleetPresets?.first.shipIds, [102, 109]);

      final deleted = reducer.reduce(
        replaced,
        kcsapiEvent(
          _delete,
          null,
          includeApiData: false,
          requestParams: {'api_preset_no': '1'},
        ),
      );
      expect(deleted.fleetPresets?.single.trackingId, firstId);
      final reused = reducer.reduce(
        deleted,
        kcsapiEvent(_register, _record(1, '7图更新', [102, 109])),
      );
      expect(reused.fleetPresets?.first.trackingId, isNot(secondId));
    },
  );

  test('complete refresh migrates only a unique exact match across slots', () {
    final reducer = GameStateReducer();
    final populated = _snapshot(reducer, GameState.empty, [
      _record(1, '相同', [101]),
      _record(2, '相同', [101]),
      _record(3, '7图', [102, 103]),
    ]);
    final ids = populated.fleetPresets!
        .map((preset) => preset.trackingId)
        .toList();
    final rematched = _snapshot(reducer, populated, [
      _record(3, '相同', [101]),
      _record(4, '7图', [102, 103]),
    ]);
    expect(rematched.fleetPresets?.first.trackingId, isNot(isIn(ids)));
    expect(rematched.fleetPresets?.last.trackingId, ids.last);
    final refreshed = _snapshot(reducer, rematched, [
      _record(3, '相同', [101]),
      _record(4, '7图', [102, 103]),
    ]);
    expect(refreshed, same(rematched));
  });

  test(
    'unsupported successful mutations invalidate and require a full refresh',
    () {
      final reducer = GameStateReducer();
      final live = _snapshot(reducer, GameState.empty, [
        _record(1, '7图', [101]),
      ]);
      final trackingId = live.fleetPresets!.single.trackingId;
      for (final event in [
        kcsapiEvent(_register, null, includeApiData: false),
        kcsapiEvent(_register, _record(1, '坏名单', [-2])),
        kcsapiEvent(_register, _record(99, '槽位不存在', [102])),
        kcsapiEvent(
          _register,
          _record(1, '请求不一致', [102]),
          requestParams: {'api_preset_no': '2'},
        ),
        kcsapiEvent(_delete, null, requestParams: {'api_preset_no': 'bad'}),
        kcsapiEvent(_reorder, null, requestParams: {'api_preset_from': '1'}),
        kcsapiEvent(
          _reorder,
          null,
          requestParams: {'api_preset_from': '1', 'api_preset_to': '99'},
        ),
      ]) {
        final stale = reducer.reduce(live, event);
        expect(stale.hasLiveFleetPresets, isFalse, reason: event.path);
        expect(stale.fleetPresets, same(live.fleetPresets));
        final registered = kcsapiEvent(_register, _record(1, '7图', [102]));
        expect(reducer.reduce(stale, registered), same(stale));
        final refreshed = _snapshot(reducer, stale, [
          _record(1, '7图', [101]),
        ]);
        expect(refreshed.hasLiveFleetPresets, isTrue);
        expect(refreshed.fleetPresets?.single.trackingId, trackingId);
        final updated = reducer.reduce(refreshed, registered);
        expect(updated.fleetPresets?.single.shipIds, [102]);
        expect(updated.fleetPresets?.single.trackingId, trackingId);
      }
    },
  );

  test(
    'unchanged duplicate slots lose ambiguous IDs only after a capture gap',
    () {
      final reducer = GameStateReducer();
      final records = [
        _record(1, '相同', [101]),
        _record(2, '相同', [101]),
        _record(3, '唯一', [102]),
      ];
      final live = _snapshot(reducer, GameState.empty, records);
      final ids = live.fleetPresets!
          .map((preset) => preset.trackingId)
          .toList();
      expect(_snapshot(reducer, live, records), same(live));

      final stale = live.copyWith(hasLiveFleetPresets: false);
      final refreshed = _snapshot(reducer, stale, records);
      expect(refreshed.hasLiveFleetPresets, isTrue);
      expect(refreshed.fleetPresets?.elementAt(0).trackingId, isNot(isIn(ids)));
      expect(refreshed.fleetPresets?.elementAt(1).trackingId, isNot(isIn(ids)));
      expect(refreshed.fleetPresets?.elementAt(2).trackingId, ids.last);
    },
  );

  test('cached identities survive while live freshness starts false', () {
    final reducer = GameStateReducer();
    final live = _snapshot(reducer, const GameState(memberId: 17), [
      _record(1, '7图', [101, 102]),
    ]);
    final restored = GameStateSerializer.deserialize(
      GameStateSerializer.serialize(live),
    );
    expect(restored.hasLiveFleetPresets, isFalse);
    expect(restored.fleetPresetCapacity, 12);
    expect(
      restored.fleetPresets?.single.trackingId,
      live.fleetPresets?.single.trackingId,
    );
    expect(restored.fleetPresets?.single.shipIds, [101, 102]);
    expect(
      reducer.reduce(restored, kcsapiEvent(_register, _record(1, '换队', [201]))),
      same(restored),
    );
    expect(
      GameStateSerializer.deserialize('{"memberId":17}').fleetPresets,
      isNull,
    );
    final confirmed = _snapshot(reducer, restored, [
      _record(1, '7图', [101, 102]),
    ]);
    expect(confirmed.hasLiveFleetPresets, isTrue);
    expect(
      confirmed.fleetPresets?.single.trackingId,
      live.fleetPresets?.single.trackingId,
    );
  });

  test('preset cache is restored only for the verified account', () async {
    final wasTimerDisabled = GameStateController.disableTimerForTest;
    addTearDown(
      () => GameStateController.disableTimerForTest = wasTimerDisabled,
    );
    GameStateController.disableTimerForTest = true;
    SharedPreferences.setMockInitialValues({});
    final store = GameStateStore();
    final reducer = GameStateReducer();
    final accountA = _snapshot(reducer, const GameState(memberId: 17), [
      _record(1, 'Account A', [101, 102]),
    ]);
    final accountB = _snapshot(reducer, const GameState(memberId: 28), [
      _record(1, 'Account B', [201]),
    ]);
    store.save(accountA);
    store.save(accountB);
    await store.flush();

    final session = AccountSession();
    final controller = GameStateController(
      accountSession: session,
      gameStateStore: store,
    );
    addTearDown(session.dispose);
    addTearDown(controller.dispose);
    await controller.initialize();
    controller.accept(
      kcsapiEvent('/kcsapi/api_get_member/require_info', {
        'api_basic': {'api_member_id': 17},
      }),
    );
    await controller.idle;
    expect(session.current.isKnown, isFalse);
    expect(controller.state.fleetPresets, isNull);
    await store.flush();

    final verifyA = kcsapiEvent('/kcsapi/api_get_member/basic', {
      'api_member_id': 17,
    });
    session.accept(verifyA);
    controller.accept(verifyA);
    await controller.idle;
    expect(
      controller.state.fleetPresets?.single.trackingId,
      accountA.fleetPresets?.single.trackingId,
    );
    expect(controller.state.hasLiveFleetPresets, isFalse);

    final verifyB = kcsapiEvent('/kcsapi/api_get_member/basic', {
      'api_member_id': 28,
    });
    session.accept(verifyB);
    expect(controller.state.fleetPresets, isNull);
    controller.accept(verifyB);
    await controller.idle;
    expect(
      controller.state.fleetPresets?.single.trackingId,
      accountB.fleetPresets?.single.trackingId,
    );
    expect(controller.state.hasLiveFleetPresets, isFalse);
    await store.flush();
  });
}

Map<String, Object?> _record(int slot, String name, List<int> shipIds) => {
  'api_preset_no': slot,
  'api_name': name,
  'api_name_id': '',
  'api_ship': shipIds,
};

GameState _snapshot(
  GameStateReducer reducer,
  GameState state,
  List<Map<String, Object?>> records,
) => reducer.reduce(
  state,
  kcsapiEvent(_list, {
    'api_max_num': 12,
    'api_deck': {
      for (final record in records) '${record['api_preset_no']}': record,
    },
  }),
);

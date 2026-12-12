import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/bridge/capture_event_sequence_gate.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_reducer.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  for (final (path, param, item) in [
    ('nyukyo/speedchange', 'api_ndock_id', GameResourceType.instantRepair),
    (
      'kousyou/createship_speedchange',
      'api_kdock_id',
      GameResourceType.instantBuild,
    ),
  ]) {
    test('repeat success for the same dock with increasing sequence $path', () {
      final reducer = GameStateReducer();
      final gate = CaptureEventSequenceGate();
      var state = reducer.reduce(GameState.empty, portEvent);
      final original = state.resource(item)!;
      for (final sequence in [2, 3]) {
        final event = kcsapiEvent(
          '/kcsapi/api_req_$path',
          const {},
          includeApiData: false,
          requestParams: {param: '1'},
          sequence: sequence,
          capturedAt: portEvent.capturedAt.add(
            Duration(milliseconds: sequence),
          ),
        );
        expect(gate.accept(event), isTrue);
        expect(gate.accept(event), isFalse);
        state = reducer.reduce(state, event);
        if (item == GameResourceType.instantRepair) {
          expect(state.repairDocks.first.isRepairing, isFalse);
          expect(state.ships[9002]!.currentHp, state.ships[9002]!.maxHp);
        } else {
          expect(state.constructionDocks.first.state, 3);
        }
        expect(
          state.resource(item),
          original - 1,
          reason: 'sequence $sequence',
        );
      }
    });

    test('missing dock snapshot retains the existing handling for $path', () {
      final reducer = GameStateReducer();
      final before = reducer
          .reduce(GameState.empty, portEvent)
          .copyWith(repairDocks: const [], constructionDocks: const []);
      final after = reducer.reduce(
        before,
        kcsapiEvent(
          '/kcsapi/api_req_$path',
          const {},
          includeApiData: false,
          requestParams: {param: '1'},
        ),
      );
      expect(after.repairDocks, isEmpty);
      expect(after.constructionDocks, isEmpty);
      final cost = item == GameResourceType.instantRepair ? 0 : 1;
      expect(after.resource(item), before.resource(item)! - cost);
    });
  }

  test('a later large construction on the same dock costs ten again', () {
    final reducer = GameStateReducer();
    final initial = reducer.reduce(GameState.empty, portEvent);
    var state = initial;
    for (final sequence in [2, 3, 4]) {
      if (sequence == 4) {
        state = state.copyWith(constructionDocks: initial.constructionDocks);
      }
      state = reducer.reduce(
        state,
        kcsapiEvent(
          '/kcsapi/api_req_kousyou/createship_speedchange',
          const {},
          requestParams: {'api_kdock_id': '3'},
          sequence: sequence,
        ),
      );
      expect(
        state.resource(GameResourceType.instantBuild),
        initial.resource(GameResourceType.instantBuild)! -
            (sequence == 4 ? 20 : 10),
      );
    }
  });
}

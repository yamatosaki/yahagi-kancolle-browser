import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/formation_memory.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';

import 'capture_state_integrity_test.dart' as fixture;

class _Store implements FormationMemoryStore, AccountFormationMemoryStore {
  _Store({this.fail = const {}, this.hold});

  final Set<int> fail;
  final int? hold;
  final started = Completer<void>();
  final release = Completer<void>();
  final attempts = <Map<String, int>>[];
  final accounts = <int, _Store>{};
  Map<String, int> saved = {};

  @override
  FormationMemoryStore forAccount(int memberId) => accounts[memberId]!;

  @override
  Future<Map<String, int>> load() async => Map.of(saved);

  @override
  Future<void> save(Map<String, int> formations) async {
    attempts.add(Map.of(formations));
    final n = attempts.length;
    if (n == hold) {
      started.complete();
      await release.future;
    }
    if (fail.contains(n)) throw StateError('save $n failed');
    saved = Map.of(formations);
  }
}

Future<void> _save(
  FormationMemoryController memory,
  int value, {
  int node = 3,
}) => memory.remember(mapAreaId: 1, mapInfoNo: 1, node: node, formation: value);

int? _read(FormationMemoryController memory) =>
    memory.formationFor(mapAreaId: 1, mapInfoNo: 1, node: 3);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'same formation retries a failed save and survives a fresh load',
    () async {
      final store = _Store(fail: {1});
      final memory = await FormationMemoryController.load(store);
      addTearDown(memory.dispose);
      await expectLater(_save(memory, 5), throwsStateError);
      await memory.idle;
      expect(_read(memory), 5);
      expect(store.saved, isEmpty);
      await _save(memory, 5);
      await _save(memory, 5);
      final reloaded = await FormationMemoryController.load(store);
      addTearDown(reloaded.dispose);
      expect(_read(reloaded), 5);
      expect(store.attempts, hasLength(2));
    },
  );

  test('failed older save cannot duplicate a newer pending snapshot', () async {
    final store = _Store(fail: {1}, hold: 2);
    final memory = await FormationMemoryController.load(store);
    addTearDown(memory.dispose);
    final first = expectLater(_save(memory, 1), throwsStateError);
    final newer = _save(memory, 5);
    await store.started.future;
    final duplicate = _save(memory, 5);
    store.release.complete();
    await Future.wait([first, newer, duplicate]);
    await _save(memory, 5);
    await memory.idle;
    expect(store.attempts, [
      {'1-1-3': 1},
      {'1-1-3': 5},
    ]);
    expect(store.saved, {'1-1-3': 5});
  });

  test('failed queued snapshot retries without losing other nodes', () async {
    final store = _Store(fail: {2}, hold: 1);
    final memory = await FormationMemoryController.load(store);
    addTearDown(memory.dispose);
    final first = _save(memory, 1, node: 4);
    await store.started.future;
    final failed = expectLater(_save(memory, 5), throwsStateError);
    expect(store.attempts, hasLength(1));
    store.release.complete();
    await first;
    await failed;
    expect(store.saved, {'1-1-4': 1});
    await _save(memory, 5);
    await memory.idle;
    expect(store.saved, {'1-1-4': 1, '1-1-3': 5});
    expect(store.attempts, hasLength(3));
  });

  test(
    'failed in-flight save does not mark another account for retry',
    () async {
      final old = _Store(fail: {1}, hold: 1);
      final next = _Store()..saved = {'1-1-3': 5};
      final root = _Store()..accounts.addAll({1001: old, 2002: next});
      final session = AccountSession(initialMemberId: 1001);
      addTearDown(session.dispose);
      final memory = await FormationMemoryController.load(
        root,
        accountSession: session,
      );
      addTearDown(memory.dispose);
      final failed = expectLater(_save(memory, 1), throwsStateError);
      await old.started.future;
      session.selectMember(2002);
      old.release.complete();
      await failed;
      await memory.idle;
      expect(_read(memory), 5);
      await _save(memory, 5);
      expect(next.attempts, isEmpty);
      expect(old.saved, isEmpty);
    },
  );

  for (final bad in <Object>[false, 17]) {
    test('malformed formation preference does not block battle after login '
        '(${bad.runtimeType})', () async {
      const key = 'account.1001.battle.formationMemory';
      SharedPreferences.setMockInitialValues({
        key: bad,
        'account.2002.battle.formationMemory': '{"1-1-3":5}',
      });
      final session = AccountSession();
      addTearDown(session.dispose);
      final memory = await FormationMemoryController.load(
        SharedPreferencesFormationMemoryStore(),
        accountSession: session,
      );
      addTearDown(memory.dispose);
      final battle = BattleController(
        gameState: () => fixture.initial.copyWith(memberId: 0),
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
        formationMemory: memory,
      );
      addTearDown(battle.dispose);
      session.selectMember(1001);
      final ready = memory.idle.then<Object?>(
        (_) => null,
        onError: (Object e) => e,
      );
      battle.accept(fixture.evt(1, fixture.start, fixture.navigation));
      battle.accept(fixture.evt(2, fixture.day, fixture.battleData));
      await battle.idle;
      expect(battle.lastError, isNull);
      expect(battle.current?.enemyMain.single.masterId, 501);
      expect(await ready, isNull);
      expect(_read(memory), isNull);
      expect((await SharedPreferences.getInstance()).get(key), bad);
      session.selectMember(2002);
      await memory.idle;
      expect(_read(memory), 5);
    });
  }
}

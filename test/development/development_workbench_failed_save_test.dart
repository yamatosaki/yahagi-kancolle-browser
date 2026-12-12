import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Exercise the same platform seam as the existing preferences failure tests.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/development/development_resources.dart';
import 'package:yahagi_kancolle_browser/src/development/development_workbench_state_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final outcome in _Outcome.values) {
    test(
      'uncached member B loads its stored workbench after A saves: ${outcome.name}',
      () async {
        await SharedPreferencesDevelopmentWorkbenchStateStore.resetForTesting();
        SharedPreferences.resetStatic();
        final previous = SharedPreferencesStorePlatform.instance;
        final platform = _Platform(outcome);
        SharedPreferencesStorePlatform.instance = platform;
        final account = AccountSession(initialMemberId: 101);
        addTearDown(() async {
          await SharedPreferencesDevelopmentWorkbenchStateStore.resetForTesting();
          SharedPreferencesStorePlatform.instance = previous;
          SharedPreferences.resetStatic();
          account.dispose();
        });

        const b = DevelopmentWorkbenchState(
          resources: DevelopmentResources(20, 30, 40, 50),
          targetIds: [7, 8],
          sortAscending: true,
        );
        const key = SharedPreferencesDevelopmentWorkbenchStateStore.key;
        const bKey = 'account.202.$key';
        final prefs = await SharedPreferences.getInstance();
        // Seed B directly, without touching the workbench's latest-state cache.
        expect(await prefs.setString(bKey, jsonEncode(b.toJson())), isTrue);
        final aStore = SharedPreferencesDevelopmentWorkbenchStateStore(
          accountSession: account,
        );
        final saving = aStore.save(
          const DevelopmentWorkbenchState(targetIds: [3]),
        );
        switch (outcome) {
          case _Outcome.success:
            await saving;
          case _Outcome.rejected:
            await expectLater(saving, throwsStateError);
          case _Outcome.exception:
            await expectLater(saving, throwsA(same(platform.failure)));
        }
        expect(platform.attempts, 1);
        account.selectMember(202);
        final bStore = SharedPreferencesDevelopmentWorkbenchStateStore(
          accountSession: account,
        );
        await prefs.reload();
        expect(prefs.getString(bKey), jsonEncode(b.toJson()));
        // No intervening save or queue reset may be needed to read B's state.
        expect(await bStore.load(), b);
        expect(platform.attempts, 1);
      },
    );
  }
}

enum _Outcome { success, rejected, exception }

class _Platform extends InMemorySharedPreferencesStore {
  _Platform(this.outcome) : super.empty();

  final _Outcome outcome;
  final failure = StateError('synthetic failure saving member A');
  int attempts = 0;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key.endsWith(
      'account.101.${SharedPreferencesDevelopmentWorkbenchStateStore.key}',
    )) {
      attempts++;
      if (outcome == _Outcome.rejected) return false;
      if (outcome == _Outcome.exception) throw failure;
    }
    return super.setValue(valueType, key, value);
  }
}

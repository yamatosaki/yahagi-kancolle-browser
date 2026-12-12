import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';

const _named = 'yahagi_account_0123456789abcdef0123456789abcdef';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('adopts the existing default login after verified port', () async {
    final store = MemoryAccountProfilesStore();
    final runtime = _Runtime();
    final profiles = await _load(store, runtime);
    expect(profiles.accounts, isEmpty);
    expect(profiles.profileName, isNull);
    expect(profiles.allowsIdentity(27), isTrue);

    await _port(profiles, 27, name: '原提督');
    expect(profiles.current?.admiralName, '原提督');
    expect(profiles.current?.profileName, isNull);
    expect(profiles.current?.usesNewAccountAlias, isFalse);
    expect(profiles.currentVerified, isTrue);
    expect(store.snapshot.activeMemberId, 27);
    expect(runtime.calls, isEmpty);

    await profiles.rename(27, '  主号  ');
    await _port(profiles, 27, name: '更新后的提督名');
    expect(profiles.current?.alias, '主号');
    expect(profiles.current?.admiralName, '更新后的提督名');
    profiles.dispose();
  });

  test(
    'new profile appears only after the intended game data is received',
    () async {
      final store = MemoryAccountProfilesStore();
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await _port(profiles, 1);
      await profiles.add();
      final temporary = profiles.profileName;
      expect(temporary, matches(r'^yahagi_account_[a-f0-9]{32}$'));
      expect(profiles.adding, isTrue);
      expect(profiles.current?.memberId, 1);
      expect(profiles.accounts.map((account) => account.memberId), [1]);
      expect(store.snapshot.accounts.map((account) => account.memberId), [1]);
      expect(store.snapshot.stagedProfileName, temporary);
      expect(profiles.allowsIdentity(1), isFalse);
      expect(profiles.allowsIdentity(2), isTrue);

      final generation = profiles.selectionGeneration;
      await _port(profiles, 2, name: '第二提督');
      expect(profiles.profileName, temporary);
      expect(profiles.selectionGeneration, generation);
      expect(profiles.current?.alias, isNull);
      expect(profiles.current?.usesNewAccountAlias, isTrue);
      expect(profiles.current?.admiralName, '第二提督');
      expect(profiles.current?.serverName, 'example.test');
      expect(profiles.adding, isFalse);
      expect(store.snapshot.activeMemberId, 2);
      expect(store.snapshot.stagedProfileName, isNull);
      expect(runtime.calls, [(_Operation.open, temporary)]);

      final reopened = await AccountProfilesController.load(
        store: store,
        runtime: runtime.port,
        available: false,
      );
      expect(reopened.profileName, temporary);
      expect(reopened.allowsIdentity(1), isFalse);
      final unsupported = await AccountProfilesController.load(
        store: store,
        runtime: runtime.port,
        available: false,
        useSavedProfile: false,
      );
      expect(unsupported.profileName, isNull);
      expect(unsupported.allowsIdentity(1), isTrue);
      expect(store.snapshot.activeMemberId, 2);
      profiles.dispose();
      reopened.dispose();
      unsupported.dispose();
    },
  );

  test(
    'duplicate confirmation retains existing accounts and clears only on cancel',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await profiles.add();
      final temp = profiles.profileName;
      final original = profiles.accounts;
      await _port(profiles, 1);
      await _port(profiles, 1);
      expect(profiles.issue, AccountProfileIssue.duplicateAccount);
      expect(profiles.issueAccount?.memberId, 1);
      expect(profiles.accounts, original);
      expect(runtime.calls, [(_Operation.open, temp)]);

      await profiles.cancelAdd();
      expect(profiles.adding, isFalse);
      expect(profiles.profileName, _named);
      expect(profiles.current?.memberId, 2);
      expect(runtime.calls, [
        (_Operation.open, temp),
        (_Operation.open, _named),
        (_Operation.clear, temp),
      ]);
      expect(store.snapshot.stagedProfileName, isNull);
      profiles.dispose();
    },
  );

  test(
    'wrong identity never replaces or automatically clears a saved slot',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      expect(profiles.allowsIdentity(1), isFalse);
      expect(profiles.allowsIdentity(3), isFalse);
      await _port(profiles, 1);
      await _port(profiles, 3);
      expect(profiles.current?.memberId, 2);
      expect(profiles.current?.needsLogin, isTrue);
      expect(profiles.issue, AccountProfileIssue.identityMismatch);
      expect(profiles.issueAccount?.memberId, 2);
      expect(runtime.calls, isEmpty);
      expect(store.snapshot.accounts.map((account) => account.memberId), [
        1,
        2,
      ]);

      await profiles.retryCurrent();
      expect(runtime.calls, [
        (_Operation.clear, _named),
        (_Operation.open, _named),
      ]);
      expect(profiles.current?.needsLogin, isTrue);
      await _port(profiles, 2);
      expect(profiles.current?.needsLogin, isFalse);
      expect(profiles.issue, isNull);
      profiles.dispose();
    },
  );

  test(
    'cancel fences a queued late response and serializes competing actions',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await profiles.add();
      runtime.waitForNextOpen = Completer<void>();
      final gate = runtime.waitForNextOpen!;
      final cancelling = profiles.cancelAdd();
      await runtime.openStarted.future;
      final latePort = _port(profiles, 18);
      await expectLater(profiles.remove(2), throwsStateError);
      gate.complete();
      await cancelling;
      await latePort;
      expect(profiles.accounts.map((account) => account.memberId), [1, 2]);
      expect(profiles.current?.memberId, 2);
      expect(store.snapshot.stagedProfileName, isNull);
      profiles.dispose();
    },
  );

  test('cleans an interrupted add without touching the chosen login', () async {
    final store = MemoryAccountProfilesStore(_saved);
    final runtime = _Runtime();
    final original = await _load(store, runtime);
    await original.add();
    final staging = original.profileName;
    original.dispose();

    final reopened = await _load(store, runtime);
    expect(reopened.profileName, _named);
    expect(reopened.adding, isFalse);
    expect(store.snapshot.stagedProfileName, staging);
    await reopened.cleanupAbandonedProfile();
    expect(store.snapshot.stagedProfileName, isNull);
    expect(runtime.calls, [
      (_Operation.open, staging),
      (_Operation.clear, staging),
    ]);
    reopened.dispose();
  });

  test('rechecks a captured source after a queued profile operation', () async {
    final store = MemoryAccountProfilesStore(_saved);
    final runtime = _Runtime();
    final profiles = await _load(store, runtime);
    final gate = Completer<void>();
    runtime.waitForNextOpen = gate;
    final adding = profiles.add();
    await runtime.openStarted.future;

    var isCurrent = true;
    final accepted = profiles.confirmPort(
      memberId: 3,
      admiralName: '过期页面',
      serverName: 'example.test',
      isCurrentSource: () => isCurrent,
    );
    final rejected = profiles.confirmPort(
      memberId: 1,
      admiralName: '过期页面',
      serverName: 'example.test',
      isCurrentSource: () => isCurrent,
    );
    isCurrent = false;
    gate.complete();

    await adding;
    await accepted;
    await rejected;
    expect(profiles.accounts.map((account) => account.memberId), [1, 2]);
    expect(profiles.current?.memberId, 2);
    expect(profiles.adding, isTrue);
    expect(profiles.issue, isNull);
    expect(store.snapshot.stagedProfileName, profiles.profileName);
    profiles.dispose();
  });

  test(
    'cancel still restores the login if capture availability changes',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await _port(profiles, 2);
      expect(profiles.currentVerified, isTrue);
      await profiles.add();
      expect(profiles.currentVerified, isFalse);
      final staging = profiles.profileName;
      profiles.setAvailable(false);
      await profiles.cancelAdd();
      expect(profiles.adding, isFalse);
      expect(profiles.profileName, _named);
      expect(runtime.calls, [
        (_Operation.open, staging),
        (_Operation.open, _named),
        (_Operation.clear, staging),
      ]);
      profiles.setAvailable(true);
      await _port(profiles, 2);
      expect(profiles.currentVerified, isTrue);
      profiles.markLoginRequired();
      await profiles.idle;
      expect(profiles.currentVerified, isFalse);
      expect(profiles.current?.needsLogin, isTrue);
      profiles.dispose();
    },
  );

  test(
    'removal clears only the chosen login and opens the chosen fallback',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await profiles.remove(2);
      expect(profiles.current?.memberId, 1);
      expect(store.snapshot.accounts.map((account) => account.memberId), [1]);
      expect(runtime.calls, [
        (_Operation.clear, _named),
        (_Operation.open, null),
      ]);
      await profiles.remove(1);
      expect(profiles.current, isNull);
      expect(store.snapshot.accounts, isEmpty);
      expect(runtime.calls.sublist(2), [
        (_Operation.clear, null),
        (_Operation.open, null),
      ]);
      profiles.dispose();
    },
  );

  test(
    'removing the last named profile opens default without clearing it',
    () async {
      final snapshot = AccountProfilesSnapshot(
        accounts: [_saved.accounts.last],
        activeMemberId: 2,
      );
      final store = MemoryAccountProfilesStore(snapshot);
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await profiles.remove(2);
      expect(profiles.current, isNull);
      expect(store.snapshot.accounts, isEmpty);
      expect(runtime.calls, [
        (_Operation.clear, _named),
        (_Operation.open, null),
      ]);
      profiles.dispose();
    },
  );

  test(
    'failed local removal recovers the current view and retains the entry',
    () async {
      final store = MemoryAccountProfilesStore(_saved);
      final runtime = _Runtime()..failNextClear = true;
      final profiles = await _load(store, runtime);
      await expectLater(profiles.remove(2), throwsStateError);
      expect(profiles.current?.memberId, 2);
      expect(profiles.accounts.map((account) => account.memberId), [1, 2]);
      expect(profiles.issue, AccountProfileIssue.failed);
      expect(runtime.calls, [
        (_Operation.clear, _named),
        (_Operation.open, _named),
      ]);
      profiles.dispose();
    },
  );

  test('failed switch persistence reopens the previous profile', () async {
    final store = _FailingStore(_saved)..failNextSave = true;
    final runtime = _Runtime();
    final profiles = await _load(store, runtime);
    await expectLater(profiles.switchTo(1), throwsStateError);
    expect(profiles.current?.memberId, 2);
    expect(store.store.snapshot.activeMemberId, 2);
    expect(runtime.calls, [(_Operation.open, null), (_Operation.open, _named)]);
    expect(profiles.allowsIdentity(1), isFalse);
    profiles.dispose();
  });

  test(
    'failed removal persistence retains the account for a safe retry',
    () async {
      final store = _FailingStore(_saved)..failNextSave = true;
      final runtime = _Runtime();
      final profiles = await _load(store, runtime);
      await expectLater(profiles.remove(2), throwsStateError);
      expect(profiles.current?.memberId, 1);
      expect(
        profiles.accounts
            .singleWhere((account) => account.memberId == 2)
            .needsLogin,
        isTrue,
      );
      expect(store.store.snapshot.activeMemberId, 2);
      expect(runtime.calls, [
        (_Operation.clear, _named),
        (_Operation.open, null),
      ]);

      await profiles.remove(2);
      expect(profiles.current?.memberId, 1);
      expect(store.store.snapshot.activeMemberId, 1);
      expect(store.store.snapshot.accounts.map((account) => account.memberId), [
        1,
      ]);
      expect(runtime.calls.last, (_Operation.clear, _named));
      profiles.dispose();
    },
  );

  test(
    'on-disk registry keeps only managed profile names and metadata',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'account_profiles_v1': jsonEncode(<String, Object?>{
          'activeMemberId': 2.0,
          'stagedProfileName': _named,
          'accounts': <Map<String, Object?>>[
            {'memberId': 1, 'profileName': null, 'admiralName': '主提督'},
            {'memberId': 2, 'profileName': _named, 'alias': '备用'},
            {'memberId': 3, 'profileName': 'Default'},
            {'memberId': 4, 'profileName': _named},
            {'memberId': 5, 'profileName': null},
          ],
        }),
      });
      const store = SharedPreferencesAccountProfilesStore();
      final snapshot = await store.load();
      expect(snapshot.accounts.map((account) => account.memberId), [1, 2]);
      expect(snapshot.activeMemberId, isNull);
      expect(snapshot.stagedProfileName, isNull);
      await store.save(
        AccountProfilesSnapshot(accounts: snapshot.accounts, activeMemberId: 2),
      );
      expect((await store.load()).activeMemberId, 2);
    },
  );
}

const _saved = AccountProfilesSnapshot(
  activeMemberId: 2,
  accounts: [
    SavedAccountProfile(
      memberId: 1,
      profileName: null,
      admiralName: '主提督',
      serverName: 'example.test',
    ),
    SavedAccountProfile(
      memberId: 2,
      profileName: _named,
      admiralName: '另一位提督',
      serverName: 'example.test',
    ),
  ],
);

Future<AccountProfilesController> _load(
  AccountProfilesStore store,
  _Runtime runtime,
) => AccountProfilesController.load(
  store: store,
  runtime: runtime.port,
  available: true,
);

Future<void> _port(
  AccountProfilesController profiles,
  int memberId, {
  String name = '提督',
}) => profiles.confirmPort(
  memberId: memberId,
  admiralName: name,
  serverName: 'example.test',
);

enum _Operation { open, clear }

final class _Runtime {
  final calls = <(_Operation, String?)>[];
  final openStarted = Completer<void>();
  Completer<void>? waitForNextOpen;
  bool failNextClear = false;

  AccountProfileRuntime get port => AccountProfileRuntime(
    switchTo: (profile) async {
      calls.add((_Operation.open, profile));
      final gate = waitForNextOpen;
      if (gate == null) return;
      waitForNextOpen = null;
      openStarted.complete();
      await gate.future;
    },
    clear: (profile) async {
      calls.add((_Operation.clear, profile));
      if (!failNextClear) return;
      failNextClear = false;
      throw StateError('test scoped clear failure');
    },
  );
}

final class _FailingStore implements AccountProfilesStore {
  _FailingStore(AccountProfilesSnapshot snapshot)
    : store = MemoryAccountProfilesStore(snapshot);

  final MemoryAccountProfilesStore store;
  bool failNextSave = false;

  @override
  Future<AccountProfilesSnapshot> load() => store.load();

  @override
  Future<void> save(AccountProfilesSnapshot snapshot) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('test store failure');
    }
    await store.save(snapshot);
  }
}

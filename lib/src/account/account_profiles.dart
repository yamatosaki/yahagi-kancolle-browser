import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
final class SavedAccountProfile {
  const SavedAccountProfile({
    required this.memberId,
    required this.profileName,
    required this.admiralName,
    required this.serverName,
    this.alias,
    this.usesNewAccountAlias = false,
    this.needsLogin = false,
  });

  final int memberId;
  final String? profileName;
  final String admiralName;
  final String serverName;
  final String? alias;
  final bool usesNewAccountAlias;
  final bool needsLogin;

  SavedAccountProfile _updated({
    String? alias,
    String? admiralName,
    String? serverName,
    bool? needsLogin,
  }) => SavedAccountProfile(
    memberId: memberId,
    profileName: profileName,
    alias: alias ?? this.alias,
    usesNewAccountAlias: usesNewAccountAlias,
    admiralName: admiralName ?? this.admiralName,
    serverName: serverName ?? this.serverName,
    needsLogin: needsLogin ?? this.needsLogin,
  );

  Map<String, Object?> _toJson() => <String, Object?>{
    'memberId': memberId,
    'profileName': profileName,
    'alias': alias,
    'admiralName': admiralName,
    'serverName': serverName,
    'usesNewAccountAlias': usesNewAccountAlias,
    'needsLogin': needsLogin,
  };

  static SavedAccountProfile? _fromJson(Object? raw) {
    if (raw is! Map) return null;
    final memberId = raw['memberId'];
    final profileName = raw['profileName'];
    if (memberId is! int || memberId <= 0) return null;
    if (profileName != null && !_isManagedProfileName(profileName)) return null;
    final alias = _nonEmptyString(raw['alias']);
    return SavedAccountProfile(
      memberId: memberId,
      profileName: profileName as String?,
      admiralName: _nonEmptyString(raw['admiralName']) ?? '',
      serverName: _nonEmptyString(raw['serverName']) ?? '',
      alias: alias,
      usesNewAccountAlias: raw['usesNewAccountAlias'] == true,
      needsLogin: raw['needsLogin'] == true,
    );
  }
}

@immutable
final class AccountProfilesSnapshot {
  const AccountProfilesSnapshot({
    this.accounts = const <SavedAccountProfile>[],
    this.activeMemberId,
    this.stagedProfileName,
  });

  final List<SavedAccountProfile> accounts;
  final int? activeMemberId;

  // A temporary profile is recorded for cleanup if the app closes mid-login.
  // It appears in the account list only after verified game data is received.
  final String? stagedProfileName;
}

abstract interface class AccountProfilesStore {
  Future<AccountProfilesSnapshot> load();
  Future<void> save(AccountProfilesSnapshot snapshot);
}

final class MemoryAccountProfilesStore implements AccountProfilesStore {
  MemoryAccountProfilesStore([this.snapshot = const AccountProfilesSnapshot()]);

  AccountProfilesSnapshot snapshot;

  @override
  Future<AccountProfilesSnapshot> load() async => snapshot;

  @override
  Future<void> save(AccountProfilesSnapshot snapshot) async {
    this.snapshot = snapshot;
  }
}

final class SharedPreferencesAccountProfilesStore
    implements AccountProfilesStore {
  const SharedPreferencesAccountProfilesStore();

  static const _key = 'account_profiles_v1';

  @override
  Future<AccountProfilesSnapshot> load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.get(_key);
    if (stored is! String) return const AccountProfilesSnapshot();
    try {
      final raw = jsonDecode(stored);
      if (raw is! Map) return const AccountProfilesSnapshot();
      final entries = raw['accounts'];
      final accounts = <int, SavedAccountProfile>{};
      final names = <String?>{};
      if (entries is List) {
        for (final value in entries) {
          final account = SavedAccountProfile._fromJson(value);
          if (account == null || accounts.containsKey(account.memberId)) {
            continue;
          }
          if (names.add(account.profileName)) {
            accounts[account.memberId] = account;
          }
        }
      }
      final selected = raw['activeMemberId'];
      final staged = raw['stagedProfileName'];
      return AccountProfilesSnapshot(
        accounts: List.unmodifiable(accounts.values),
        activeMemberId: selected is int && accounts.containsKey(selected)
            ? selected
            : null,
        stagedProfileName:
            _isManagedProfileName(staged) && !names.contains(staged)
            ? staged as String
            : null,
      );
    } on FormatException {
      return const AccountProfilesSnapshot();
    }
  }

  @override
  Future<void> save(AccountProfilesSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode(<String, Object?>{
        'accounts': snapshot.accounts
            .map((account) => account._toJson())
            .toList(),
        'activeMemberId': snapshot.activeMemberId,
        'stagedProfileName': snapshot.stagedProfileName,
      }),
    );
    if (!saved) throw StateError('Account profile settings could not be saved');
  }
}

final class AccountProfileRuntime {
  const AccountProfileRuntime({required this.switchTo, required this.clear});

  /// Retires the old capture context and loads the game using a new view. A
  /// null name selects the existing default WebView profile.
  final Future<void> Function(String? profileName) switchTo;

  /// Clears only this profile. If it is currently in use, retire the view
  /// before erasing its data and keep it retired until the next switch.
  final Future<void> Function(String? profileName) clear;
}

enum AccountProfileIssue { duplicateAccount, identityMismatch, failed }

final class AccountProfilesController extends ChangeNotifier {
  AccountProfilesController._(
    this._store,
    this._runtime,
    AccountProfilesSnapshot snapshot,
    this._available,
    bool useSavedProfile,
  ) : _accounts = <int, SavedAccountProfile>{
        for (final account in snapshot.accounts) account.memberId: account,
      },
      _stagedProfileName = snapshot.stagedProfileName,
      _selected = useSavedProfile ? snapshot.activeMemberId : null;

  static Future<AccountProfilesController> load({
    required AccountProfilesStore store,
    required AccountProfileRuntime runtime,
    bool available = false,
    bool useSavedProfile = true,
  }) async => AccountProfilesController._(
    store,
    runtime,
    await store.load(),
    available,
    useSavedProfile,
  );

  final AccountProfilesStore _store;
  final AccountProfileRuntime _runtime;
  Map<int, SavedAccountProfile> _accounts;
  Future<void> _tail = Future<void>.value();
  int? _selected;
  int? _verifiedMemberId;
  String? _stagedProfileName;
  String? _pendingAdd;
  int _generation = 0;
  bool _available;
  bool _busy = false;
  bool _blocked = false;
  // A display error may be dismissed or replaced by an unrelated action.
  // A failed switch can restore the old WebView. Keep its rejection until
  // a verified port arrives or the corresponding profile is cleared.
  final _rejectedProfiles = <String?, AccountProfileIssue>{};
  AccountProfileIssue? get _identityRejection => _rejectedProfiles[profileName];
  set _identityRejection(AccountProfileIssue? value) {
    if (value == null) {
      _rejectedProfiles.remove(profileName);
    } else {
      _rejectedProfiles[profileName] = value;
    }
  }

  bool get identityRejected => _blocked || _identityRejection != null;
  bool _disposed = false;
  AccountProfileIssue? _issue;
  int? _issueMemberId;

  bool get available => _available;
  bool get busy => _busy;
  bool get adding => _pendingAdd != null;
  int get selectionGeneration => _generation;
  List<SavedAccountProfile> get accounts => List.unmodifiable(_accounts.values);
  SavedAccountProfile? get current => _accounts[_selected];
  bool get currentVerified =>
      _verifiedMemberId != null && _verifiedMemberId == _selected;
  String? get profileName => _pendingAdd ?? current?.profileName;
  AccountProfileIssue? get issue => _issue;
  SavedAccountProfile? get issueAccount => _accounts[_issueMemberId];
  Future<void> get idle => _tail;

  void setAvailable(bool value) {
    if (_available == value) return;
    _available = value;
    if (!value) _verifiedMemberId = null;
    _notify();
  }

  /// Called before an identity from the capture pipeline can be published to
  /// account-specific consumers. The old view must also be fenced on rebind.
  bool allowsIdentity(int memberId) {
    if (_blocked || memberId <= 0) return false;
    if (!_available && profileName == null) return true;
    if (_pendingAdd != null) return !_accounts.containsKey(memberId);
    final expected = _selected ?? _defaultAccount?.memberId;
    return expected == null
        ? !_accounts.containsKey(memberId)
        : memberId == expected;
  }

  SavedAccountProfile? get _defaultAccount {
    for (final account in _accounts.values) {
      if (account.profileName == null) return account;
    }
    return null;
  }

  /// Feed this only from a successful port response, including responses whose
  /// identity was rejected by [allowsIdentity]. The saved nickname is never an
  /// authority for the account ID.
  Future<void> confirmPort({
    required int memberId,
    required String admiralName,
    required String serverName,
    bool Function()? isCurrentSource,
  }) {
    final generation = _generation;
    bool current() =>
        _available &&
        !_blocked &&
        !_disposed &&
        _generation == generation &&
        (isCurrentSource?.call() ?? true);
    return _enqueue(() async {
      if (memberId <= 0 || !current()) return;
      if (!allowsIdentity(memberId)) {
        final incumbent = _accounts[memberId];
        if (adding && incumbent != null) {
          _identityRejection = AccountProfileIssue.duplicateAccount;
          _setIssue(_identityRejection, memberId);
        } else {
          final expected = _selected ?? _defaultAccount?.memberId;
          if (expected != null) _markNeeded(expected);
          _verifiedMemberId = null;
          _identityRejection = AccountProfileIssue.identityMismatch;
          _setIssue(_identityRejection, expected);
        }
        return;
      }

      final wasAdding = adding;
      final existing = _accounts[memberId];
      final admiral = _nonEmptyString(admiralName);
      final server = _nonEmptyString(serverName);
      if (existing != null &&
          _selected == memberId &&
          !existing.needsLogin &&
          (admiral == null || admiral == existing.admiralName) &&
          (server == null || server == existing.serverName)) {
        if (!currentVerified || _issue != null) {
          _identityRejection = null;
          _verifiedMemberId = memberId;
          _setIssue(null);
        }
        return;
      }
      final next = <int, SavedAccountProfile>{
        ..._accounts,
        memberId:
            existing?._updated(
              admiralName: admiral,
              serverName: server,
              needsLogin: false,
            ) ??
            SavedAccountProfile(
              memberId: memberId,
              profileName: _pendingAdd,
              usesNewAccountAlias: wasAdding,
              admiralName: admiral ?? '',
              serverName: server ?? '',
            ),
      };
      final staged = wasAdding ? null : _stagedProfileName;
      if (!current()) return;
      try {
        await _save(next, memberId, staged);
      } catch (_) {
        _setIssue(AccountProfileIssue.failed);
        rethrow;
      }
      _accounts = next;
      _selected = memberId;
      _identityRejection = null;
      _verifiedMemberId = memberId;
      _pendingAdd = null;
      _stagedProfileName = staged;
      _setIssue(null);
    });
  }

  void markLoginRequired() {
    if (!_available || _pendingAdd != null) return;
    final memberId = _selected;
    if (memberId == null) return;
    final generation = _generation;
    unawaited(
      _enqueue(() async {
        if (_generation != generation) return;
        final wasVerified = currentVerified;
        _verifiedMemberId = null;
        if (_markNeeded(memberId) || wasVerified) _notify();
      }),
    );
  }

  Future<void> add() => _action(() async {
    if (adding) throw StateError('An account is already being added');
    await _clearStaged();
    final profile = _createProfileName();
    await _save(_accounts, _selected, profile);
    _stagedProfileName = profile;
    await _move(_selected, pending: profile);
  });

  Future<void> cancelAdd() => _action(() async {
    if (adding) await _move(_selected);
    await _clearStaged();
  }, requireAvailable: false);

  /// Cleans the temporary named profile from an interrupted add on startup.
  /// The host can run this even while game capture is disabled.
  Future<void> cleanupAbandonedProfile() => _enqueue(() async {
    if (!adding && !_disposed) await _clearStaged();
  });

  Future<void> switchTo(int memberId) => _action(() async {
    final account = _requireAccount(memberId);
    final needsRebind =
        _selected != memberId || adding || _blocked || account.needsLogin;
    if (!needsRebind) return;
    final previous = _selected;
    final pending = _pendingAdd;
    await _move(memberId);
    try {
      await _save(_accounts, memberId, _stagedProfileName);
    } catch (_) {
      await _restore(previous, pending);
      rethrow;
    }
    if (pending != null) await _clearStaged();
  });

  Future<void> retryCurrent() => _action(() async {
    if (adding) throw StateError('An account is already being added');
    final memberId = _selected;
    if (_identityRejection == AccountProfileIssue.identityMismatch) {
      await _clearCurrentAndLeave(memberId);
    } else {
      await _move(memberId);
    }
    _setIssue(null);
  }, resetIssue: false);

  Future<void> rename(int memberId, String label) => _action(() async {
    final alias = _nonEmptyString(label);
    if (alias == null) throw ArgumentError.value(label, 'label');
    final account = _requireAccount(memberId);
    if (account.alias == alias) return;
    final next = <int, SavedAccountProfile>{
      ..._accounts,
      memberId: account._updated(alias: alias),
    };
    await _save(next, _selected, _stagedProfileName);
    _accounts = next;
    _notify();
  }, resetIssue: false);

  Future<void> remove(int memberId) => _action(() async {
    final account = _requireAccount(memberId);
    if (adding) throw StateError('An account is already being added');
    if (memberId == _selected) {
      final others = _accounts.keys.where((candidate) => candidate != memberId);
      await _clearCurrentAndLeave(others.firstOrNull);
    } else {
      await _runtime.clear(account.profileName);
      _rejectedProfiles.remove(account.profileName);
    }
    // If the registry save fails after deletion, the retained entry must not
    // claim an authenticated session. The player can retry removal safely.
    _markNeeded(memberId);
    final next = <int, SavedAccountProfile>{..._accounts}..remove(memberId);
    await _save(next, _selected, _stagedProfileName);
    _accounts = next;
    _notify();
  });

  Future<void> _clearCurrentAndLeave(int? replacement) async {
    final selected = _selected;
    _generation++;
    _blocked = true;
    try {
      await _runtime.clear(profileName);
      _identityRejection = null;
    } catch (_) {
      await _restore(selected, _pendingAdd);
      rethrow;
    }
    if (selected != null) _markNeeded(selected);
    await _move(replacement);
  }

  Future<void> _clearStaged() async {
    final staged = _stagedProfileName;
    if (staged == null || staged == profileName) return;
    await _runtime.clear(staged);
    _rejectedProfiles.remove(staged);
    await _save(_accounts, _selected, null);
    _stagedProfileName = null;
  }

  Future<void> _move(int? memberId, {String? pending}) async {
    final previous = _selected;
    final previousPending = _pendingAdd;
    _select(memberId, pending);
    try {
      await _runtime.switchTo(profileName);
    } catch (_) {
      await _restore(previous, previousPending);
      rethrow;
    }
  }

  Future<void> _restore(int? memberId, String? pending) async {
    _select(memberId, pending);
    try {
      await _runtime.switchTo(profileName);
    } catch (_) {
      _blocked = true;
    }
  }

  void _select(int? memberId, String? pending) {
    _generation++;
    _selected = memberId;
    _verifiedMemberId = null;
    _pendingAdd = pending;
    _blocked = false;
    _notify();
  }

  SavedAccountProfile _requireAccount(int memberId) {
    final account = _accounts[memberId];
    if (account == null) throw StateError('Saved account does not exist');
    return account;
  }

  bool _markNeeded(int memberId) {
    final account = _accounts[memberId];
    if (account == null || account.needsLogin) return false;
    _accounts[memberId] = account._updated(needsLogin: true);
    return true;
  }

  Future<void> _save(
    Map<int, SavedAccountProfile> accounts,
    int? selected,
    String? staged,
  ) => _store.save(
    AccountProfilesSnapshot(
      accounts: List.unmodifiable(accounts.values),
      activeMemberId: selected,
      stagedProfileName: staged,
    ),
  );

  Future<void> _action(
    Future<void> Function() operation, {
    bool resetIssue = true,
    bool requireAvailable = true,
  }) async {
    if (_disposed || (requireAvailable && !_available)) {
      throw StateError('Account profiles are unavailable');
    }
    if (_busy) throw StateError('An account operation is already in progress');
    _busy = true;
    if (resetIssue) {
      _issue = null;
      _issueMemberId = null;
    }
    _notify();
    try {
      await _enqueue(operation);
    } catch (_) {
      _setIssue(AccountProfileIssue.failed);
      rethrow;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  void _setIssue(AccountProfileIssue? issue, [int? memberId]) {
    _issue = issue;
    _issueMemberId = memberId;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final _managedProfileName = RegExp(r'^yahagi_account_[a-f0-9]{32}$');

bool _isManagedProfileName(Object? value) =>
    value is String && _managedProfileName.hasMatch(value);

String _createProfileName() {
  final random = Random.secure();
  final name = StringBuffer('yahagi_account_');
  for (var index = 0; index < 16; index++) {
    name.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return name.toString();
}

String? _nonEmptyString(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

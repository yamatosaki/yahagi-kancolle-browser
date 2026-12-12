import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../account/account_session.dart';
import '../bridge/captured_api_event.dart';
import '../game_state/game_api_decoder.dart';
import '../game_state/game_api_event_pipeline.dart';
import '../game_state/game_state.dart';
import 'morale_lookup_page.dart';

final class MoraleLookupNotice {
  const MoraleLookupNotice({
    required this.teamId,
    required this.name,
    required this.minimumCondition,
    required this.estimated,
  });

  final String teamId;
  final String name;
  final int minimumCondition;
  final bool estimated;
}

/// Observes accepted game responses. Only explicit api_cond readings create a
/// forecast, so default values from legacy inventory records never imply ready.
final class MoraleLookupController extends ChangeNotifier
    implements GameApiEventConsumer, GameApiContinuityGuard {
  MoraleLookupController({
    required this.accountSession,
    required this._stateProvider,
    required this._waitForGameState,
    required this.onRecovery,
    required this.onClearTeam,
    this.onClearAll,
    this.preferences,
    DateTime Function()? clock,
    this._appliedPath,
    this._waitForQueuedCapture,
    this._hasLaterCapture,
  }) : _clock = clock ?? DateTime.now,
       _scope = accountSession.current {
    _loadRules();
    accountSession.addListener(_onAccountChanged);
  }

  static const _storageKey = 'moraleLookup.rules.v1';
  static const _port = '/kcsapi/api_port/port';
  static const _presetDeck = '/kcsapi/api_get_member/preset_deck';
  static const _inventory = '/kcsapi/api_get_member/require_info';
  static const _fleetDeck = '/kcsapi/api_get_member/deck';
  static const _sortieStart = '/kcsapi/api_req_map/start';
  static const _missionPaths = {
    '/kcsapi/api_req_mission/start',
    '/kcsapi/api_req_mission/result',
    '/kcsapi/api_req_mission/return_instruction',
  };
  static const _shipLists = {
    '/kcsapi/api_get_member/ship2',
    '/kcsapi/api_get_member/ship3',
    '/kcsapi/api_get_member/ship_deck',
    '/kcsapi/api_req_hokyu/charge',
  };
  static const _statePaths = {
    _fleetDeck,
    _sortieStart,
    '/kcsapi/api_req_sortie/goback_port',
    '/kcsapi/api_req_combined_battle/goback_port',
    ..._missionPaths,
    '/kcsapi/api_req_kousyou/destroyship',
    '/kcsapi/api_req_kaisou/remodeling',
    '/kcsapi/api_req_kaisou/powerup',
    '/kcsapi/api_req_kaisou/marriage',
  };

  final AccountSession accountSession;
  final SharedPreferences? preferences;
  final ValueChanged<MoraleLookupNotice> onRecovery;
  final ValueChanged<String> onClearTeam;
  final VoidCallback? onClearAll;
  final GameState Function() _stateProvider;
  final Future<void> Function() _waitForGameState;
  final String? Function()? _appliedPath;
  final Future<void> Function()? _waitForQueuedCapture;
  final bool Function()? _hasLaterCapture;
  final DateTime Function() _clock;
  AccountScope _scope;
  GameState _state = GameState.empty;
  final _observations = <int, _MoraleObservation>{};
  final _rules = <String, _WatchRule>{};
  final _readiness = <String, _Readiness>{};
  Set<int> _involvedShips = {};
  // After a gap, a fleet can only regain its own activity from a fresh sample.
  Set<int>? _freshMissionFleets;
  late bool _sortieActivityFresh = true;
  bool _presetsConfirmed = false;
  bool _disposed = false;
  int _pending = 0;
  int _continuity = 0;
  bool _waitingForCapture = false;
  Future<void> _queue = Future<void>.value();
  Future<void> _writes = Future<void>.value();
  Timer? _alarm;

  bool get presetsLoaded => _presetsConfirmed;
  List<MoraleLookupTeamView> get teams {
    final now = _clock();
    final activityByShip = _busyShipActivities();
    return [
      for (final team in _teams) _project(team, now, activityByShip).view,
    ];
  }

  /// Time until every currently visible ship can finish passive recovery.
  Duration displayRefreshRemaining(MoraleLookupTeamView team) {
    final now = _clock();
    var remaining = Duration.zero;
    for (final ship in team.ships) {
      if (ship.morale == null || ship.activity != MoraleLookupActivity.idle) {
        continue;
      }
      final time = _observations[ship.id]?.remaining(49, now);
      if (time != null && time > remaining) remaining = time;
    }
    return remaining;
  }

  @override
  Future<void> get idle => _queue;

  @override
  bool supportsPath(String path) =>
      path == _port ||
      path == _inventory ||
      _shipLists.contains(path) ||
      _statePaths.contains(path) ||
      path.startsWith('/kcsapi/api_req_hensei/') ||
      path == _presetDeck;

  @override
  bool allowsCaptureEvent(CapturedApiEvent event) => true;

  @override
  void interruptCaptureContinuity() {
    _continuity++;
    _presetsConfirmed = false;
    _sortieActivityFresh = false;
    _freshMissionFleets = <int>{};
    _observations.clear();
    _readiness.clear();
    onClearAll?.call();
    refresh();
  }

  /// Clears estimates when the capture gate rejects a port response before
  /// the current account's event consumers can read it.
  void discardInvalidPort(DateTime capturedAt) {
    if (_disposed || !_scope.isKnown || !accountSession.isCurrent(_scope)) {
      return;
    }
    _discardObservationsThrough(_observationTime(capturedAt));
    refresh();
  }

  @override
  void accept(CapturedApiEvent event) {
    if (_disposed || !_scope.isKnown || !supportsPath(event.path)) return;
    final result = event.apiResult;
    if (result != 1 && (event.path != _port || result != null)) {
      return;
    }
    final scope = _scope;
    final continuity = _continuity;
    _pending++;
    _alarm?.cancel();
    _queue = _queue.then((_) async {
      try {
        await _waitForGameState();
        if (_disposed ||
            !_scope.isKnown ||
            !accountSession.isCurrent(scope) ||
            continuity != _continuity) {
          return;
        }
        final state = _stateProvider();
        if (state.memberId != scope.memberId) return;
        final previous = _state;
        _state = state;
        final reducedPath =
            _appliedPath == null || _appliedPath() == event.path;
        final applied =
            result == 1 &&
            reducedPath &&
            (_appliedPath == null || state.updatedAt == event.capturedAt);
        if (!state.hasLiveFleetPresets) {
          _presetsConfirmed = false;
        } else if (applied && event.path == _presetDeck) {
          _presetsConfirmed = true;
        }
        _recordActivityEvidence(
          event.path,
          previous,
          applied: applied,
          reduced: result == 1 && reducedPath,
        );
        _refreshActivity();
        if (applied) {
          _readConditions(event);
        } else if (event.path == _port) {
          _discardObservationsThrough(_observationTime(event.capturedAt));
        }
        _pruneDeletedPresets();
      } on GameApiParseException {
        if (event.path == _port &&
            !_disposed &&
            accountSession.isCurrent(scope) &&
            continuity == _continuity) {
          _discardObservationsThrough(_observationTime(event.capturedAt));
        }
      } finally {
        _pending--;
        refresh();
      }
    });
  }

  void _recordActivityEvidence(
    String path,
    GameState previous, {
    required bool applied,
    required bool reduced,
  }) {
    if (applied && path == _port) _sortieActivityFresh = true;
    // map/start updates combat without changing the state timestamp.
    if (reduced &&
        path == _sortieStart &&
        !identical(previous.combatState, _state.combatState) &&
        _state.combatState.sortieFleetId > 0) {
      _sortieActivityFresh = true;
    }
    final fresh = _freshMissionFleets;
    if (fresh == null ||
        !applied ||
        identical(previous.fleets, _state.fleets) ||
        !(path == _port ||
            path == _inventory ||
            path == _fleetDeck ||
            _shipLists.contains(path) ||
            _missionPaths.contains(path))) {
      return;
    }
    final missionsBefore = {
      for (final fleet in previous.fleets) fleet.id: fleet.mission,
    };
    for (final fleet in _state.fleets) {
      if (!identical(missionsBefore[fleet.id], fleet.mission)) {
        fresh.add(fleet.id);
      }
    }
  }

  void _refreshActivity() {
    // A last-known busy ship remains unavailable while its status is unknown.
    // Only a fresh activity sample can make the busy badge visible again.
    _involvedShips = _busyShipActivities(requireFresh: false).keys.toSet();
    _observations.removeWhere(
      (id, _) => _involvedShips.contains(id) || !_state.ships.containsKey(id),
    );
  }

  void _readConditions(CapturedApiEvent event) {
    final path = event.path;
    if (path != _port && path != _inventory && !_shipLists.contains(path)) {
      return;
    }
    final data = GameApiDecoder.decodeEventData(event, allowMissingData: true);
    final rows = data is Map
        ? (data['api_ship_data'] ??
              data['api_ship'] ??
              data['api_ship_data_list'])
        : data;
    final at = _observationTime(event.capturedAt);
    if (rows is! List) {
      if (path == _port) _discardObservationsThrough(at);
      return;
    }
    final received = <int>{};
    for (final row in rows.whereType<Map>()) {
      final id = _integer(row['api_id']);
      if (id == null ||
          id <= 0 ||
          _involvedShips.contains(id) ||
          !_state.ships.containsKey(id)) {
        continue;
      }
      final value = _integer(row['api_cond']);
      final previous = _observations[id];
      if (previous != null && at.isBefore(previous.observedAt)) {
        received.add(id);
        continue;
      }
      if (value == null || value < 0 || value > 100) {
        if (path == _port) _observations.remove(id);
        continue;
      }
      received.add(id);
      // If the game confirms a forecast, preserve the tick phase. An actual
      // correction starts a new forecast from the server's latest reading.
      final same = previous != null && previous.conditionAt(at) == value;
      final phase = same
          ? at.difference(previous.anchor).inMicroseconds %
                const Duration(minutes: 3).inMicroseconds
          : 0;
      _observations[id] = _MoraleObservation(
        value,
        at,
        at.subtract(Duration(microseconds: phase)),
      );
    }
    if (path == _port) {
      _observations.removeWhere(
        (id, observation) =>
            !received.contains(id) && !at.isBefore(observation.observedAt),
      );
    }
  }

  DateTime _observationTime(DateTime capturedAt) {
    final now = _clock();
    return capturedAt.isAfter(now) ? now : capturedAt;
  }

  void _discardObservationsThrough(DateTime at) => _observations.removeWhere(
    (_, observation) => !at.isBefore(observation.observedAt),
  );

  static int? _integer(Object? value) => switch (value) {
    int number => number,
    String text => int.tryParse(text),
    _ => null,
  };

  MoraleLookupActivity _fleetActivity(Fleet fleet, {bool requireFresh = true}) {
    final combat = _state.combatState;
    if ((!requireFresh || _sortieActivityFresh) &&
        combat.isActive &&
        (combat.sortieFleetId == fleet.id ||
            (combat.sortieFleetId == 1 &&
                fleet.id == 2 &&
                _state.combinedFleetType != CombinedFleetType.none))) {
      return MoraleLookupActivity.sortie;
    }
    return fleet.mission.state > 0 &&
            (!requireFresh || (_freshMissionFleets?.contains(fleet.id) ?? true))
        ? MoraleLookupActivity.expedition
        : MoraleLookupActivity.idle;
  }

  Map<int, MoraleLookupActivity> _busyShipActivities({
    bool requireFresh = true,
  }) {
    final result = <int, MoraleLookupActivity>{};
    for (final fleet in _state.fleets) {
      final activity = _fleetActivity(fleet, requireFresh: requireFresh);
      if (activity == MoraleLookupActivity.idle) continue;
      for (final shipId in fleet.shipIds) {
        if (activity == MoraleLookupActivity.sortie ||
            !result.containsKey(shipId)) {
          result[shipId] = activity;
        }
      }
    }
    return result;
  }

  Iterable<_Team> get _teams sync* {
    for (final preset in _state.fleetPresets ?? const <FleetPreset>[]) {
      yield _Team(
        'preset:${preset.trackingId}',
        preset.name,
        preset.shipIds,
        true,
        MoraleLookupActivity.idle,
      );
    }
    for (final fleet in _state.fleets.where(
      (fleet) => fleet.id >= 1 && fleet.id <= 4,
    )) {
      yield _Team(
        'fleet:${fleet.id}',
        fleet.name,
        fleet.shipIds,
        false,
        _fleetActivity(fleet),
      );
    }
  }

  ({MoraleLookupTeamView view, bool estimated, String crew}) _project(
    _Team team,
    DateTime now,
    Map<int, MoraleLookupActivity> activityByShip,
  ) {
    final rule = _rules[team.id] ?? const _WatchRule();
    final ids = team.shipIds.where((id) => id > 0).toSet().toList();
    final crew = (ids.toList()..sort()).join(',');
    final ships = <MoraleLookupShipView>[];
    // Cached presets can display fresh readings before the list is confirmed.
    // refresh() still requires confirmation before scheduling reminders.
    final blocked =
        !team.isPreset && team.activity != MoraleLookupActivity.idle;
    var activity = team.activity;
    var maxRemaining = Duration.zero;
    var minimum = 100;
    var complete = ids.isNotEmpty;
    var estimated = false;
    for (final id in ids) {
      final ship = _state.ships[id];
      final shipActivity = activityByShip[id] ?? MoraleLookupActivity.idle;
      if (team.isPreset &&
          activity != MoraleLookupActivity.sortie &&
          shipActivity != MoraleLookupActivity.idle) {
        activity = shipActivity;
      }
      final observation =
          blocked || ship == null || shipActivity != MoraleLookupActivity.idle
          ? null
          : _observations[id];
      final morale = observation?.conditionAt(now);
      final remaining = observation?.remaining(rule.threshold, now);
      ships.add(
        MoraleLookupShipView(
          id: id,
          master: ship == null ? null : _state.masterForShip(ship),
          level: ship?.level,
          morale: morale,
          remaining: remaining,
          activity: shipActivity,
        ),
      );
      if (morale == null || remaining == null) {
        complete = false;
      } else {
        if (morale < minimum) minimum = morale;
        if (remaining > maxRemaining) maxRemaining = remaining;
        if (observation!.value < rule.threshold) estimated = true;
      }
    }
    return (
      view: MoraleLookupTeamView(
        id: team.id,
        name: team.name,
        isPreset: team.isPreset,
        tracked: rule.tracked,
        threshold: rule.threshold,
        minimumMorale: complete ? minimum : null,
        remaining: complete ? maxRemaining : null,
        activity: activity,
        ships: ships,
      ),
      estimated: estimated,
      crew: crew,
    );
  }

  /// On resume, evaluate the clock even if Flutter deferred a background timer.
  void refresh() {
    if (_disposed || _pending > 0) return;
    _alarm?.cancel();
    _alarm = null;
    final now = _clock();
    final activityByShip = _busyShipActivities();
    final freshMissions = _freshMissionFleets;
    final unconfirmedFleets = <String>{
      if (freshMissions != null)
        for (final fleet in _state.fleets)
          if (!freshMissions.contains(fleet.id)) 'fleet:${fleet.id}',
    };
    Duration? next;
    final activeKeys = <String>{};
    for (final team in _teams) {
      final rule = _rules[team.id] ?? const _WatchRule();
      if (!rule.tracked ||
          !_sortieActivityFresh ||
          (team.isPreset
              ? !_presetsConfirmed || unconfirmedFleets.isNotEmpty
              : unconfirmedFleets.contains(team.id))) {
        continue;
      }
      activeKeys.add(team.id);
      final projected = _project(team, now, activityByShip);
      final before = _readiness[team.id];
      final sameCrew = before?.crew == projected.crew;
      if (before != null && !sameCrew) onClearTeam(team.id);
      final remaining = projected.view.remaining;
      if (remaining == null) {
        if (!sameCrew) {
          _readiness.remove(team.id);
        } else if (before!.available) {
          if (before.ready) onClearTeam(team.id);
          _readiness[team.id] = _Readiness(
            before.crew,
            before.ready,
            available: false,
          );
        }
        continue;
      }
      final ready = remaining == Duration.zero;
      if (sameCrew && ready && before?.ready == false) {
        if (projected.estimated &&
            _waitForQueuedCapture != null &&
            _hasLaterCapture?.call() == true) {
          refreshAfterQueuedCapture();
          continue;
        }
        onRecovery(
          MoraleLookupNotice(
            teamId: team.id,
            name: team.name,
            minimumCondition: projected.view.minimumMorale!,
            estimated: projected.estimated,
          ),
        );
      } else if (sameCrew && !ready && before?.ready == true) {
        onClearTeam(team.id);
      }
      _readiness[team.id] = _Readiness(projected.crew, ready);
      if (!ready && (next == null || remaining < next)) next = remaining;
    }
    for (final key
        in _readiness.keys.where((key) => !activeKeys.contains(key)).toList()) {
      _readiness.remove(key);
      onClearTeam(key);
    }
    if (next != null) _alarm = Timer(next, refreshAfterQueuedCapture);
    notifyListeners();
  }

  /// Resolve any response the capture pipeline is already decoding before an
  /// estimated deadline can emit. This wait is outside the consumer queue.
  void refreshAfterQueuedCapture() {
    final wait = _waitForQueuedCapture;
    if (wait == null) {
      refresh();
      return;
    }
    if (_disposed || _waitingForCapture) return;
    _waitingForCapture = true;
    unawaited(_refreshWhenCaptureSettles(wait));
  }

  Future<void> _refreshWhenCaptureSettles(Future<void> Function() wait) async {
    try {
      await wait();
    } catch (_) {
      if (!_disposed) interruptCaptureContinuity();
    } finally {
      _waitingForCapture = false;
      refresh();
    }
  }

  void setTracked(String id, bool tracked) {
    final rule = _rules[id] ?? const _WatchRule();
    if (rule.tracked != tracked) {
      _setRule(id, _WatchRule(tracked: tracked, threshold: rule.threshold));
    }
  }

  void setThreshold(String id, int threshold) {
    final rule = _rules[id] ?? const _WatchRule();
    if (rule.threshold != threshold && threshold >= 0 && threshold <= 49) {
      _setRule(id, _WatchRule(tracked: rule.tracked, threshold: threshold));
    }
  }

  void _setRule(String id, _WatchRule rule) {
    if (!_scope.isKnown || !_teams.any((team) => team.id == id)) return;
    _rules[id] = rule;
    _readiness.remove(id);
    onClearTeam(id);
    _saveRules();
    refresh();
  }

  void _pruneDeletedPresets() {
    if (!_presetsConfirmed) return;
    final ids = _teams.map((team) => team.id).toSet();
    final oldLength = _rules.length;
    _rules.removeWhere(
      (id, _) => id.startsWith('preset:') && !ids.contains(id),
    );
    if (_rules.length != oldLength) _saveRules();
  }

  void _onAccountChanged() {
    final current = accountSession.current;
    if (identical(_scope, current)) return;
    _scope = current;
    _state = GameState.empty;
    _involvedShips = {};
    _loadRules();
    interruptCaptureContinuity();
  }

  void _loadRules() {
    _rules.clear();
    final store = preferences;
    if (!_scope.isKnown || store == null) return;
    try {
      final raw = jsonDecode(store.getString(_scope.key(_storageKey)) ?? '{}');
      if (raw is! Map) return;
      for (final entry in raw.entries) {
        final id = entry.key;
        final rule = entry.value;
        if (id is! String || rule is! Map) continue;
        final threshold = rule.containsKey('threshold')
            ? rule['threshold']
            : _WatchRule.defaultThreshold;
        if (threshold is int && threshold >= 0 && threshold <= 49) {
          _rules[id] = _WatchRule(
            tracked: rule['tracked'] == true,
            threshold: threshold,
          );
        }
      }
    } on FormatException {
      // Invalid local preferences must not block starting the tool.
    }
  }

  void _saveRules() {
    final store = preferences;
    if (!_scope.isKnown || store == null) return;
    final key = _scope.key(_storageKey);
    final encoded = jsonEncode({
      for (final entry in _rules.entries)
        entry.key: {
          'tracked': entry.value.tracked,
          'threshold': entry.value.threshold,
        },
    });
    _writes = _writes.then((_) async {
      try {
        await store.setString(key, encoded);
      } catch (_) {
        debugPrint('Could not save morale alert settings.');
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _alarm?.cancel();
    accountSession.removeListener(_onAccountChanged);
    super.dispose();
  }
}

final class _Team {
  const _Team(this.id, this.name, this.shipIds, this.isPreset, this.activity);
  final String id;
  final String name;
  final List<int> shipIds;
  final bool isPreset;
  final MoraleLookupActivity activity;
}

final class _MoraleObservation {
  const _MoraleObservation(this.value, this.observedAt, this.anchor);
  final int value;
  final DateTime observedAt;
  final DateTime anchor;

  int conditionAt(DateTime now) {
    if (value >= 49) return value;
    final ticks = now.difference(anchor).inSeconds.clamp(0, 10000000) ~/ 180;
    return (value + ticks * 3).clamp(value, 49);
  }

  Duration remaining(int threshold, DateTime now) {
    if (conditionAt(now) >= threshold) return Duration.zero;
    final ticks = (threshold - value + 2) ~/ 3;
    return anchor.add(Duration(minutes: ticks * 3)).difference(now);
  }
}

final class _WatchRule {
  const _WatchRule({this.tracked = false, this.threshold = defaultThreshold});

  static const defaultThreshold = 49;

  final bool tracked;
  final int threshold;
}

final class _Readiness {
  const _Readiness(this.crew, this.ready, {this.available = true});
  final String crew;
  final bool ready;
  final bool available;
}

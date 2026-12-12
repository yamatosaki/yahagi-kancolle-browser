import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../battle/battle_models.dart';
import '../bridge/captured_api_event.dart';
import '../game_state/game_state.dart';
import 'quest_progress_policy.dart';
import 'quest_progress_rules.dart';

abstract interface class QuestProgressStorage {
  Future<String?> read(int account);
  Future<void> write(int account, String value);
}

class PreferencesQuestProgressStorage implements QuestProgressStorage {
  @override
  Future<String?> read(int account) async =>
      (await SharedPreferences.getInstance()).getString(
        'quest_progress_v1_$account',
      );
  @override
  Future<void> write(int account, String value) async {
    final written = await (await SharedPreferences.getInstance()).setString(
      'quest_progress_v1_$account',
      value,
    );
    if (!written) throw StateError('Quest progress counter cache write failed');
  }
}

class QuestStepProgress {
  const QuestStepProgress(this.description, this.count, this.required);
  final String description;
  final int count;
  final int required;
}

typedef QuestFleetStepMatch = ({String description, List<int> fleetIds});

/// Pure matching plus an ordered, account-scoped event ledger. No game requests.
class QuestProgressEngine {
  QuestProgressEngine({
    required Map<int, QuestProgressGoal> goals,
    required this.storage,
  }) : _goals = _freezeGoals(goals);
  Map<int, QuestProgressGoal> _goals;
  Map<int, QuestProgressGoal> get goals => _goals;
  final QuestProgressStorage storage;
  int _account = 0;
  int _generation = 0;
  int _captureGeneration = 0;
  int? _restoringGeneration;
  final Map<int, _Record> _records = {};
  final Map<int, int> _ruleTypes = {};
  Map<int, GameQuest> _active = {};
  final Set<String> _seen = {};
  String _nodeToken = '';
  String _countedBattle = '';
  int _fleetId = 0, _map = 0, _cell = 0, _bossCell = 0;
  bool _boss = false;
  bool? _practice;
  String? _lastSaved;
  String? persistenceError;

  static Future<QuestProgressEngine> load() async {
    final raw =
        jsonDecode(
              await rootBundle.loadString(
                'assets/data/quest-progress-goals.json',
              ),
            )
            as Map;
    return QuestProgressEngine(
      goals: {
        for (final e in raw.entries)
          int.parse(e.key.toString()): QuestProgressGoal(
            int.parse(e.key.toString()),
            Map<String, dynamic>.from(e.value as Map),
          ),
      },
      storage: PreferencesQuestProgressStorage(),
    );
  }

  /// Adopt an overlay after earlier API events have finished. All migration and
  /// projection work is staged before publishing either rules or counters.
  Future<GameState> replaceGoals(
    GameState state,
    Map<int, QuestProgressGoal> nextGoals,
    DateTime now,
  ) async {
    final candidate = _freezeGoals({...goals, ...nextGoals}, validate: true);
    if (state.memberId > 0 && _account != state.memberId) {
      final restoring = restore(state, now);
      final generation = _generation;
      state = await restoring;
      if (generation != _generation) {
        if (_restoringGeneration == _generation) {
          // The replacement belongs to the application, even when the caller's
          // account read was invalidated. The current read will see these rules
          // after it resumes; do not overwrite its unread ledger with emptiness.
          _goals = candidate;
          return state.copyWith(quests: {}, availableQuests: {});
        }
        state = state.copyWith(
          memberId: _account,
          quests: Map.of(_active),
          availableQuests: {},
          hasCompleteQuestData: false,
        );
      }
    }
    final valid = {
      for (final e in state.quests.entries)
        if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
          e.key: e.value,
    };
    final available = {
      for (final e in state.availableQuests.entries)
        if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
          e.key: e.value,
    };
    if (valid.length != state.quests.length ||
        available.length != state.availableQuests.length) {
      state = state.copyWith(
        quests: valid,
        availableQuests: available,
        hasCompleteQuestData: false,
      );
    }
    final staged = QuestProgressEngine(goals: candidate, storage: storage);
    staged._ruleTypes.addAll(_ruleTypes);
    for (final e in _records.entries) {
      final record = _Record.fromJson(e.value.toJson());
      if (_expired(e.key, record, now)) continue;
      final goal = candidate[e.key];
      final quest = state.quests[e.key] ?? _active[e.key];
      if (goal != null) {
        staged._migrateRecord(
          record,
          goal,
          now,
          previousGoal: goals[e.key],
          quest: quest,
        );
      }
      staged._records[e.key] = record;
    }
    for (final quest in state.quests.values) {
      final goal = candidate[quest.id];
      if (goal == null || goals[quest.id] != null) continue;
      final record = staged._record(quest, now);
      if (record.claimed || quest.isServerCompleted) continue;
      // This aggregate predates the definition; it cannot establish any of
      // the newly introduced per-step conditions.
      record.counts
        ..clear()
        ..addAll({
          for (final step in goal.steps.entries)
            step.key: _int(step.value['init']),
        });
      record.blocked |= (quest.progressCurrent ?? 0) > 0;
    }
    final result = staged.expire(state, now);
    _goals = candidate;
    _records
      ..clear()
      ..addAll(staged._records);
    _ruleTypes
      ..clear()
      ..addAll(staged._ruleTypes);
    _active = Map.of(result.quests);
    final generation = _generation;
    try {
      await _save();
      if (generation == _generation) persistenceError = null;
    } catch (error) {
      if (generation == _generation) persistenceError = error.toString();
    }
    return result;
  }

  Set<int> completedIds(DateTime now) => {
    for (final e in _records.entries)
      if (e.value.claimed && !_expired(e.key, e.value, now)) e.key,
  };
  List<QuestStepProgress> stepsFor(int id) {
    final record = _records[id], goal = goals[id];
    if (record == null || goal == null) return const [];
    return [
      for (final e in goal.steps.entries)
        QuestStepProgress(
          e.value['description']?.toString() ?? e.key,
          record.counts[e.key] ?? 0,
          _int(e.value['required']),
        ),
    ];
  }

  List<int>? qualifyingFleetIds(int questId, GameState state) {
    final matches = qualifyingFleetsByStep(questId, state);
    if (matches == null) return null;
    return {for (final step in matches) ...step.fleetIds}.toList()..sort();
  }

  /// Null hides the hint when the rule or current fleet data is unavailable.
  List<QuestFleetStepMatch>? qualifyingFleetsByStep(
    int questId,
    GameState state,
  ) {
    final goal = goals[questId];
    if (goal == null || !_knownGoalShape(goal) || state.memberId <= 0) {
      return null;
    }
    final steps = goal.fleetSteps;
    if (steps == null || steps.isEmpty) return null;

    final fleets = state.fleets.where(
      (fleet) => fleet.id >= 1 && fleet.id <= 4,
    );
    if (fleets.isEmpty) return null;
    final remodelGraph = steps.any(questStepUsesShipIds)
        ? _QuestShipRemodelGraph(state.masterShips)
        : null;
    final qualifying = [for (final _ in steps) <int>[]];
    for (final fleet in fleets) {
      final ships = _fleetShips(state, fleet.shipIds);
      if (ships == null) return null;
      if (ships.isEmpty) continue;
      final shipIds = remodelGraph?.forShips(ships) ?? const <List<int>>[];
      for (var i = 0; i < steps.length; i++) {
        final match = matchesQuestFleet(
          steps[i],
          ships,
          shipIds: shipIds,
          fleetId: fleet.id,
        );
        if (match == null) return null;
        if (match) qualifying[i].add(fleet.id);
      }
    }
    return [
      for (var i = 0; i < steps.length; i++)
        (
          description: steps[i]['description']?.toString() ?? '',
          fleetIds: qualifying[i]..sort(),
        ),
    ];
  }

  String periodFor(GameQuest quest, DateTime now) => questPeriodKey(
    _records[quest.id]?.ruleType ??
        _ruleTypes[quest.id] ??
        goals[quest.id]?.type ??
        0,
    quest.type,
    now,
  );

  bool _expired(int id, _Record r, DateTime now) =>
      r.period !=
      questPeriodKey(
        r.ruleType ?? _ruleTypes[id] ?? goals[id]?.type ?? 0,
        r.apiType,
        now,
      );

  Future<GameState> restore(
    GameState state,
    DateTime now, {
    bool allowLegacy = true,
  }) async {
    if (state.memberId <= 0) return state;
    resetSession();
    _account = state.memberId;
    final account = _account;
    final generation = _generation;
    _restoringGeneration = generation;
    _records.clear();
    _active = {};
    _seen.clear();
    _lastSaved = null;
    var found = false;
    final expiredIds = <int>{};
    try {
      final raw = await storage.read(account);
      if (generation != _generation) {
        return state.copyWith(quests: {}, availableQuests: {});
      }
      if (raw != null) {
        final data = jsonDecode(raw) as Map;
        if (_int(data['account']) == _account) {
          found = true;
          for (final e in (data['ruleTypes'] as Map? ?? {}).entries) {
            final id = int.tryParse(e.key.toString()), type = _int(e.value);
            if (id != null && type >= 101 && type <= 112) {
              _ruleTypes[id] = type;
            }
          }
          for (final e in (data['records'] as Map? ?? {}).entries) {
            final id = int.tryParse(e.key.toString());
            if (id == null || e.value is! Map) continue;
            final r = _Record.fromJson(Map<String, dynamic>.from(e.value));
            // Read older caches whose annual reset month lived only on the
            // expiring counter. Rule metadata must outlive that period.
            final label = r.ruleType;
            if (label != null && label >= 101 && label <= 112) {
              _ruleTypes[id] = label;
            }
            if (_expired(id, r, now)) {
              expiredIds.add(id);
            } else {
              final goal = goals[id];
              if (goal != null) _migrateRecord(r, goal, now);
              _records[id] = r;
            }
          }
          for (final q in data['active'] as List? ?? []) {
            final quest = _questFromJson(Map<String, dynamic>.from(q));
            if (!expiredIds.contains(quest.id) &&
                !quest.isExpired(now) &&
                !_expiredQuest(quest, now) &&
                !(_records[quest.id]?.claimed ?? false)) {
              _active[quest.id] = quest;
            }
          }
          _seen.addAll((data['seen'] as List? ?? []).whereType<String>());
          // A previous session cannot establish which battle a new result
          // belongs to. Only persisted counters and dedup tokens are restored.
        }
      }
    } catch (error) {
      if (generation != _generation) {
        return state.copyWith(quests: {}, availableQuests: {});
      }
      // A broken cache must not prevent game state initialization.
      persistenceError = error.toString();
      found = false;
      _records.clear();
      _ruleTypes.clear();
      _active.clear();
      _seen.clear();
      _resetBattleContext();
    }
    if (!found && allowLegacy) {
      _active = {
        for (final e in state.quests.entries)
          if (!e.value.isExpired(now)) e.key: e.value,
      };
    }
    final restored = state.copyWith(
      quests: Map.of(_active),
      availableQuests: {
        if (allowLegacy)
          for (final e in state.availableQuests.entries)
            if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
              e.key: e.value,
      },
      hasCompleteQuestData: false,
    );
    final result = expire(restored, now);
    if (_restoringGeneration == generation) _restoringGeneration = null;
    return result;
  }

  bool _expiredQuest(GameQuest q, DateTime now) =>
      q.updatedAt != null && periodFor(q, q.updatedAt!) != periodFor(q, now);

  Future<GameState> process(
    GameState previous,
    GameState next,
    CapturedApiEvent event, {
    LiveBattle? battle,
    bool battleTrusted = false,
    bool hasAccountScopedQuests = false,
  }) async {
    if (event.apiResult != 1) return next;
    if (next.memberId <= 0) {
      resetSession();
      return next;
    }
    final captureGeneration = _captureGeneration;
    final now = event.capturedAt.toUtc();
    final expiredPreviousIds = {
      if (previous.memberId == next.memberId)
        for (final q in {
          ...previous.availableQuests,
          ...previous.quests,
        }.values)
          if (q.isExpired(now) || _expiredQuest(q, now)) q.id,
    };
    final authoritativeSnapshot =
        event.path.endsWith('/questlist') ||
        event.path.endsWith('/api_req_quest/start');
    if (!authoritativeSnapshot && expiredPreviousIds.isNotEmpty) {
      // Reducers can update an exact count or its verification timestamp.
      // Retain the original period evidence before importing that new state.
      next = next.copyWith(
        quests: {
          for (final e in next.quests.entries)
            if (!expiredPreviousIds.contains(e.key)) e.key: e.value,
        },
        availableQuests: {
          for (final e in next.availableQuests.entries)
            if (!expiredPreviousIds.contains(e.key)) e.key: e.value,
        },
        hasCompleteQuestData: false,
      );
    } else if (authoritativeSnapshot && expiredPreviousIds.isNotEmpty) {
      final startedId = event.path.endsWith('/api_req_quest/start')
          ? _int(event.requestParams['api_quest_id'])
          : 0;
      GameQuest currentPeriodQuest(GameQuest q) {
        // A successful start or a freshly returned server row establishes a
        // new-period task, but cannot carry an exact count from the old period.
        if (!expiredPreviousIds.contains(q.id) ||
            (q.id != startedId && q.updatedAt?.toUtc() != now)) {
          return q;
        }
        final newlyAccepted = q.id == startedId;
        final serverCompleted = !newlyAccepted && q.isServerCompleted;
        return GameQuest(
          id: q.id,
          title: q.title,
          detail: q.detail,
          category: q.category,
          type: q.type,
          state: newlyAccepted ? 2 : q.state,
          progressFlag: newlyAccepted ? 0 : q.progressFlag,
          materials: q.materials,
          progressCurrent: serverCompleted ? q.progressRequired : null,
          progressRequired: q.progressRequired,
          localCompletionVerified: serverCompleted
              ? q.localCompletionVerified
              : false,
          updatedAt: now,
        );
      }

      final quests = {
        for (final e in next.quests.entries) e.key: currentPeriodQuest(e.value),
      };
      final availableQuests = {
        for (final e in next.availableQuests.entries)
          e.key: currentPeriodQuest(e.value),
      };
      if (expiredPreviousIds.contains(startedId)) {
        // A stale completed row can exist only in the available snapshot. The
        // successful start still establishes an accepted task in this period.
        final accepted = quests[startedId] ?? availableQuests[startedId];
        if (accepted != null) {
          quests[startedId] = accepted;
          availableQuests[startedId] = accepted;
        }
      }
      next = next.copyWith(quests: quests, availableQuests: availableQuests);
    }
    if (_account != next.memberId || previous.memberId <= 0) {
      final restoring = restore(
        next,
        now,
        allowLegacy:
            hasAccountScopedQuests || previous.memberId == next.memberId,
      );
      final generation = _generation;
      next = await restoring;
      if (generation != _generation ||
          captureGeneration != _captureGeneration) {
        return next;
      }
    }
    next = expire(next, now, project: false);
    final valid = {
      for (final e in next.quests.entries)
        if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
          e.key: e.value,
    };
    if (valid.length != next.quests.length) {
      next = next.copyWith(quests: valid, hasCompleteQuestData: false);
    }
    if (event.path == '/kcsapi/api_start2/getData') _resetBattleContext();
    if (!RegExp(
      r'/(questlist|clearitemget|start|stop|next|battle|battleresult|battle_result|result|port|charge|createitem|createship|destroyship|remodel_slot|powerup|destroyitem2)$',
    ).hasMatch(event.path)) {
      return _project(next, now);
    }
    final token = sha256
        .convert(
          utf8.encode(
            '${event.path}|${event.capturedAt.microsecondsSinceEpoch}|${event.sequence}|${event.requestParams}|${event.responseBody}',
          ),
        )
        .toString();
    if (!_seen.add(token)) {
      return _project(next.copyWith(quests: previous.quests), now);
    }
    while (_seen.length > 128) {
      _seen.remove(_seen.first);
    }
    final decoded =
        event.decodedEnvelope ?? jsonDecode(event.responseBody) as Map;
    final data = Map<String, dynamic>.from(
      decoded['api_data'] is Map ? decoded['api_data'] as Map : {},
    );
    final path = event.path;
    if (path.endsWith('/questlist')) {
      for (final raw in data['api_list'] as List? ?? []) {
        if (raw is! Map) continue;
        final id = _int(raw['api_no']);
        final q = next.quests[id] ?? next.availableQuests[id];
        if (q == null) continue;
        final r = _record(q, now);
        r.claimed = false;
        final label = _int(raw['api_label_type']);
        if (label >= 101 && label <= 112 && goals[id] == null) {
          _ruleTypes[id] = label;
          r.ruleType = label;
          r.period = questPeriodKey(label, q.type, now);
        }
        final goal = goals[id];
        if (goal != null && id != 1101) {
          final steps = goal.steps;
          if (q.isServerCompleted) {
            for (final s in steps.entries) {
              r.counts[s.key] = _int(s.value['required']);
            }
            r.blocked = false;
          } else if (steps.length == 1) {
            final s = steps.entries.single,
                required = _int(steps.values.single['required']);
            final interval = _resetInterval(goal);
            if (interval != null) {
              final period = questPeriodKey(interval, r.apiType, now);
              if (r.countPeriod != period) {
                r.counts[s.key] = _int(s.value['init']);
                r.countPeriod = period;
                r.blocked = false;
              }
            }
            final low = q.progressFlag == 2
                ? (required * .8).ceil()
                : q.progressFlag == 1
                ? (required * .5).ceil()
                : 0;
            final high = q.progressFlag == 2
                ? required - 1
                : q.progressFlag == 1
                ? (required * .8).ceil() - 1
                : (required * .5).ceil() - 1;
            r.counts[s.key] = (r.counts[s.key] ?? _int(s.value['init']))
                .clamp(low, high < low ? low : high)
                .clamp(0, required > 0 ? required - 1 : 0);
          } else if (_allDone(goal, r)) {
            // The authoritative task page contradicted a local completion.
            r.blocked = true;
          }
        }
      }
    }
    if (path.endsWith('/clearitemget')) {
      final id = _int(event.requestParams['api_quest_id']);
      final q = previous.quests[id] ?? previous.availableQuests[id];
      final r = q == null
          ? _records.putIfAbsent(
              id,
              () => _Record(questPeriodKey(goals[id]?.type ?? 0, 4, now), 4),
            )
          : _record(q, now);
      r.claimed = true;
      for (final step
          in goals[id]?.steps.entries ??
              const <MapEntry<String, Map<String, dynamic>>>[]) {
        r.counts[step.key] = _int(step.value['required']);
      }
    }
    final progressEvents = _events(
      previous,
      next,
      event,
      data,
      battle,
      battleTrusted,
      token,
    );
    for (final q in next.quests.values) {
      final goal = goals[q.id];
      if (!q.isAccepted ||
          q.isServerCompleted ||
          goal == null ||
          q.id == 1101 ||
          q.isExpired(now)) {
        continue;
      }
      final record = _record(q, now);
      if (record.claimed) continue;
      final steps = goal.steps;
      final prerequisite = _dailyPrerequisite(goal);
      for (final s in steps.entries) {
        if (prerequisite != null &&
            s.key != prerequisite &&
            !_stepDone(record, prerequisite, steps[prerequisite]!)) {
          continue;
        }
        for (final e in progressEvents) {
          if (s.key.split('@').first != e.kind ||
              !matchesQuestStep(s.value, e)) {
            continue;
          }
          final required = _int(s.value['required']);
          record.counts[s.key] =
              ((record.counts[s.key] ?? _int(s.value['init'])) + e.delta).clamp(
                0,
                required,
              );
        }
      }
    }
    final result = _project(next, now);
    _active = Map.of(result.quests);
    final generation = _generation;
    try {
      await _save();
      if (generation == _generation) persistenceError = null;
    } catch (error) {
      if (generation == _generation) persistenceError = error.toString();
    }
    return result;
  }

  _Record _record(GameQuest q, DateTime now) => _records.putIfAbsent(q.id, () {
    final goal = goals[q.id];
    final r = _Record(
      questPeriodKey(goal?.type ?? _ruleTypes[q.id] ?? 0, q.type, now),
      q.type,
    );
    r.ruleType = goal?.type ?? _ruleTypes[q.id];
    if (goal != null) {
      r.ruleRevision = goal.revision;
      r.ruleFingerprint = _goalFingerprint(goal);
      r.stepFingerprints.addAll(_stepFingerprints(goal));
      r.stepRequirements.addAll({
        for (final step in goal.steps.entries)
          step.key: _int(step.value['required']),
      });
      r.resetInterval = _resetInterval(goal);
      // Legacy quest-only caches have no ledger revision to establish which
      // fleet rules produced their exact count.
      r.blocked =
          goal.revision > 0 &&
          !q.isServerCompleted &&
          !_requiresSameDayPractice(goal) &&
          (q.progressCurrent ?? 0) > 0;
      r.countPeriod = questPeriodKey(
        _int(goal.raw['resetInterval']),
        q.type,
        now,
      );
      // Quest-only caches have no separate count-period marker. Do not turn
      // yesterday's partial daily streak into progress for today on restore.
      // As with ledger expiry, keep a fully reached streak for confirmation.
      final expiredCount =
          goal.raw['resetInterval'] != null &&
          q.updatedAt != null &&
          questPeriodKey(
                _int(goal.raw['resetInterval']),
                q.type,
                q.updatedAt!,
              ) !=
              r.countPeriod;
      // Legacy aggregates have no evidence that these wins occurred on the
      // same game day under the current formation rule.
      final allowLegacyCount = !_requiresSameDayPractice(goal);
      for (final e in goal.steps.entries) {
        r.counts[e.key] = q.isServerCompleted
            ? _int(e.value['required'])
            : goal.steps.length == 1 &&
                  allowLegacyCount &&
                  q.progressCurrent != null &&
                  (!expiredCount ||
                      q.progressCurrent! >= _int(e.value['required']))
            ? q.progressCurrent!.clamp(0, _int(e.value['required']))
            : _int(e.value['init']);
      }
    }
    return r;
  });

  void _migrateRecord(
    _Record record,
    QuestProgressGoal goal,
    DateTime now, {
    QuestProgressGoal? previousGoal,
    GameQuest? quest,
  }) {
    final fingerprint = _goalFingerprint(goal);
    final previousFingerprint = previousGoal == null
        ? record.ruleFingerprint
        : _goalFingerprint(previousGoal);
    final changed =
        previousFingerprint != null && previousFingerprint != fingerprint;
    final interval = _resetInterval(goal);
    final scheduleChanged = previousGoal != null
        ? previousGoal.type != goal.type ||
              _resetInterval(previousGoal) != interval
        : (record.ruleFingerprint != null && record.ruleType != goal.type) ||
              record.resetInterval != interval;
    final countPeriod = interval == null
        ? null
        : questPeriodKey(interval, record.apiType, now);
    final prerequisite = _dailyPrerequisite(goal);
    final previouslyComplete = previousGoal != null
        ? _dailyStreakDone(previousGoal, record)
        : record.stepRequirements.isNotEmpty
        ? prerequisite != null
              ? record.stepRequirements.containsKey(prerequisite) &&
                    (record.counts[prerequisite] ?? 0) >=
                        record.stepRequirements[prerequisite]!
              : record.stepRequirements.entries.every(
                  (step) => (record.counts[step.key] ?? 0) >= step.value,
                )
        : !changed && _dailyStreakDone(goal, record);
    final expiredCount =
        interval != null &&
        record.countPeriod != countPeriod &&
        !previouslyComplete;
    final serverCompleted = quest?.isServerCompleted ?? false;
    if (!record.claimed && !serverCompleted) {
      // A semantic change must never turn old observations into new proof.
      // This remains set even when later events reach the replacement total.
      record.blocked |=
          changed ||
          (record.ruleRevision < goal.revision &&
              record.counts.values.any((count) => count > 0));
    }
    if (_requiresSameDayPractice(goal) &&
        scheduleChanged &&
        !record.claimed &&
        !serverCompleted) {
      // Starting a new streak from an empty counter can establish completion
      // under the corrected same-day schedule.
      record.blocked = false;
    }
    final previousSteps = previousGoal == null
        ? record.stepFingerprints
        : _stepFingerprints(previousGoal);
    final nextSteps = _stepFingerprints(goal);
    final counts = <String, int>{};
    for (final step in goal.steps.entries) {
      final required = _int(step.value['required']);
      final unchanged =
          previousSteps[step.key] == nextSteps[step.key] ||
          (previousFingerprint == null &&
              prerequisite == null &&
              record.counts.containsKey(step.key));
      counts[step.key] = record.claimed || serverCompleted
          ? required
          : !scheduleChanged && !expiredCount && unchanged
          ? (record.counts[step.key] ?? _int(step.value['init'])).clamp(
              0,
              required,
            )
          : _int(step.value['init']);
    }
    record.counts
      ..clear()
      ..addAll(counts);
    record.stepFingerprints
      ..clear()
      ..addAll(nextSteps);
    record.stepRequirements
      ..clear()
      ..addAll({
        for (final step in goal.steps.entries)
          step.key: _int(step.value['required']),
      });
    record.ruleFingerprint = fingerprint;
    if (goal.revision > record.ruleRevision) {
      record.ruleRevision = goal.revision;
    }
    record.ruleType = goal.type;
    record.resetInterval = interval;
    record.period = questPeriodKey(goal.type, record.apiType, now);
    if (countPeriod == null || scheduleChanged || expiredCount) {
      record.countPeriod = countPeriod;
    }
    if (serverCompleted) record.blocked = false;
  }

  GameState expire(GameState state, DateTime now, {bool project = true}) {
    final valid = {
      for (final e in state.quests.entries)
        if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
          e.key: e.value,
    };
    final available = {
      for (final e in state.availableQuests.entries)
        if (!e.value.isExpired(now) && !_expiredQuest(e.value, now))
          e.key: e.value,
    };
    final before = _records.length;
    _records.removeWhere((id, r) => _expired(id, r, now));
    var changed = before != _records.length;
    for (final e in _records.entries) {
      final goal = goals[e.key], record = e.value;
      if (goal == null || _resetInterval(goal) == null) continue;
      final period = questPeriodKey(
        _int(goal.raw['resetInterval']),
        record.apiType,
        now,
      );
      if (record.countPeriod != period &&
          !record.claimed &&
          !_dailyStreakDone(goal, record)) {
        record.counts.clear();
        record.blocked = false;
        record.countPeriod = period;
        changed = true;
      }
    }
    changed |= valid.length != state.quests.length;
    changed |= available.length != state.availableQuests.length;
    final expired = changed
        ? state.copyWith(
            quests: valid,
            availableQuests: available,
            hasCompleteQuestData: false,
          )
        : state;
    return project ? _project(expired, now) : expired;
  }

  bool _allDone(QuestProgressGoal goal, _Record r) =>
      goal.steps.isNotEmpty &&
      goal.steps.entries.every((s) => _stepDone(r, s.key, s.value));

  bool _stepDone(_Record record, String key, Map<String, dynamic> step) =>
      (record.counts[key] ?? _int(step['init'])) >= _int(step['required']);

  bool _dailyStreakDone(QuestProgressGoal goal, _Record record) {
    final prerequisite = _dailyPrerequisite(goal);
    return prerequisite == null
        ? _allDone(goal, record)
        : _stepDone(record, prerequisite, goal.steps[prerequisite]!);
  }

  GameState _project(GameState state, DateTime now) {
    final quests = Map<int, GameQuest>.of(state.quests);
    var changed = false;
    for (final q in state.quests.values) {
      final goal = goals[q.id];
      if (goal == null || q.id == 1101) continue;
      final record = _record(q, now);
      if (record.claimed) {
        quests.remove(q.id);
        changed = true;
        continue;
      }
      final steps = goal.steps;
      final prerequisite = _dailyPrerequisite(goal);
      if (goal.id == 317 && q.progressFlag > 0 && prerequisite != null) {
        // C15's game-provided 50%/80% milestone establishes that its practice
        // phase has finished, including when restoring a previously seen row.
        // The milestone does not identify any individual sortie map.
        record.counts[prerequisite] = _int(steps[prerequisite]!['required']);
      }
      var count = 0, total = 0;
      for (final s in steps.entries) {
        final required = _int(s.value['required']);
        total += required;
        count += (record.counts[s.key] ?? _int(s.value['init'])).clamp(
          0,
          required,
        );
      }
      if (q.isServerCompleted) {
        for (final step in steps.entries) {
          record.counts[step.key] = _int(step.value['required']);
        }
        count = total;
        record.blocked = false;
      }
      final verified =
          goal.completeOnCount && _knownGoalShape(goal) && !record.blocked;
      if (q.progressCurrent == count &&
          q.progressRequired == total &&
          q.localCompletionVerified == verified) {
        continue;
      }
      quests[q.id] = GameQuest(
        id: q.id,
        title: q.title,
        detail: q.detail,
        category: q.category,
        type: q.type,
        state: q.state,
        progressFlag: q.progressFlag,
        materials: q.materials,
        progressCurrent: count,
        progressRequired: total,
        localCompletionVerified: verified,
        updatedAt: q.updatedAt ?? now,
      );
      changed = true;
    }
    return changed ? state.copyWith(quests: quests) : state;
  }

  List<MasterShip>? _fleetShips(GameState state, Iterable<int> ownedIds) {
    final result = <MasterShip>[];
    for (final id in ownedIds.where((id) => id > 0)) {
      final master = state.masterShips[state.ships[id]?.masterId];
      // Missing ship data cannot satisfy a fleet size or flagship rule.
      if (master == null) return null;
      result.add(master);
    }
    return result;
  }

  List<int>? _sortieFleetSlots(GameState state, int fleetId) {
    if (fleetId <= 0) return null;
    final fleet = state.fleets.where((f) => f.id == fleetId).firstOrNull;
    return fleet?.shipIds;
  }

  List<MasterShip> _sortieShips(
    GameState state,
    int fleetId, {
    bool includeEscort = false,
  }) {
    final main = _sortieFleetSlots(state, fleetId);
    final escort = includeEscort ? _sortieFleetSlots(state, 2) : null;
    if (main == null || (includeEscort && (escort == null || escort.isEmpty))) {
      return const [];
    }
    final slots = escort == null ? main : [...main, ...escort];
    return _fleetShips(
          state,
          slots.where((id) => !state.combatState.escapedShipIds.contains(id)),
        ) ??
        const [];
  }

  List<MasterShip> _battleShips(GameState state, LiveBattle battle) {
    final hasEscort =
        battle.context.combinedFleetType != CombinedFleetType.none ||
        battle.friendEscort.isNotEmpty;
    if (battle.friendMain.isEmpty && battle.friendEscort.isEmpty) {
      return _sortieShips(
        state,
        battle.context.deckId,
        includeEscort: hasEscort,
      );
    }
    if (battle.friendMain.isEmpty ||
        (hasEscort && battle.friendEscort.isEmpty)) {
      return const [];
    }
    final escapedIds = state.combatState.escapedShipIds;
    final fleets = [battle.context.deckId, if (hasEscort) 2];
    for (final id in fleets) {
      final slots = _sortieFleetSlots(state, id);
      // Battle snapshots can omit occupied slots whose owned data is missing.
      // Do not treat such a snapshot as a shorter fleet for quest matching.
      if (slots != null &&
          slots.any(
            (id) =>
                id > 0 &&
                !escapedIds.contains(id) &&
                !state.ships.containsKey(id),
          )) {
        return const [];
      }
    }
    final result = <MasterShip>[];
    for (final ship in battle.friendShips) {
      if (ship.isEscaped || escapedIds.contains(ship.ownedShipId)) continue;
      final master = state.masterShips[ship.masterId];
      if (master == null) return const [];
      result.add(master);
    }
    return result;
  }

  List<QuestProgressEvent> _events(
    GameState previous,
    GameState next,
    CapturedApiEvent event,
    Map<String, dynamic> data,
    LiveBattle? battle,
    bool trusted,
    String token,
  ) {
    final path = event.path;
    final result = <QuestProgressEvent>[];
    final options = <String, dynamic>{'maparea': _map, 'mapcell': _cell};
    var ships = _sortieShips(previous, _fleetId);
    bool isCombinedSortie() =>
        _fleetId == 1 && previous.combinedFleetType != CombinedFleetType.none;
    final shipIdEvents = <String>{
      for (final quest in next.quests.values)
        if (quest.isAccepted)
          for (final step
              in goals[quest.id]?.steps.entries ??
                  const <MapEntry<String, Map<String, dynamic>>>[])
            if (questStepUsesShipIds(step.value)) step.key.split('@').first,
    };
    _QuestShipRemodelGraph? remodelGraph;
    void add(String kind, {int delta = 1, Map<String, dynamic>? extra}) {
      if (delta > 0) {
        final shipIds = shipIdEvents.contains(kind) && ships.isNotEmpty
            ? (remodelGraph ??= _QuestShipRemodelGraph(
                previous.masterShips,
              )).forShips(ships)
            : null;
        result.add(
          QuestProgressEvent(
            kind,
            delta: delta,
            options: {
              ...options,
              'fleetId': _fleetId,
              ...?extra,
              'shipIds': ?shipIds,
            },
            ships: ships,
          ),
        );
      }
    }

    if (path == '/kcsapi/api_port/port') {
      _resetBattleContext();
    } else if (path.endsWith('/api_req_map/start') ||
        path.endsWith('/api_req_map/next')) {
      final isStart = path.endsWith('/start');
      if (isStart) {
        _fleetId = _int(event.requestParams['api_deck_id']);
      }
      var area = _int(data['api_maparea_id']);
      var map = _int(data['api_mapinfo_no']);
      final previousArea = _map ~/ 10, previousMap = _map % 10;
      if (!isStart &&
          (area <= 0 || area == previousArea) &&
          (map <= 0 || map == previousMap)) {
        if (area <= 0) area = previousArea;
        if (map <= 0) map = previousMap;
      }
      final mapCode = area * 10 + map;
      final bossCell = _int(data['api_bosscell_no']);
      _bossCell = bossCell > 0
          ? bossCell
          : isStart || mapCode != _map
          ? 0
          : _bossCell;
      _map = mapCode;
      _cell = _int(data['api_no']);
      _boss =
          (_bossCell > 0 && _cell == _bossCell) ||
          _int(data['api_color_no']) == 5 ||
          _int(data['api_event_id']) == 5;
      _practice = false;
      _nodeToken = token;
      _countedBattle = '';
      ships = _sortieShips(
        previous,
        _fleetId,
        includeEscort: isCombinedSortie(),
      );
      options.addAll({'maparea': _map, 'mapcell': _cell});
      add(isStart ? 'sally' : 'reach_mapcell');
    } else if (path.endsWith('/api_req_practice/battle')) {
      _resetBattleContext();
      _fleetId = _int(
        data['api_deck_id'],
        _int(event.requestParams['api_deck_id']),
      );
      _nodeToken = token;
      _practice = true;
    } else if (path.endsWith('/battleresult') ||
        path.endsWith('/api_req_practice/battle_result')) {
      final practice = path.contains('practice');
      final rank = BattleRank.parse(data['api_win_rank']);
      if (_nodeToken.isEmpty ||
          _countedBattle == _nodeToken ||
          (_practice != null && practice != _practice) ||
          rank == BattleRank.unknown) {
        return [];
      }
      _countedBattle = _nodeToken;
      options['battleRank'] = rank;
      if (!practice && isCombinedSortie()) {
        ships = _sortieShips(previous, _fleetId, includeEscort: true);
      }
      // Use the actual participating fleet and map snapshot, not a later edited fleet.
      if (battle != null &&
          battle.context.practice == practice &&
          (practice ||
              (battle.context.mapAreaId * 10 + battle.context.mapInfoNo ==
                      _map &&
                  battle.context.node == _cell))) {
        if (battle.displayStage != BattleDisplayStage.navigation) {
          ships = _battleShips(previous, battle);
        }
        if (!practice && trusted) {
          for (final enemy in battle.enemyShips) {
            if (enemy.hpUnknown || !enemy.isSunk) continue;
            final type = previous.masterShips[enemy.masterId]?.shipTypeId;
            if (type != null) add('sinking', extra: {'shipType': type});
          }
        }
      }
      final isS = rank == BattleRank.s;
      final isAOrBetter = isS || rank == BattleRank.a;
      final isWin = isAOrBetter || rank == BattleRank.b;
      if (practice) {
        add('practice');
        if (isWin) add('practice_win');
        if (isAOrBetter) add('practice_win_a');
        if (isS) add('practice_win_s');
      } else {
        add('battle');
        if (isWin) add('battle_win');
        if (isS) add('battle_rank_s');
        if (_boss) {
          add('battle_boss');
          if (isWin) add('battle_boss_win');
          if (isAOrBetter) add('battle_boss_win_rank_a');
          if (isS) add('battle_boss_win_rank_s');
        }
      }
    } else if (path.endsWith('/api_req_mission/result')) {
      if (_int(data['api_clear_result']) > 0) {
        add('mission_success', extra: {'mission': data['api_quest_name']});
      }
    } else if (path.endsWith('/api_req_nyukyo/start')) {
      add('repair');
    } else if (path.endsWith('/api_req_hokyu/charge')) {
      add('supply');
    } else if (path.endsWith('/api_req_kousyou/createitem')) {
      add(
        'create_item',
        delta: data['api_get_items'] is List
            ? (data['api_get_items'] as List).length
            : 1,
      );
    } else if (path.endsWith('/api_req_kousyou/createship')) {
      add('create_ship');
    } else if (path.endsWith('/api_req_kousyou/destroyship')) {
      add(
        'destroy_ship',
        delta: _ids(event.requestParams['api_ship_id']).length,
      );
    } else if (path.endsWith('/api_req_kousyou/remodel_slot')) {
      add('remodel_item');
    } else if (path.endsWith('/api_req_kaisou/powerup')) {
      if (_int(data['api_powerup_flag']) == 1) {
        add(
          'remodel_ship',
          extra: {
            'times': 1,
            'materialShipTypes': [
              for (final id in _ids(event.requestParams['api_id_items']))
                previous.masterShips[previous.ships[id]?.masterId]?.shipTypeId,
            ],
          },
        );
      }
    } else if (path.endsWith('/api_req_kousyou/destroyitem2')) {
      final byType = <int, int>{}, byId = <int, int>{};
      for (final id in _ids(event.requestParams['api_slotitem_ids'])) {
        final item = previous.slotItems[id];
        if (item == null) continue;
        byId.update(item.masterId, (v) => v + 1, ifAbsent: () => 1);
        final types = previous.masterSlotItems[item.masterId]?.type;
        final type = types != null && types.length > 2 ? types[2] : null;
        if (type != null) byType.update(type, (v) => v + 1, ifAbsent: () => 1);
      }
      for (final e in byType.entries) {
        add('destory_item', delta: e.value, extra: {'slotitemType2': e.key});
      }
      for (final e in byId.entries) {
        add('destory_item', delta: e.value, extra: {'slotitemId': e.key});
      }
      add('destory_item', extra: {'times': 1});
    }
    return result;
  }

  void _resetBattleContext() {
    _nodeToken = _countedBattle = '';
    _fleetId = 0;
    _map = _cell = _bossCell = 0;
    _boss = false;
    _practice = null;
  }

  /// Drop the unknown in-flight sortie without changing saved quest progress.
  void interruptCaptureContinuity() {
    _captureGeneration++;
    _resetBattleContext();
  }

  /// Invalidate in-flight restores without deleting this account's ledger.
  void resetSession() {
    _generation++;
    _restoringGeneration = null;
    _account = 0;
    _records.clear();
    _ruleTypes.clear();
    _active.clear();
    _seen.clear();
    _resetBattleContext();
    _lastSaved = null;
    persistenceError = null;
  }

  Future<void> clear() async {
    // Leave the live counters intact on a failed write. A new session may
    // already own the engine by the time the previous account's write returns.
    final generation = _generation;
    await _save(clearing: true);
    if (generation != _generation) return;
    _records.clear();
    _ruleTypes.clear();
    _active.clear();
    _seen.clear();
    _resetBattleContext();
    persistenceError = null;
  }

  Future<void> _save({bool clearing = false}) async {
    if (_account <= 0) return;
    final account = _account;
    final generation = _generation;
    final raw = jsonEncode({
      'account': _account,
      'records': {
        if (!clearing)
          for (final e in _records.entries) e.key.toString(): e.value.toJson(),
      },
      'ruleTypes': {
        if (!clearing)
          for (final e in _ruleTypes.entries) e.key.toString(): e.value,
      },
      'active': clearing ? const [] : _active.values.map(_questToJson).toList(),
      'seen': clearing ? const [] : _seen.toList(),
    });
    if (!clearing && raw == _lastSaved) return;
    await storage.write(account, raw);
    if (generation == _generation) _lastSaved = raw;
  }
}

// A goal names the first remodel that counts. Walk only incoming remodel links:
// later variants count as their ancestors, but never as unvisited descendants.
class _QuestShipRemodelGraph {
  _QuestShipRemodelGraph(Map<int, MasterShip> masters) {
    for (final ship in masters.values) {
      if (ship.id > 0 && ship.afterShipId > 0) {
        _incoming.putIfAbsent(ship.afterShipId, () => []).add(ship.id);
      }
    }
  }

  final _incoming = <int, List<int>>{};
  final _sources = <int, List<int>>{};

  List<List<int>> forShips(List<MasterShip> ships) => [
    for (final ship in ships)
      _sources.putIfAbsent(ship.id, () {
        final seen = <int>{};
        final queue = [ship.id];
        for (var i = 0; i < queue.length; i++) {
          final current = queue[i];
          if (current <= 0 || !seen.add(current)) continue;
          queue.addAll(_incoming[current] ?? const []);
        }
        return seen.toList(growable: false);
      }),
  ];
}

int _int(dynamic value, [int fallback = 0]) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? fallback;
List<int> _ids(dynamic value) => (value?.toString() ?? '')
    .split(',')
    .map((v) => _int(v))
    .where((v) => v > 0)
    .toList();

const _goalMetadata = {
  'type',
  'revision',
  'fuzzy',
  'resetInterval',
  'dailyPrerequisite',
};
const _supportedQuestEvents = {
  'battle',
  'battle_boss',
  'battle_boss_win',
  'battle_boss_win_rank_a',
  'battle_boss_win_rank_s',
  'battle_rank_s',
  'battle_win',
  'create_item',
  'create_ship',
  'destory_item',
  'destroy_ship',
  'mission_success',
  'practice',
  'practice_win',
  'practice_win_a',
  'practice_win_s',
  'reach_mapcell',
  'remodel_item',
  'remodel_ship',
  'repair',
  'sally',
  'sinking',
  'supply',
};

bool _knownGoalShape(QuestProgressGoal goal) =>
    goal.raw.entries.every(
      (e) => _goalMetadata.contains(e.key) || e.value is Map,
    ) &&
    goal.steps.keys.every(
      (key) => _supportedQuestEvents.contains(key.split('@').first),
    );

int? _resetInterval(QuestProgressGoal goal) =>
    goal.raw['resetInterval'] == null ? null : _int(goal.raw['resetInterval']);

String? _dailyPrerequisite(QuestProgressGoal goal) =>
    switch (goal.raw['dailyPrerequisite']) {
      final String key when goal.raw[key] is Map => key,
      _ => null,
    };

bool _requiresSameDayPractice(QuestProgressGoal goal) =>
    _resetInterval(goal) == 1 &&
    goal.steps.keys.any((key) => key.startsWith('practice'));

Map<int, QuestProgressGoal> _freezeGoals(
  Map<int, QuestProgressGoal> goals, {
  bool validate = false,
}) => Map.unmodifiable({
  for (final e in goals.entries)
    e.key: _freezeGoal(e.key, e.value, validate: validate),
});

QuestProgressGoal _freezeGoal(
  int id,
  QuestProgressGoal goal, {
  required bool validate,
}) {
  final raw =
      _freezeJson(applyQuestProgressPolicy(id, goal.raw))
          as Map<String, dynamic>;
  if (validate) {
    if (id <= 0 || goal.id != id) {
      throw FormatException('Invalid quest rule ID: $id');
    }
    for (final key in ['type', 'revision', 'resetInterval']) {
      final value = raw[key];
      if (raw.containsKey(key) && (value is! int || value < 0)) {
        throw FormatException('Invalid quest rule $id.$key');
      }
      if (key != 'revision' &&
          value is int &&
          !{0, 1, 2, 3, 4, 8, 9}.contains(value) &&
          !(value >= 101 && value <= 112)) {
        throw FormatException('Invalid quest period $id.$key');
      }
    }
    if (raw.containsKey('fuzzy') && raw['fuzzy'] is! bool) {
      throw FormatException('Invalid quest rule $id.fuzzy');
    }
    final prerequisite = raw['dailyPrerequisite'];
    if (raw.containsKey('dailyPrerequisite') &&
        (prerequisite is! String ||
            raw[prerequisite] is! Map ||
            !raw.containsKey('resetInterval'))) {
      throw FormatException('Invalid quest rule $id.dailyPrerequisite');
    }
    for (final step in raw.entries.where((e) => e.value is Map)) {
      final value = step.value as Map;
      final required = value['required'], init = value['init'] ?? 0;
      if (required is! int ||
          required <= 0 ||
          init is! int ||
          init < 0 ||
          init > required) {
        throw FormatException('Invalid quest step $id.${step.key}');
      }
      for (final key in [
        'shipType',
        'maparea',
        'mission',
        'times',
        'slotitemType2',
        'slotitemId',
        'mapcell',
        'materialShipType',
        'fleetId',
        'flagshipId',
        'flagshipExactId',
        'secondshipId',
        'escortshipId',
        'escortshipIdAll',
        'distinctShipId',
        'leadingShipIds',
        'flagship',
        'secondship',
        'escortship',
        'shipNamesAll',
        'flagshiptype',
        'escortshiptype',
        'escortshiptypeAny',
        'flagshipclass',
        'secondshipclass',
        'escortshipclass',
        'banshiptype',
      ]) {
        if (value.containsKey(key) && value[key] is! List) {
          throw FormatException(
            'Invalid quest constraint $id.${step.key}.$key',
          );
        }
      }
      if (value.containsKey('minRank') &&
          !{'SS', 'S', 'A', 'B', 'C', 'D', 'E'}.contains(value['minRank'])) {
        throw FormatException(
          'Invalid quest constraint $id.${step.key}.minRank',
        );
      }
      for (final key in ['fleetlimit', 'materialShipMinCount']) {
        if (value.containsKey(key) &&
            (value[key] is! int || (value[key] as int) < 0)) {
          throw FormatException(
            'Invalid quest constraint $id.${step.key}.$key',
          );
        }
      }
      for (final key in [
        'escortshipId',
        'escortshipIdAll',
        'escortship',
        'shipNamesAll',
        'escortshiptype',
        'escortshiptypeAny',
        'escortshipclass',
      ]) {
        if (!value.containsKey(key)) continue;
        for (final group in value[key] as List) {
          if (group is! List ||
              group.length < 2 ||
              group.length > 3 ||
              group[0] is! List ||
              (group[0] as List).isEmpty ||
              group[1] is! int ||
              (group[1] as int) <= 0 ||
              (group.length == 3 && group[2] is! bool)) {
            throw FormatException(
              'Invalid quest fleet group $id.${step.key}.$key',
            );
          }
        }
      }
    }
  }
  return QuestProgressGoal(id, raw);
}

dynamic _freezeJson(dynamic value) {
  if (value is Map) {
    final result = <String, dynamic>{};
    for (final e in value.entries) {
      if (e.key is! String) throw const FormatException('Non-string rule key');
      result[e.key as String] = _freezeJson(e.value);
    }
    return Map<String, dynamic>.unmodifiable(result);
  }
  if (value is List) return List<dynamic>.unmodifiable(value.map(_freezeJson));
  if (value == null ||
      value is String ||
      value is bool ||
      (value is num && value.isFinite)) {
    return value;
  }
  throw const FormatException('Invalid quest rule value');
}

dynamic _canonicalJson(dynamic value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonicalJson(value[key])};
  }
  if (value is List) return value.map(_canonicalJson).toList();
  return value;
}

String _fingerprint(Map<String, dynamic> value) =>
    sha256.convert(utf8.encode(jsonEncode(_canonicalJson(value)))).toString();

String _goalFingerprint(QuestProgressGoal goal) => _fingerprint({
  for (final e in goal.raw.entries)
    if (e.key != 'revision' && e.key != 'description')
      e.key: e.value is Map
          ? {
              for (final s in (e.value as Map).entries)
                if (s.key != 'description') s.key.toString(): s.value,
            }
          : e.value,
});

Map<String, String> _stepFingerprints(QuestProgressGoal goal) => {
  for (final step in goal.steps.entries)
    step.key: _fingerprint({
      for (final e in step.value.entries)
        if (!{'description', 'required', 'init'}.contains(e.key))
          e.key: e.value,
    }),
};

class _Record {
  _Record(this.period, this.apiType);
  String period;
  String? countPeriod;
  int? ruleType;
  int ruleRevision = 0;
  String? ruleFingerprint;
  int? resetInterval;
  final Map<String, String> stepFingerprints = {};
  final Map<String, int> stepRequirements = {};
  final int apiType;
  final Map<String, int> counts = {};
  bool claimed = false, blocked = false;
  Map<String, dynamic> toJson() => {
    'period': period,
    'countPeriod': countPeriod,
    'ruleType': ruleType,
    'ruleRevision': ruleRevision,
    'ruleFingerprint': ruleFingerprint,
    'stepFingerprints': stepFingerprints,
    'stepRequirements': stepRequirements,
    'resetInterval': resetInterval,
    'type': apiType,
    'counts': counts,
    'claimed': claimed,
    'blocked': blocked,
  };
  factory _Record.fromJson(Map<String, dynamic> json) {
    final r = _Record(json['period'] as String, _int(json['type']));
    r.countPeriod = json['countPeriod'] as String?;
    r.ruleType = json['ruleType'] as int?;
    r.ruleRevision = _int(json['ruleRevision']);
    r.ruleFingerprint = json['ruleFingerprint'] as String?;
    r.resetInterval = json['resetInterval'] as int?;
    for (final e in (json['stepFingerprints'] as Map? ?? {}).entries) {
      if (e.value is String) r.stepFingerprints[e.key.toString()] = e.value;
    }
    for (final e in (json['stepRequirements'] as Map? ?? {}).entries) {
      r.stepRequirements[e.key.toString()] = _int(e.value);
    }
    r.claimed = json['claimed'] == true;
    r.blocked = json['blocked'] == true;
    for (final e in (json['counts'] as Map? ?? {}).entries) {
      r.counts[e.key.toString()] = _int(e.value);
    }
    return r;
  }
}

Map<String, dynamic> _questToJson(GameQuest q) => {
  'id': q.id,
  'title': q.title,
  'detail': q.detail,
  'category': q.category,
  'type': q.type,
  'state': q.state,
  'flag': q.progressFlag,
  'materials': q.materials,
  'current': q.progressCurrent,
  'required': q.progressRequired,
  'verified': q.localCompletionVerified,
  'updated': q.updatedAt?.toIso8601String(),
};
GameQuest _questFromJson(Map<String, dynamic> q) => GameQuest(
  id: _int(q['id']),
  title: q['title']?.toString() ?? '',
  detail: q['detail']?.toString() ?? '',
  category: _int(q['category']),
  type: _int(q['type']),
  state: _int(q['state']),
  progressFlag: _int(q['flag']),
  materials: GameQuest.cachedMaterials(q['materials']),
  progressCurrent: q['current'] as int?,
  progressRequired: q['required'] as int?,
  localCompletionVerified: q['verified'] as bool?,
  updatedAt: DateTime.tryParse(q['updated']?.toString() ?? ''),
);

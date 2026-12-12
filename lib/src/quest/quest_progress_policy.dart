import 'quest_sortie_progress_policy.dart';

const _sameDayPractices = {
  318,
  330,
  337,
  339,
  342,
  345,
  346,
  348,
  350,
  353,
  354,
  355,
  356,
  357,
  362,
  368,
  371,
  372,
  373,
  375,
  377,
};

/// Local constraints that must survive every bundled or downloaded Poi update.
/// Revisions invalidate progress counted before the corresponding tightening.
Map<String, dynamic> applyQuestProgressPolicy(
  int id,
  Map<String, dynamic> source,
) {
  final raw = Map<String, dynamic>.from(source);
  const migratedIds = {
    249,
    337,
    339,
    345,
    346,
    354,
    355,
    356,
    357,
    362,
    368,
    371,
    373,
    375,
    377,
    875,
    888,
    903,
    904,
    912,
    928,
    975,
    977,
    1018,
    1045,
  };
  final existingRevision = switch (id) {
    373 || 977 => 2,
    318 || 350 || 372 || 1005 || 1138 => 1,
    _ => migratedIds.contains(id) ? 1 : 0,
  };
  final sameDayPractice = _sameDayPractices.contains(id);
  final minimumRevision =
      existingRevision + (sameDayPractice || id == 317 ? 1 : 0);
  final revision = raw['revision'];
  if ((!raw.containsKey('revision') && minimumRevision > 0) ||
      (revision is int && minimumRevision > revision && revision >= 0)) {
    raw['revision'] = minimumRevision;
  }
  if ({318, 977, 1005}.contains(id)) raw['fuzzy'] = true;
  if (sameDayPractice) raw['resetInterval'] = 1;
  if (id == 317 && raw.containsKey('practice_win_s')) {
    raw['resetInterval'] = 1;
    raw['dailyPrerequisite'] = 'practice_win_s';
  }

  const frenchIds = [492, 935, 965, 962, 491, 1051, 1053, 1055];
  for (final entry in raw.entries.toList()) {
    if (entry.value is! Map) continue;
    final step = Map<String, dynamic>.from(entry.value as Map);
    switch (id) {
      case 317:
        step['fleetId'] = [1];
      case 330:
        const carrierTypes = [7, 11, 18];
        final upstreamFlagships = step['flagshiptype'] as List? ?? carrierTypes;
        final flagships = upstreamFlagships
            .where(carrierTypes.contains)
            .toList();
        if (flagships.isNotEmpty) {
          step['flagshiptype'] = flagships;
        } else {
          // Preserve an upstream restriction even when it conflicts with the
          // carrier requirement. No fleet can satisfy both in that case.
          step['banshiptype'] = {
            ...step['banshiptype'] as List? ?? const [],
            ...upstreamFlagships,
          }.toList();
        }
        step['escortshiptype'] = [
          for (final group in step['escortshiptype'] as List? ?? const [])
            if (!_isLegacyCarrierGroup(group as List)) group,
        ];
        _requireCompanions(
          step,
          'escortshiptype',
          carrierTypes,
          1,
          preserveTotal: true,
        );
        _requireCompanions(step, 'escortshiptype', [2], 2, preserveTotal: true);
      case 337:
        step['distinctShipId'] = [
          [48, 49, 17, 18],
          4,
        ];
      case 372:
        _requireCompanions(step, 'escortshiptype', [10], 2);
        _requireCompanions(step, 'escortshiptype', [2], 2);
      case 373:
        // Keep all incoming alternatives and add the local condition with AND.
        // Replacing the OR group could broaden a future, narrower ID set.
        _requireCompanions(step, 'escortshipIdAll', frenchIds, 2);
    }
    raw[entry.key] = step;
  }
  applySortieQuestProgressPolicy(id, raw);
  return raw;
}

bool _isLegacyCarrierGroup(List group) {
  final types = group.first as List;
  return types.length == 2 &&
      types.contains(7) &&
      types.contains(11) &&
      group[1] == 1 &&
      (group.length == 2 || group[2] == false);
}

void _requireCompanions(
  Map<String, dynamic> step,
  String key,
  List<int> allowed,
  int required, {
  bool preserveTotal = false,
}) {
  final groups = [
    for (final group in step[key] as List? ?? const [])
      List<dynamic>.from(group as List),
  ];
  for (final group in groups) {
    final ids = group[0] as List;
    if (ids.length != allowed.length ||
        !ids.toSet().containsAll(allowed) ||
        (preserveTotal && (group.length == 2 || group[2] != true))) {
      continue;
    }
    if ((group[1] as int) < required) group[1] = required;
    if (group.length == 2) {
      group.add(true);
    } else {
      group[2] = true;
    }
    step[key] = groups;
    return;
  }
  groups.add([allowed, required, true]);
  step[key] = groups;
}

/// Sortie constraints independently verified against the game requirements.
/// Reapply these after Poi updates and when restoring cached rule datasets.
void applySortieQuestProgressPolicy(int id, Map<String, dynamic> raw) {
  final revision = switch (id) {
    249 => 2,
    244 || 248 || 267 || 268 || 274 || 281 || 282 || 865 || 997 => 1,
    _ => 0,
  };
  if (revision == 0) return;
  final previous = raw['revision'];
  if (!raw.containsKey('revision') ||
      previous is int && previous >= 0 && previous < revision) {
    raw['revision'] = revision;
  }

  for (final entry in raw.entries.toList()) {
    if (entry.value is! Map) continue;
    final step = Map<String, dynamic>.from(entry.value as Map);
    switch (id) {
      case 249: // Bm1
        step['distinctShipId'] = [
          [62, 63, 65],
          3,
        ];
      case 267 || 268: // B35, B36, including Miyuki as of January 2025
        step['distinctShipId'] = [
          [9, 10, 32, 11, 33],
          4,
        ];
      case 281 || 282: // B129, B130
        step['leadingShipIds'] = [541, 573];
        step['fleetId'] = [1];
      case 865: // B106, Saratoga Mk.II only
        step['flagshipExactId'] = [545];
        step['fleetId'] = [1];
      case 997: // B191
        step['escortshiptypeAny'] = [
          [
            [1],
            3,
          ],
          [
            [2],
            4,
          ],
          [
            [16],
            2,
          ],
        ];
    }
    if (const {244, 248, 268, 274}.contains(id) &&
        entry.key.split('@').first == 'battle_boss' &&
        !const {'SS', 'S', 'A', 'B'}.contains(step['minRank'])) {
      step['minRank'] = 'C';
    }
    raw[entry.key] = step;
  }
}

import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../battle/battle_detail_strings.dart';

class MoraleLookupStrings {
  const MoraleLookupStrings(this.locale);

  factory MoraleLookupStrings.of(BuildContext context) => MoraleLookupStrings(
    Localizations.maybeLocaleOf(context) ?? const Locale('zh'),
  );

  final Locale locale;

  static final _messages = {
    for (final locale in AppLocalizations.supportedLocales)
      locale: lookupAppLocalizations(locale),
  };

  Locale get _resolvedLocale => switch (locale.languageCode) {
    'ja' => const Locale('ja'),
    'ko' => const Locale('ko'),
    'zh'
        when locale.scriptCode == 'Hant' ||
            const ['TW', 'HK', 'MO'].contains(locale.countryCode) =>
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    'zh' => const Locale('zh'),
    _ => const Locale('en'),
  };

  AppLocalizations get _l10n => _messages[_resolvedLocale]!;

  String get title => _l10n.moraleLookupTitle;
  String get briefTitle => _l10n.moraleLookupBriefTitle;
  String get teams => _l10n.moraleLookupTeams;
  String get presets => _l10n.moraleLookupPresets;
  String get fleets => _l10n.moraleLookupFleets;
  String get presetHelp => _l10n.moraleLookupPresetHelp;
  String get noPresets => _l10n.moraleLookupNoPresets;
  String get noTrackedTeams => _l10n.moraleLookupNoTrackedTeams;
  String get awaitingFleet => _l10n.moraleLookupAwaitingFleet;
  String get noShips => _l10n.moraleLookupNoShips;
  String get lowest => _l10n.moraleLookupLowest;
  String get recovery => _l10n.moraleLookupRecovery;
  String get recovered => _l10n.moraleRecovered;
  String get morale => _l10n.moraleLookupMorale;
  String get ship => _l10n.moraleLookupShip;
  String get shipType => _l10n.moraleLookupShipType;
  String get sortie => _l10n.moraleLookupSortie;
  String get expedition => _l10n.moraleLookupExpedition;
  String get partialSortie => _l10n.moraleLookupPartialSortie;
  String get partialExpedition => _l10n.moraleLookupPartialExpedition;
  String get track => _l10n.moraleLookupTrack;
  String get on => _l10n.moraleLookupOn;
  String get off => _l10n.moraleLookupOff;
  String get threshold => _l10n.moraleLookupThreshold;
  String get thresholdRange => _l10n.moraleLookupThresholdRange;

  String shipCount(int count) =>
      BattleDetailStrings.forLocale(_resolvedLocale).shipCount(count);

  String recoveryNotice(
    String teamName,
    int minimum, {
    required bool estimated,
  }) => estimated
      ? _l10n.moraleLookupEstimatedRecovery(teamName, minimum)
      : _l10n.moraleLookupConfirmedRecovery(teamName, minimum);
}

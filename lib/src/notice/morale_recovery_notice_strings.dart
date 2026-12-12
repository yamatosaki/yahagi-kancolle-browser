import '../../l10n/app_localizations.dart';

final _messages = {
  for (final locale in AppLocalizations.supportedLocales)
    locale.toString(): lookupAppLocalizations(locale),
};

AppLocalizations _noticeStrings(String locale) =>
    _messages[locale] ?? _messages['zh']!;

String moraleRecoveryNoticeSettingLabel(String locale) =>
    _noticeStrings(locale).moraleRecoveryNoticeSettingLabel;

String moraleRecoveryNoticeCount(String locale, int count) =>
    _noticeStrings(locale).moraleRecoveryNoticeCount(count);

String moraleRecoveryNoticeMessage(
  String locale, {
  required String fleetName,
  required int minimumCondition,
  required bool estimated,
}) {
  final l10n = _noticeStrings(locale);
  return estimated
      ? l10n.moraleRecoveryNoticeEstimated(fleetName, minimumCondition)
      : l10n.moraleRecoveryNoticeConfirmed(fleetName, minimumCondition);
}

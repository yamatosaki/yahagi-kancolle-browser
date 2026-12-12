String moraleRecoveryNoticeSettingLabel(String locale) => switch (locale) {
  'zh_Hant' => '士氣查詢',
  'ja' => '士気確認',
  'ko' => '사기 확인',
  'en' => 'Morale lookup',
  _ => '士气查询',
};

String moraleRecoveryNoticeCount(String locale, int count) => switch (locale) {
  'zh_Hant' => '士氣提醒（$count隊）',
  'ja' => '疲労回復通知（$count 編成）',
  'ko' => '피로 회복 알림 ($count개 편성)',
  'en' => 'Morale alerts ($count fleets)',
  _ => '士气提醒（$count队）',
};

String moraleRecoveryNoticeMessage(
  String locale, {
  required String fleetName,
  required int minimumCondition,
  required bool estimated,
}) => switch ((locale, estimated)) {
  ('zh_Hant', true) => '$fleetName · 最低士氣預計已達 $minimumCondition',
  ('zh_Hant', false) => '$fleetName · 最低士氣已達 $minimumCondition',
  ('ja', true) => '$fleetName・最低コンディション $minimumCondition 到達見込み',
  ('ja', false) => '$fleetName・最低コンディションが $minimumCondition に到達',
  ('ko', true) => '$fleetName · 최저 컨디션 $minimumCondition 도달 예상',
  ('ko', false) => '$fleetName · 최저 컨디션 $minimumCondition 도달',
  ('en', true) =>
    '$fleetName · Estimated minimum morale reached $minimumCondition',
  ('en', false) => '$fleetName · Minimum morale reached $minimumCondition',
  (_, true) => '$fleetName · 最低士气预计已达 $minimumCondition',
  (_, false) => '$fleetName · 最低士气已达 $minimumCondition',
};

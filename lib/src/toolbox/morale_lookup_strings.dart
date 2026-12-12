import 'package:flutter/widgets.dart';

class MoraleLookupStrings {
  const MoraleLookupStrings(this.locale);

  factory MoraleLookupStrings.of(BuildContext context) => MoraleLookupStrings(
    Localizations.maybeLocaleOf(context) ?? const Locale('zh'),
  );

  final Locale locale;

  String _text(String zh, String hant, String ja, String ko, String en) =>
      switch (locale.languageCode) {
        'en' => en,
        'ko' => ko,
        'ja' => ja,
        'zh'
            when locale.scriptCode == 'Hant' ||
                const ['TW', 'HK', 'MO'].contains(locale.countryCode) =>
          hant,
        'zh' => zh,
        _ => en,
      };

  String get title => _text('士气速查', '士氣速查', '士気確認', '사기 확인', 'Morale lookup');
  String get briefTitle =>
      _text('士气简报', '士氣簡報', '士気概要', '사기 요약', 'Morale briefing');
  String get teams => _text('编队', '編隊', '編成', '편성', 'Teams');
  String get presets => _text('编成记录', '編成記錄', '編成記録', '편성 기록', 'Fleet presets');
  String get fleets =>
      _text('当前舰队', '目前艦隊', '現在の艦隊', '현재 함대', 'Current fleets');
  String get presetHelp => _text(
    '打开游戏里的「编成记录」读取名单。',
    '開啟遊戲內的「編成記錄」讀取名單。',
    'ゲーム内の「編成記録」を開くと読み込めます。',
    '게임의 「편성 기록」을 열면 목록을 불러옵니다.',
    'Open Fleet Presets in the game to load the list.',
  );
  String get noPresets => _text(
    '没有已保存的编成',
    '沒有已儲存的編成',
    '保存された編成はありません',
    '저장된 편성이 없습니다',
    'No saved presets',
  );
  String get noTrackedTeams => _text(
    '在士气速查中开启「提醒此队」后显示。',
    '在士氣速查中開啟「提醒此隊」後顯示。',
    '士気確認で「この編成を通知」をオンにすると表示されます。',
    '사기 확인에서 「이 편성 알림」을 켜면 표시됩니다.',
    'Enable Notify for a team in Morale lookup to show it here.',
  );
  String get awaitingFleet => _text(
    '正在等待舰队数据',
    '正在等待艦隊資料',
    '艦隊データを待っています',
    '함대 데이터를 기다리는 중',
    'Waiting for fleet data',
  );
  String get noShips =>
      _text('暂无舰娘', '暫無艦娘', '艦娘がいません', '함선이 없습니다', 'No ships');
  String get lowest => _text('最低士气', '最低士氣', '最低士気', '최저 사기', 'Lowest morale');
  String get recovery => _text('恢复倒计时', '恢復倒數', '回復まで', '회복까지', 'Recovery');
  String get recovered => _text('已恢复', '已恢復', '回復済み', '회복 완료', 'Recovered');
  String get morale => _text('士气', '士氣', '士気', '사기', 'Morale');
  String get ship => _text('舰娘', '艦娘', '艦娘', '함선', 'Ship');
  String get shipType => _text('舰种', '艦種', '艦種', '함종', 'Type');
  String shipCount(int count) => _text(
    '$count 艘',
    '$count 艘',
    '$count 隻',
    '$count척',
    count == 1 ? '1 ship' : '$count ships',
  );
  String get sortie => _text('出击中', '出擊中', '出撃中', '출격 중', 'On sortie');
  String get expedition => _text('远征中', '遠征中', '遠征中', '원정 중', 'Expedition');
  String get partialSortie =>
      _text('有舰出击', '有艦出擊', '出撃艦あり', '출격함 있음', 'Ships on sortie');
  String get partialExpedition =>
      _text('有舰远征', '有艦遠征', '遠征艦あり', '원정함 있음', 'Ships away');
  String get track => _text('提醒此队', '提醒此隊', 'この編成を通知', '이 편성 알림', 'Notify');
  String get on => _text('开', '開', 'ON', '켬', 'ON');
  String get off => _text('关', '關', 'OFF', '끔', 'OFF');
  String get threshold => _text('提醒阈值', '提醒門檻', '通知しきい値', '알림 기준', 'Threshold');
  String get thresholdRange => _text(
    '请输入 0～49 的整数',
    '請輸入 0～49 的整數',
    '0～49 の整数を入力してください',
    '0~49 사이의 정수를 입력하세요',
    'Enter a whole number from 0 to 49',
  );
  String recoveryNotice(
    String teamName,
    int minimum, {
    required bool estimated,
  }) => estimated
      ? _text(
          '$teamName 士气已恢复（预计） · 最低 $minimum',
          '$teamName 士氣已恢復（預計） · 最低 $minimum',
          '$teamName の士気が回復（推定）・最低 $minimum',
          '$teamName 사기 회복 예상 · 최저 $minimum',
          '$teamName morale recovered (estimated) · lowest $minimum',
        )
      : _text(
          '$teamName 士气已恢复 · 最低 $minimum',
          '$teamName 士氣已恢復 · 最低 $minimum',
          '$teamName の士気が回復・最低 $minimum',
          '$teamName 사기 회복 · 최저 $minimum',
          '$teamName morale recovered · lowest $minimum',
        );
}

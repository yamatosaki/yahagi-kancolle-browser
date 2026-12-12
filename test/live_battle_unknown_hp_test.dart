import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/live_battle_card.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/battle/prophet_hp_bar.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_status_visuals.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_reducer.dart';

import 'fixtures/kcsapi_fixtures.dart';

Future<void> _checkPanels(WidgetTester tester, {required bool compact}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(280, 800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final reducer = GameStateReducer();
  final state = reducer.reduce(
    reducer.reduce(GameState.empty, start2Event),
    portEvent,
  );
  final controller = BattleController(
    gameState: () => state,
    predictionExecutor: const ImmediateBattlePredictionExecutor(),
  );
  addTearDown(controller.dispose);
  // Explicitly hidden, a non-numeric field which parses to a low HP value,
  // and an absent entry must all be distinguished from a genuine zero.
  controller.accept(
    kcsapiEvent('/kcsapi/api_req_combined_battle/ec_battle', {
      'api_deck_id': 1,
      'api_f_nowhps': [30, 15],
      'api_f_maxhps': [30, 15],
      'api_ship_ke': [501, 502, 503],
      'api_e_nowhps': [48, 'N/A', 0],
      'api_e_maxhps': [48, 'N/A', 30],
      'api_ship_ke_combined': [504, 505],
      'api_e_nowhps_combined': ['8'],
      'api_e_maxhps_combined': [48],
    }, sequence: 203),
  );
  await controller.idle;
  final live = controller.current!;
  expect(live.enemyMain.map((ship) => ship.hpUnknown), [false, true, false]);
  expect(live.enemyEscort.map((ship) => ship.hpUnknown), [true, true]);

  Finder main(int i) => find.byKey(
    Key(compact ? 'compact-bar-enemy-main-$i' : 'battle-ship-enemy-$i'),
  );
  Finder escort(int i) => find.byKey(
    Key(compact ? 'compact-bar-enemy-escort-$i' : 'battle-ship-enemy-${6 + i}'),
  );
  for (final (locale, label) in const [
    (Locale('zh'), '耐久未知'),
    (Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'), '耐久未知'),
    (Locale('ja'), '耐久不明'),
    (Locale('ko'), '내구 미확인'),
    (Locale('en'), 'Unknown HP'),
  ]) {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: SingleChildScrollView(
            child: LiveBattleCard(
              controller: controller,
              collapsed: false,
              onToggleCollapse: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    if (compact &&
        find.byKey(const Key('compact-battle-panel')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const Key('battle-mode-compact')));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
    expect(
      Localizations.localeOf(tester.element(find.byType(LiveBattleCard))),
      locale,
    );
    for (final (row, hp) in [(main(0), '48 / 48'), (main(2), '0 / 30')]) {
      expect(find.descendant(of: row, matching: find.text(hp)), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.byType(ProphetHpBar)),
        findsOneWidget,
      );
    }
    expect(find.text('30 / 30'), findsOneWidget);
    if (!compact) {
      expect(
        find.descendant(
          of: main(1),
          matching: find.text(live.enemyMain[1].name),
        ),
        findsOneWidget,
      );
    }
    for (final row in [main(1), escort(0), escort(1)]) {
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.textContaining(RegExp(r'\d+ / \d+')),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: row, matching: find.byType(ProphetHpBar)),
        findsNothing,
      );
      expect(
        find.ancestor(of: row, matching: find.byType(DamagePulseBuilder)),
        findsNothing,
      );
      expect(
        find.descendant(of: row, matching: find.byType(DamagePulseBuilder)),
        findsNothing,
      );
    }
  }
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  testWidgets(
    'detailed battle labels unknown enemy HP without a bar in five locales',
    (tester) async {
      await _checkPanels(tester, compact: false);
    },
  );
  testWidgets(
    'compact battle labels unknown enemy HP without a bar in five locales',
    (tester) async {
      await _checkPanels(tester, compact: true);
    },
  );
}

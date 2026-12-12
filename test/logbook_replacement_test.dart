import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_detail_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_page.dart';
import 'package:yahagi_kancolle_browser/src/widgets/frozen_data_table.dart';

enum _Change { clear, checkedClear, restore, append }

void main() {
  for (final change in _Change.values) {
    for (final detail in [false, true]) {
      testWidgets(
        'hidden logbook reconciles ${change.name} with open detail=$detail',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1200, 700);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final db = await LogbookDatabase.openForTesting();
          addTearDown(db.close);
          final battle = BattleController(gameState: () => GameState.empty);
          addTearDown(battle.dispose);

          BattleDetailSnapshot snapshot(String label) => BattleDetailSnapshot(
            completedAtMillis: 1000,
            mapLabel: label,
            nodeLabel: 'A点',
            rank: 'S',
            enemyFleetName: '测试敌舰队',
          );
          Future<int> insert(String name, int time) => db.insertBattleRecord(
            BattleRecord(
              battle: const LiveBattle(
                context: BattleContext(mapAreaId: 1, mapInfoNo: 1, node: 1),
                rank: BattleRank.s,
              ),
              completedAt: DateTime.fromMillisecondsSinceEpoch(time),
              detail: snapshot(name),
            ),
            mapName: name,
          );
          Future<void> show(bool visible) async {
            await tester.pumpWidget(
              MaterialApp(
                locale: const Locale('zh'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: LogbookPage(
                    database: db,
                    battleController: battle,
                    workspaceVisible: visible,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          const listKey = Key('logbook-table-sortie');
          const detailKey = Key('battle-detail-page');
          await insert('旧海域甲', 1000);
          final oldId = await insert('旧海域乙', 2000);
          await show(true);
          expect(find.text('旧海域甲 (1-1)'), findsOneWidget);
          expect(find.text('旧海域乙 (1-1)'), findsOneWidget);
          if (detail) {
            await tester.tap(find.text('旧海域乙 (1-1)'));
            await tester.pumpAndSettle();
            expect(find.byKey(detailKey), findsOneWidget);
            expect(find.text('战斗详情 · 旧海域乙 A点'), findsOneWidget);
          }
          await show(false);
          switch (change) {
            case _Change.clear:
              await db.clearAll();
              await insert('新海域', 3000);
            case _Change.checkedClear:
              expect(
                await db.clearAllIfSnapshotMatches(await db.backupSnapshot()),
                isTrue,
              );
              await insert('新海域', 3000);
            case _Change.restore:
              final tables = await db.backupSnapshot();
              final sameId = tables['battle_logs']!.singleWhere(
                (r) => r['id'] == oldId,
              );
              tables['battle_logs'] = [
                {
                  ...sameId,
                  'map_name': '新海域',
                  'detail_json': jsonEncode(snapshot('新海域').toJson()),
                },
              ];
              // Snapshot validation uses compute on a worker isolate.
              await tester.runAsync(() => db.restoreSnapshot(tables));
              expect(tester.takeException(), isNull);
            case _Change.append:
              await insert('新海域', 3000);
          }
          final expected = await db.getSortieRecords();
          final append = change == _Change.append;
          expect(expected, hasLength(append ? 3 : 1));
          expect(expected.first['map_name'], '新海域');
          await show(true);
          if (append && detail) {
            expect(find.text('战斗详情 · 旧海域乙 A点'), findsOneWidget);
            await tester.tap(find.byKey(const Key('battle-detail-back')));
            await tester.pumpAndSettle();
          }
          expect(find.byKey(detailKey), findsNothing);
          final table = tester.widget<FrozenDataTable>(find.byKey(listKey));
          expect(table.verticalAnchorKeys, expected.map((r) => r['id']));
          expect(
            find.text('旧海域甲 (1-1)'),
            append ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('旧海域乙 (1-1)'),
            append ? findsOneWidget : findsNothing,
          );
          await tester.tap(find.text('新海域 (1-1)'));
          await tester.pumpAndSettle();
          expect(find.text('战斗详情 · 新海域 A点'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}

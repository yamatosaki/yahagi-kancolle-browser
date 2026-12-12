import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_detail_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_database.dart';
import 'package:yahagi_kancolle_browser/src/logbook/logbook_page.dart';

void main() {
  for (final detail in [false, true]) {
    testWidgets('late pre-clear read is discarded, detail=$detail', (
      tester,
    ) async {
      final backing = await LogbookDatabase.openForTesting();
      addTearDown(backing.close);
      final battle = BattleController(gameState: () => GameState.empty);
      addTearDown(battle.dispose);
      await backing.insertBattleRecord(
        BattleRecord(
          battle: const LiveBattle(
            context: BattleContext(mapAreaId: 1, mapInfoNo: 1, node: 1),
            rank: BattleRank.s,
          ),
          completedAt: DateTime.fromMillisecondsSinceEpoch(1000),
          detail: const BattleDetailSnapshot(
            completedAtMillis: 1000,
            mapLabel: '旧海域',
            nodeLabel: 'A点',
            rank: 'S',
            enemyFleetName: '测试敌舰队',
          ),
        ),
        mapName: '旧海域',
      );
      final gate = _ReadGate(await backing.database, detail);
      final db = LogbookDatabase.lazyForTesting(() async => gate);
      final app = MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LogbookPage(database: db, battleController: battle),
        ),
      );
      try {
        await tester.pumpWidget(app);
        await tester.pump();
        if (detail) {
          await tester.pumpAndSettle();
          await tester.tap(find.text('旧海域 (1-1)'));
          await tester.pump();
        }
        expect(gate.captured.isCompleted, isTrue);
        await db.clearAll();
        await db.insertMapResourceRecord(
          MapResourceLogEntry(
            eventKey: 'new',
            timestamp: DateTime.fromMillisecondsSinceEpoch(2000),
            mapArea: 1,
            mapNo: 1,
            mapName: '新海域',
            node: 1,
          ),
        );
        await tester.pump();
        gate.release.complete();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('battle-detail-page')), findsNothing);
        expect(find.text('旧海域 (1-1)'), findsNothing);
        expect(find.text('新海域 (1-1)'), findsOneWidget);
        expect(find.text('共 1 条'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.release.isCompleted) gate.release.complete();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }
}

class _ReadGate extends Fake implements Database {
  _ReadGate(this.inner, this.detail);

  final Database inner;
  final bool detail;
  final captured = Completer<void>();
  final release = Completer<void>();

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) => inner.transaction(action, exclusive: exclusive);

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) => inner.insert(
    table,
    values,
    nullColumnHack: nullColumnHack,
    conflictAlgorithm: conflictAlgorithm,
  );

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    final rows = await inner.rawQuery(sql, arguments);
    if (!detail && !captured.isCompleted && sql.contains('UNION ALL')) {
      expect(rows.single['map_name'], '旧海域');
      captured.complete();
      await release.future;
    }
    return rows;
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final rows = await inner.query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    if (detail &&
        !captured.isCompleted &&
        columns?.contains('detail_json') == true) {
      expect(
        jsonDecode(rows.single['detail_json'] as String)['mapLabel'],
        '旧海域',
      );
      captured.complete();
      await release.future;
    }
    return rows;
  }
}

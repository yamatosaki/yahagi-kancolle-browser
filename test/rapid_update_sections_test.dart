// No network. Each real controller receives a deferred in-memory client.
import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/fcd_map_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/fcd_map_dataset.dart';
import 'package:yahagi_kancolle_browser/src/battle/fcd_map_update_service.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_catalog_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_catalog_dataset.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_catalog_update_service.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_dataset.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_rules_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_update_service.dart';
import 'package:yahagi_kancolle_browser/src/settings/enemy_catalog_update_section.dart';
import 'package:yahagi_kancolle_browser/src/settings/fcd_map_update_section.dart';
import 'package:yahagi_kancolle_browser/src/settings/quest_catalog_update_section.dart';
import 'package:yahagi_kancolle_browser/src/settings/quest_progress_update_section.dart';
import 'package:yahagi_kancolle_browser/src/settings/sortie_map_catalog_update_section.dart';
import 'package:yahagi_kancolle_browser/src/subtitles/ship_subtitle_catalog.dart';
import 'package:yahagi_kancolle_browser/src/subtitles/ship_subtitle_catalog_controller.dart';
import 'package:yahagi_kancolle_browser/src/subtitles/ship_subtitle_update_section.dart';
import 'package:yahagi_kancolle_browser/src/subtitles/ship_subtitle_update_service.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/enemy_catalog.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/enemy_catalog_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/enemy_catalog_update_service.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/sortie_map_catalog_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/sortie_map_catalog_update_service.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/sortie_map_query/sortie_map_models.dart';

import 'enemy_catalog_test.dart' show enemyCatalogFixture;

class _Gate {
  final pending = <Completer<void>>[];

  Future<T> hold<T>(T result) async {
    final blocker = Completer<void>();
    pending.add(blocker);
    await blocker.future;
    return result;
  }
}

final class _Fcd extends _Gate implements FcdMapUpdateClient {
  @override
  Future<FcdMapUpdateResult> checkAndUpdate({required FcdMapDataset current}) =>
      hold(FcdMapUpToDate(current.version));
}

final class _Quests extends _Gate implements QuestCatalogUpdateClient {
  @override
  Future<QuestCatalogUpdateResult> checkAndUpdate({
    required QuestCatalogDataset current,
  }) => hold(QuestCatalogUpToDate(current.version));
}

final class _Progress extends _Gate implements QuestProgressUpdateClient {
  @override
  Future<QuestProgressUpdateResult> checkAndUpdate({
    required QuestProgressDataset current,
  }) => hold(QuestProgressUpToDate(current.version));
}

final class _MapCatalog extends _Gate implements SortieMapCatalogUpdateClient {
  @override
  Future<SortieMapCatalogUpdateResult> checkAndUpdate({
    required SortieMapCatalogData current,
  }) => hold(SortieMapCatalogUpToDate(current.versionInfo, sourceHost: 'test'));
}

final class _Enemies extends _Gate implements EnemyCatalogUpdateClient {
  @override
  Future<EnemyCatalogUpdateResult> checkAndUpdate({
    required EnemyCatalogData current,
  }) => hold(EnemyCatalogUpToDate(current, sourceHost: 'test'));
}

final class _Subtitles extends _Gate implements ShipSubtitleUpdateClient {
  @override
  Future<ShipSubtitleUpdateResult> checkAndUpdate({
    required ShipSubtitleCatalog current,
  }) => hold(ShipSubtitleUpToDate(current, sourceHost: 'test'));
}

class _DialogCount extends NavigatorObserver {
  int pushes = 0;
  int pops = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is DialogRoute) pushes++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is DialogRoute) pops++;
  }
}

Future<void> _exercise(
  WidgetTester tester,
  _Gate gate,
  Widget section,
  String key,
) async {
  final routes = _DialogCount();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      navigatorObservers: [routes],
      home: Scaffold(body: section),
    ),
  );
  await tester.pumpAndSettle();
  final button = find.byKey(Key(key));
  final dialog = find.byType(AlertDialog, skipOffstage: false);
  final confirm = AppLocalizations.of(tester.element(button))!.confirm;
  expect(gate.pending, isEmpty);
  expect(routes.pushes, 0);
  expect(dialog, findsNothing);

  // First a same-frame pair. Then a new request after dismissing the result.
  for (final attempt in [1, 2]) {
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    if (attempt == 1) {
      // Intentionally no pump between the two real pointer actions.
      await tester.tap(button);
    }
    // Allow controllers that defer the client to a microtask to start work.
    await tester.pump();
    expect(gate.pending, hasLength(attempt), reason: '$key client calls');
    expect(gate.pending.last.isCompleted, isFalse);
    expect(tester.widget<IconButton>(button).onPressed, isNull);
    expect(dialog, findsNothing);
    expect(routes.pushes, attempt - 1);
    gate.pending.last.complete();
    await tester.pumpAndSettle();

    expect(
      routes.pushes - routes.pops,
      1,
      reason: '$key must present one result route for one request',
    );
    expect(routes.pushes, attempt);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.textContaining('最新版本')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: dialog, matching: find.text(confirm)));
    await tester.pumpAndSettle();
    expect(routes.pops, attempt);
    expect(dialog, findsNothing);
    expect(routes.navigator!.canPop(), isFalse);
    expect(gate.pending, hasLength(attempt));
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  }
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  testWidgets('FcdMap rapid taps share one dialog and allow a fresh check', (
    tester,
  ) async {
    final gate = _Fcd();
    final controller = FcdMapController(
      dataset: FcdMapDataset.parse(
        '{"meta":{"name":"map","version":"2026/07/01/01"},'
        '"data":{"5-6":{"route":{"42":["X","Y"]}}}}',
        minimumMapCount: 1,
      ),
      updater: gate,
    );
    addTearDown(controller.dispose);
    await _exercise(
      tester,
      gate,
      FcdMapUpdateSection(controller: controller),
      'fcd-map-check-button',
    );
  });

  testWidgets(
    'QuestCatalog rapid taps share one dialog and allow a fresh check',
    (tester) async {
      final gate = _Quests();
      final raw = jsonEncode({
        '1': {'code': 'A1', 'name': 'Fixture', 'desc': ''},
      });
      final controller = QuestCatalogController(
        dataset: QuestCatalogDataset.parse(
          rawJson: raw,
          version: QuestCatalogVersion(
            committedAt: DateTime.utc(2026, 8, 1),
            commitSha: '1'.padLeft(40, '0'),
            sha256: sha256.convert(utf8.encode(raw)).toString(),
          ),
          minimumQuestCount: 1,
        ),
        updater: gate,
      );
      addTearDown(controller.dispose);
      await _exercise(
        tester,
        gate,
        QuestCatalogUpdateSection(controller: controller),
        'quest-catalog-check-button',
      );
    },
  );

  testWidgets(
    'QuestProgress rapid taps share one dialog and allow a fresh check',
    (tester) async {
      final gate = _Progress();
      final controller = QuestProgressRulesController(
        dataset: QuestProgressDataset.parsePayload(
          jsonEncode({
            'meta': {'name': 'questgoal', 'version': '2026/10/25/01'},
            'data': {
              '301': {
                'practice_win_a': {
                  'description': 'A',
                  'required': 3,
                  'init': 0,
                },
              },
            },
          }),
        ),
        updater: gate,
      );
      addTearDown(controller.dispose);
      await _exercise(
        tester,
        gate,
        QuestProgressUpdateSection(controller: controller),
        'quest-progress-check-update-button',
      );
    },
  );

  testWidgets(
    'SortieMapCatalog rapid taps share one dialog and allow a fresh check',
    (tester) async {
      final gate = _MapCatalog();
      final controller = SortieMapCatalogController(
        data: const SortieMapCatalogData(
          version: 1,
          dataVersion: '2026.09.20',
          revision: 2026092001,
          source: 'test',
          maps: <SortieMapInfo>[],
        ),
        updater: gate,
      );
      addTearDown(controller.dispose);
      await _exercise(
        tester,
        gate,
        SortieMapCatalogUpdateSection(controller: controller),
        'sortie-map-catalog-check-button',
      );
    },
  );

  testWidgets(
    'EnemyCatalog rapid taps share one dialog and allow a fresh check',
    (tester) async {
      final gate = _Enemies();
      final controller = EnemyCatalogController(
        data: EnemyCatalogData.fromJsonString(enemyCatalogFixture),
        updater: gate,
      );
      addTearDown(controller.dispose);
      await _exercise(
        tester,
        gate,
        EnemyCatalogUpdateSection(controller: controller),
        'enemy-catalog-check-button',
      );
    },
  );

  testWidgets(
    'ShipSubtitle rapid taps share one dialog and allow a fresh check',
    (tester) async {
      final gate = _Subtitles();
      final controller = ShipSubtitleCatalogController(
        data: ShipSubtitleCatalog(
          version: '2026101805',
          quotes: {
            '1': {'1': 'Fixture'},
          },
        ),
        updater: gate,
      );
      addTearDown(controller.dispose);
      await _exercise(
        tester,
        gate,
        ShipSubtitleUpdateSection(controller: controller),
        'ship-subtitle-check-button',
      );
    },
  );
}

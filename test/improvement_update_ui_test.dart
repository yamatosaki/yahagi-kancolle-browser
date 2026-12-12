import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/improvement/improvement_dataset.dart';
import 'package:yahagi_kancolle_browser/src/improvement/improvement_dataset_update_section.dart';
import 'package:yahagi_kancolle_browser/src/improvement/improvement_dataset_update_service.dart';
import 'package:yahagi_kancolle_browser/src/improvement/improvement_planner_controller.dart';

class _Client implements ImprovementUpdateClient {
  final pending = <Completer<ImprovementUpdateResult>>[];
  @override
  Future<ImprovementUpdateResult> checkAndUpdate(ImprovementDataset current) {
    final op = Completer<ImprovementUpdateResult>();
    pending.add(op);
    return op.future;
  }
}

ImprovementDataset _data(String date, int id) {
  const stage = ImprovementStageCost(
    developmentMin: 1,
    developmentMax: 2,
    improvementMin: 1,
    improvementMax: 2,
    items: [],
  );
  return ImprovementDataset(
    version: ImprovementDatasetVersion(dataVersion: date, commitSha: 'a' * 40),
    entries: [
      ImprovementEntry(
        equipmentId: id,
        baseCost: const ImprovementResourceCost(
          fuel: 2,
          ammo: 2,
          steel: 2,
          bauxite: 2,
        ),
        arrangements: [
          ImprovementArrangement(
            secretaryId: 31,
            secretaryLabel: 'Fixture',
            weekdays: {1},
          ),
        ],
        stage0: stage,
        stage1: stage,
        upgrades: [],
      ),
    ],
  );
}

void main() {
  late _Client client;
  late ImprovementPlannerController controller;
  const previous = '2026-01-05';
  const next = '2026-01-12';
  final initial = _data(previous, 1);
  final update = _data(next, 2);
  final button = find.byKey(const Key('improvement-data-check-button'));
  final dialog = find.byType(AlertDialog);
  Widget page(Locale locale) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ImprovementDatasetUpdateSection(controller: controller),
    ),
  );
  int row() => controller.rowsFor(GameState.empty).single.entry.equipmentId;
  setUp(() {
    client = _Client();
    controller = ImprovementPlannerController(
      dataset: initial,
      updater: client,
      clock: () => DateTime.utc(2026, 1, 5),
    );
  });
  tearDown(() => controller.dispose());
  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      'improvement manual update keeps schedule through failures and refreshes in $locale',
      (tester) async {
        await tester.pumpWidget(page(locale));
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(tester.element(button))!;
        expect(find.textContaining(previous), findsOneWidget);
        expect(row(), 1);
        var n = 0;
        for (final failure in ImprovementUpdateFailure.values) {
          await tester.tap(button);
          await tester.pump();
          expect(tester.widget<IconButton>(button).onPressed, isNull);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          await tester.tap(button);
          expect(client.pending, hasLength(++n));
          client.pending.last.complete(
            ImprovementUpdateFailed(failure, 'local fixture'),
          );
          await tester.pumpAndSettle();
          expect(dialog, findsOneWidget);
          final expected = switch (failure) {
            ImprovementUpdateFailure.network =>
              l10n.improvementDatasetNetworkError(previous),
            ImprovementUpdateFailure.validation =>
              l10n.improvementDatasetValidationError(previous),
            ImprovementUpdateFailure.storage =>
              l10n.improvementDatasetStorageError(previous),
          };
          expect(find.text(expected), findsOneWidget);
          expect(controller.dataset, same(initial));
          expect(row(), 1);
          await tester.tap(find.text(l10n.confirm));
          await tester.pumpAndSettle();
          expect(dialog, findsNothing);
        }
        await tester.tap(button);
        client.pending.last.complete(ImprovementUpdated(update));
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.improvementDatasetUpdated(previous, next)),
          findsOneWidget,
        );
        await tester.tap(find.text(l10n.confirm));
        await tester.pumpAndSettle();
        expect(find.textContaining(next), findsOneWidget);
        expect(controller.lastCheckedAt, isNotNull);
        expect(row(), 2);
        await tester.tap(button);
        client.pending.last.complete(const ImprovementUpToDate());
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.improvementDatasetUpToDate(next)),
          findsOneWidget,
        );
        await tester.tap(find.text(l10n.confirm));
        await tester.pumpAndSettle();
        expect(controller.isCheckingUpdates, isFalse);
        expect(client.pending, hasLength(5));
        expect(row(), 2);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'improvement rapid taps before rebuild must show only one result',
    (tester) async {
      await tester.pumpWidget(page(const Locale('en')));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(button))!;
      await tester.tap(button);
      await tester.tap(button);
      expect(client.pending, hasLength(1));
      client.pending.single.complete(ImprovementUpdated(update));
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
      await tester.tap(find.text(l10n.confirm));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(row(), 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'improvement result after leaving does not present a stale dialog',
    (tester) async {
      await tester.pumpWidget(page(const Locale('zh')));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      client.pending.single.complete(ImprovementUpdated(update));
      await tester.pumpAndSettle();
      expect(row(), 2);
      await tester.pumpWidget(page(const Locale('ja')));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.textContaining(next), findsOneWidget);
      expect(tester.widget<IconButton>(button).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'controller without an update client reports an error and clears busy state',
    () async {
      final offline = ImprovementPlannerController(dataset: initial);
      addTearDown(offline.dispose);
      expect(await offline.checkForUpdates(), isA<ImprovementUpdateFailed>());
      expect(offline.isCheckingUpdates, isFalse);
      expect(offline.dataset, same(initial));
    },
  );
  test('late update completion cannot notify a disposed controller', () async {
    final shortLived = ImprovementPlannerController(
      dataset: initial,
      updater: client,
    );
    final pending = shortLived.checkForUpdates();
    expect(shortLived.checkForUpdates(), same(pending));
    shortLived.dispose();
    client.pending.single.complete(ImprovementUpdated(update));
    expect(await pending, isA<ImprovementUpdated>());
    expect(shortLived.isCheckingUpdates, isFalse);
  });
}

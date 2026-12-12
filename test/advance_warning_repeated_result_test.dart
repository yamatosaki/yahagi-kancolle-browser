import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_damage_alert.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/capture/battle_result_warning_overlay.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_controller.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_port.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_store.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  for (final tail in ['none', 'repeat', 'invalid', 'terminal']) {
    testWidgets('post-battle warning follows the accepted result, tail=$tail', (
      tester,
    ) async {
      final account = AccountSession(initialMemberId: 11);
      final settings = await SafetySettingsController.load(
        MemorySafetySettingsStore(),
      );
      await settings.setAdvanceWarningTimings(
        AdvanceWarningTimingSettings.battleOnly,
      );
      final state = GameStateController(
        accountSession: account,
        initialState: const GameState(
          memberId: 11,
          hasPortData: true,
          hasEquipmentInventory: true,
          ships: {
            1: OwnedShip(
              id: 1,
              masterId: 1,
              level: 1,
              currentHp: 30,
              maxHp: 30,
            ),
            2: OwnedShip(
              id: 2,
              masterId: 2,
              level: 1,
              currentHp: 30,
              maxHp: 30,
            ),
          },
          fleets: [
            Fleet(id: 1, name: 'mock', shipIds: [1, 2]),
          ],
        ),
      );
      await state.initialize();
      final battle = BattleController(
        accountSession: account,
        gameState: () => state.state,
        waitForGameState: () => state.idle,
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
        onFriendlyHpUpdated: state.applyFriendlyBattleHp,
      );
      final settling = Completer<void>();
      final release = Completer<void>();
      final pipeline = GameApiEventPipeline(
        consumers: [account, state, battle],
        settleGameState: () async {
          await state.idle;
          await battle.idle;
          await state.idle;
          if (battle.current?.displayStage == BattleDisplayStage.result &&
              !settling.isCompleted) {
            settling.complete();
            await release.future;
          }
        },
      );
      final capture = GameCaptureController(onAcceptedEvent: pipeline.add);
      final port = _Port();
      await capture.attach(port, enabled: true);
      final alerts = _Alerts();
      addTearDown(() async {
        if (!release.isCompleted) release.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        capture.dispose();
        port.dispose();
        battle.dispose();
        state.dispose();
        account.dispose();
        settings.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BattleResultWarningOverlay(
            accountSession: account,
            gameCaptureController: capture,
            safetySettingsController: settings,
            warningSession: battle.warningSession,
            damageAlertPort: alerts,
            damageControlStateTrusted: () => battle.isDamageControlStateTrusted,
            loadSafetyState: () async {
              await pipeline.dispatchIdle;
              await battle.idle;
              await state.idle;
              return state.state;
            },
            safetyEventAccepted: (event, current) {
              if (!pipeline.wasEventAccepted(event)) return false;
              if (!isPostBattleSafetyEvent(event)) return true;
              final live = battle.current;
              final combat = current.combatState;
              return live != null &&
                  battle.lastError == null &&
                  live.displayStage == BattleDisplayStage.result &&
                  !live.context.practice &&
                  combat.isActive &&
                  live.context.deckId == combat.sortieFleetId &&
                  live.context.mapAreaId == combat.mapArea &&
                  live.context.mapInfoNo == combat.mapInfo &&
                  live.context.node == combat.currentNode;
            },
            child: const SizedBox.expand(),
          ),
        ),
      );
      port.stream.add(
        kcsapiEvent(
          '/kcsapi/api_req_map/start',
          {
            'api_maparea_id': 1,
            'api_mapinfo_no': 1,
            'api_no': 1,
            'api_next': tail == 'terminal' ? 0 : 1,
          },
          requestParams: const {'api_deck_id': '1'},
          sequence: 1,
        ),
      );
      await tester.pumpAndSettle();
      port.stream.add(
        kcsapiEvent('/kcsapi/api_req_sortie/battle', const {
          'api_deck_id': 1,
          'api_f_nowhps': [30, 30],
          'api_f_maxhps': [30, 30],
          'api_ship_ke': [501],
          'api_e_nowhps': [20],
          'api_e_maxhps': [20],
          'api_hougeki1': {
            'api_at_eflag': [1],
            'api_at_list': [0],
            'api_df_list': [
              [1],
            ],
            'api_damage': [
              [25],
            ],
          },
        }, sequence: 2),
      );
      await tester.pumpAndSettle();
      expect(state.state.ships[2]!.currentHp, 5);
      expect(shouldShowAdvanceWarning(state.state), isTrue);
      expect(find.byType(AlertDialog), findsNothing);
      CapturedApiEvent result(int n, String rank) => kcsapiEvent(
        '/kcsapi/api_req_sortie/battleresult',
        {'api_win_rank': rank, 'api_mvp': 1},
        sequence: n,
      );

      final accepted = result(3, 'B');
      port.stream.add(accepted);
      await tester.pump();
      expect(settling.isCompleted, isTrue, reason: battle.lastError);
      final repeat = result(4, tail == 'invalid' ? '?' : 'B');
      if (tail != 'none') port.stream.add(repeat);
      release.complete();
      await tester.pumpAndSettle();
      expect(pipeline.pendingEventCount, 0);
      expect(pipeline.wasEventAccepted(accepted), isTrue);
      if (tail != 'none') {
        expect(capture.latestEvent, same(repeat));
        expect(pipeline.wasEventAccepted(repeat), isFalse);
      }
      expect(battle.records, hasLength(1));
      expect(battle.current?.displayStage, BattleDisplayStage.result);
      expect(shouldShowAdvanceWarning(state.state), isTrue);
      final terminal = tail == 'terminal';
      expect(
        find.byType(AlertDialog),
        terminal ? findsNothing : findsOneWidget,
      );
      expect(alerts.values, hasLength(terminal ? 0 : 1));
    });
  }
}

class _Port implements GameCapturePort {
  final stream = StreamController<CapturedApiEvent>.broadcast(sync: true);

  @override
  Stream<CapturedApiEvent> get events => stream.stream;

  @override
  Future<bool> isSupported() async => true;

  @override
  Future<void> configure({
    required bool enabled,
    required String script,
  }) async {}

  @override
  void dispose() => unawaited(stream.close());
}

class _Alerts implements BattleDamageAlertPort {
  final values = <BattleDamageAlertSeverity>[];

  @override
  Future<void> alert(BattleDamageAlertSeverity severity) async =>
      values.add(severity);
}

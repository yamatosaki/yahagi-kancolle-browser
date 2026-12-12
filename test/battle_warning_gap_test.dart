import 'dart:async';
import 'package:flutter/material.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_damage_alert.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/capture/battle_result_warning_overlay.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_controller.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_port.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/prediction/battle_prediction_executor.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'fixtures/kcsapi_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final scenario in [
    'control',
    'same-gap',
    'new-gap',
    'day-to-night-gap',
    'night-to-day-gap',
    'reordered',
    'partial-result',
  ]) {
    testWidgets('seventh ship battle result warning: $scenario', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final acc = AccountSession(initialMemberId: 11);
      final state = GameStateController(
        accountSession: acc,
        initialState: GameState(
          memberId: 11,
          hasPortData: true,
          hasEquipmentInventory: true,
          ships: {
            for (int i = 1; i <= 7; i++)
              i: OwnedShip(
                id: i,
                masterId: i,
                level: 30,
                currentHp: 30,
                maxHp: 30,
                slotIds: i == 7 && scenario == 'reordered' ? [51] : [],
              ),
          },
          slotItems: const {
            51: OwnedSlotItem(instanceId: 51, masterSlotItemId: 43),
          },
          fleets: const [
            Fleet(id: 3, name: 'strike', shipIds: [1, 2, 3, 4, 5, 6, 7]),
          ],
        ),
      );
      await state.initialize();
      final b = BattleController(
        accountSession: acc,
        gameState: () => state.state,
        waitForGameState: () => state.idle,
        predictionExecutor: const ImmediateBattlePredictionExecutor(),
        onFriendlyHpUpdated: state.applyFriendlyBattleHp,
        onDamageControlConsumed: state.applyDamageControlConsumption,
      );
      final p = GameApiEventPipeline(
        consumers: [acc, state, b],
        settleGameState: () async {
          await state.idle;
          await b.idle;
          await state.idle;
        },
      );

      final safety = await SafetySettingsController.load(
        MemorySafetySettingsStore(),
      );
      await safety.setAdvanceWarningTimings(
        AdvanceWarningTimingSettings.battleOnly,
      );
      final fake = _Port();
      final capture = GameCaptureController(
        onAcceptedEvent: p.add,
        onCaptureInterrupted: () {
          p.invalidateQueuedEvents();
          b.invalidateCaptureContinuity();
        },
      );
      await capture.attach(fake, enabled: true);
      Future<void> finish() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        capture.dispose();
        fake.dispose();
        b.dispose();
        state.dispose();
        acc.dispose();
        safety.dispose();
      }

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BattleResultWarningOverlay(
            accountSession: acc,
            gameCaptureController: capture,
            safetySettingsController: safety,
            warningSession: b.warningSession,
            damageAlertPort: fake,
            damageControlStateTrusted: () => b.isDamageControlStateTrusted,
            loadSafetyState: () async {
              await p.dispatchIdle;
              await b.idle;
              await state.idle;
              return state.state;
            },
            safetyEventAccepted: (event, state) {
              if (!p.wasEventAccepted(event)) return false;
              if (!isPostBattleSafetyEvent(event)) return true;
              return b.matchesPostBattleWarning(event, state);
            },
            child: const SizedBox.expand(),
          ),
        ),
      );
      int seq = 0;
      CapturedApiEvent? previousResult;
      Future<bool> add(String path, Map<String, Object?> data) async {
        final event = kcsapiEvent(
          '/kcsapi/api_req_$path',
          data,
          sequence: ++seq,
          requestParams: const {'api_deck_id': '3'},
          capturedAt: DateTime.utc(2026, 12, 12, 0, 0, seq),
        );
        fake.feed.add(event);
        if (path == 'sortie/battleresult') previousResult ??= event;
        await tester.pumpAndSettle();
        await p.idle;
        return p.wasEventAccepted(event);
      }

      Map<String, Object?> phase(int hit, int enemy) => {
        'api_deck_id': 3,
        'api_f_nowhps': List.filled(7, 30),
        'api_f_maxhps': List.filled(7, 30),
        'api_ship_ke': [enemy],
        'api_e_nowhps': [20],
        'api_e_maxhps': [20],
        'api_hougeki1': {
          'api_at_eflag': [1],
          'api_at_list': [0],
          'api_df_list': [
            [6],
          ],
          'api_damage': [
            [hit],
          ],
        },
      };
      const day = 'sortie/battle',
          night = 'battle_midnight/sp_midnight',
          result = 'sortie/battleresult',
          rank = {'api_win_rank': 'B', 'api_mvp': 1};
      await add('map/start', {
        'api_maparea_id': 1,
        'api_mapinfo_no': 1,
        'api_no': 1,
        'api_next': 1,
      });

      Map<String, Object?> nightPhase(int hit) {
        final packet = phase(hit, 501);
        packet['api_hougeki'] = packet.remove('api_hougeki1');
        return packet;
      }

      if (scenario.endsWith('gap')) {
        final nightFirst = scenario == 'night-to-day-gap';
        final firstPath = nightFirst ? night : day;
        final opening = nightFirst ? nightPhase(0) : phase(0, 501);
        expect(await add(firstPath, opening), isTrue);
        expect(await add(result, rank), isTrue);
        expect(find.byType(AlertDialog), findsNothing);
        fake.loss.add(null);
        await tester.pumpAndSettle();
        expect(b.isDamageControlStateTrusted, isFalse);
        seq++;
        expect(await add(day, {...phase(25, 502), 'api_deck_id': 2}), isFalse);
        expect(await add(firstPath, opening), isFalse);
        expect(await add('battle_midnight/battle', nightPhase(25)), isFalse);
      }
      final nightSecond = scenario == 'day-to-night-gap';
      final attack = nightSecond
          ? nightPhase(25)
          : phase(25, scenario == 'new-gap' ? 502 : 501);
      final phaseAccepted = await add(nightSecond ? night : day, attack);
      bool? duplicate;
      if (scenario == 'reordered') {
        final shelling = attack['api_hougeki1']! as Map<String, Object?>;
        final repeated = Map<String, Object?>.fromEntries(
          attack.entries.toList().reversed,
        );
        repeated['api_hougeki1'] = Map<String, Object?>.fromEntries(
          shelling.entries.toList().reversed,
        );
        duplicate = await add(day, repeated);
      }
      if (scenario == 'partial-result') {
        duplicate = await add(result, {
          'api_get_ship_exp': [-1, 70, 60, 60, 60, 60, 60, 60],
        });
      }
      final resultAccepted = await add(result, rank);
      await tester.pumpAndSettle();
      try {
        expect(phaseAccepted, isTrue);
        expect(resultAccepted, isTrue);
        if (duplicate != null) expect(duplicate, isFalse);
        expect(b.lastError, isNull);
        expect(b.records.first.rank, BattleRank.b);
        expect(state.state.ships[7]!.currentHp, 5);
        if (scenario == 'reordered') {
          expect(state.state.ships[7]!.slotIds, [51]);
        }
        if (scenario.endsWith('gap')) {
          expect(b.current!.context.node, 0);
          expect(b.isDamageControlStateTrusted, isFalse);
          expect(b.isPredictionConfirmed, isFalse);
          expect(
            b.matchesPostBattleWarning(previousResult!, state.state),
            isFalse,
          );
          expect(b.records.length, 2);
        }
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(fake.alerts, 1);
      } finally {
        await finish();
      }
    });
  }
}

class _Port
    implements
        GameCapturePort,
        GameCaptureContinuityPort,
        BattleDamageAlertPort {
  final feed = StreamController<CapturedApiEvent>.broadcast(sync: true);
  final loss = StreamController<void>.broadcast(sync: true);
  int alerts = 0;
  @override
  Stream<CapturedApiEvent> get events => feed.stream;
  @override
  Stream<void> get interruptions => loss.stream;
  @override
  Future<bool> isSupported() async => true;
  @override
  Future<void> configure({
    required bool enabled,
    required String script,
  }) async {}
  @override
  Future<void> alert(BattleDamageAlertSeverity severity) async {
    alerts++;
  }

  @override
  void dispose() {
    unawaited(feed.close());
    unawaited(loss.close());
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/main.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/audio/game_audio_controller.dart';
import 'package:yahagi_kancolle_browser/src/audio/game_audio_store.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_channel.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_store.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_browser_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_toolbar_controller.dart';
import 'package:yahagi_kancolle_browser/src/capture/capture_mode_controller.dart';
import 'package:yahagi_kancolle_browser/src/capture/capture_mode_store.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_controller.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_portrait.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_decoder.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/layout/dashboard_tabs.dart';
import 'package:yahagi_kancolle_browser/src/prototype_status_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/dashboard_display_mode.dart';
import 'package:yahagi_kancolle_browser/src/settings/display_mode_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/display_mode_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/ui_display_size.dart';
import 'package:yahagi_kancolle_browser/src/sortie_experience/sortie_experience_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';

import 'fixtures/kcsapi_fixtures.dart';

const _briefId = 'morale_brief';
const _experienceId = 'sortie_experience';
const _gameSurface = Key('morale-home-game-surface');
const _sameTeamName = '主力测试';

void main() {
  testWidgets(
    'live morale briefing follows sortie experience and uses capture data',
    (tester) async {
      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump();
      }

      SharedPreferences.setMockInitialValues({
        'layout_dashboard_card_order': ['fleet', 'battle', 'pre_sortie'],
        'layout_dashboard_card_collapsed': [_experienceId],
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final disableTimer = GameStateController.disableTimerForTest;
      GameStateController.disableTimerForTest = true;
      addTearDown(() => GameStateController.disableTimerForTest = disableTimer);

      final layout = await LayoutSettingsController.load(
        SharedPreferencesLayoutSettingsStore(),
      );
      await layout.setLocaleCode('zh');
      for (final id in layout.dashboardCardOrder) {
        if (id != 'fleet' && id != _experienceId && id != _briefId) {
          await layout.toggleDashboardCardHidden(id);
        }
      }
      final session = AccountSession();
      final state = GameStateController(accountSession: session);
      final experience = SortieExperienceController(
        accountSession: session,
        gameState: () => state.state,
      );
      final display = await DisplayModeController.load(
        MemoryDisplayModeStore(),
      );
      final network = NetworkSettingsController(
        store: SharedPreferencesNetworkSettingsStore(),
      );
      final bypass = GadgetBypassController(
        store: SharedPreferencesGadgetBypassStore(),
        port: MethodChannelGadgetBypassPort(),
      );
      final safety = await SafetySettingsController.load(
        MemorySafetySettingsStore(),
      );
      final status = PrototypeStatusController();
      final browser = GameBrowserController();
      final captureMode = await CaptureModeController.load(
        SharedPreferencesCaptureModeStore(),
      );
      final audio = await GameAudioController.load(
        SharedPreferencesGameAudioStore(),
      );
      final toolbar = GameToolbarController();
      final battle = BattleController(
        accountSession: session,
        gameState: () => state.state,
      );
      var now = DateTime.now().toUtc();
      final morale = MoraleLookupController(
        accountSession: session,
        stateProvider: () => state.state,
        waitForGameState: () => state.idle,
        appliedPath: () => state.lastUpdatedPath,
        clock: () => now,
        onRecovery: (_) {},
        onClearTeam: (_) {},
      );
      final pipeline = GameApiEventPipeline(
        consumers: [session, state, morale],
        settleGameState: () async {
          await state.idle;
          await morale.idle;
        },
        decodeEnvelope: (body) async => GameApiDecoder.decodeEnvelope(body),
      );
      final capture = GameCaptureController(onAcceptedEvent: pipeline.add);
      addTearDown(() {
        for (final notifier in <ChangeNotifier>[
          capture,
          toolbar,
          audio,
          captureMode,
          browser,
          status,
          safety,
          bypass,
          network,
          display,
          layout,
          battle,
          morale,
          experience,
          state,
          session,
        ]) {
          notifier.dispose();
        }
      });
      var sequence = 0;
      Future<void> publish(String path, Object? data) async {
        pipeline.add(
          kcsapiEvent(path, data, capturedAt: now, sequence: ++sequence),
        );
        await pipeline.dispatchIdle;
      }

      final basePort = (GameApiDecoder.decodeEventData(portEvent) as Map)
          .cast<String, Object?>();
      final ships = (basePort['api_ship'] as List).cast<Map>();
      Future<void> port(int condition) => publish(portEvent.path, {
        ...basePort,
        'api_basic': {'api_member_id': 9604, 'api_level': 120},
        'api_ship': [
          ships[0],
          {...ships[1], 'api_cond': condition},
          {...ships[1], 'api_id': 9003, 'api_cond': 49},
        ],
        'api_deck_port': [
          {
            'api_id': 1,
            'api_name': _sameTeamName,
            'api_ship': [9001, 9002, -1],
            'api_mission': [0, 0, 0, 0],
          },
          {
            'api_id': 2,
            'api_name': '远征测试',
            'api_ship': [9003, -1],
            'api_mission': [
              1,
              5,
              now.add(const Duration(minutes: 30)).millisecondsSinceEpoch,
              0,
            ],
          },
        ],
      });
      await publish(
        start2Event.path,
        GameApiDecoder.decodeEventData(start2Event),
      );
      await port(43);
      await publish('/kcsapi/api_get_member/preset_deck', {
        'api_max_num': 5,
        'api_deck': {
          '1': {
            'api_preset_no': 1,
            'api_name': _sameTeamName,
            'api_name_id': '',
            'api_ship': [9002, 9001, -1],
          },
        },
      });
      for (final team in morale.teams) {
        morale.setTracked(team.id, true);
      }
      await tester.pumpWidget(
        YahagiApp(
          layoutSettingsController: layout,
          displayModeController: display,
          networkSettingsController: network,
          gadgetBypassController: bypass,
          safetySettingsController: safety,
          controller: status,
          browserController: browser,
          captureModeController: captureMode,
          gameCaptureController: capture,
          gameStateController: state,
          battleController: battle,
          sortieExperienceController: experience,
          audioController: audio,
          toolbarController: toolbar,
          moraleLookupController: morale,
          gameSurface: const ColoredBox(key: _gameSurface, color: Colors.black),
        ),
      );
      await settle();

      final brief = find.byKey(const ValueKey(_briefId));
      Finder inBrief(String text) =>
          find.descendant(of: brief, matching: find.text(text));
      Finder portraits() =>
          find.descendant(of: brief, matching: find.byType(ShipPortrait));
      expect(find.byKey(_gameSurface), findsOneWidget);
      expect(inBrief('士气简报'), findsOneWidget);
      final experienceCard = find.byKey(const ValueKey(_experienceId));
      expect(experienceCard, findsOneWidget);
      expect(
        tester.getTopLeft(brief).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(experienceCard).dy),
      );
      expect(portraits(), findsNothing);
      final gameBounds = tester.getRect(find.byKey(_gameSurface));

      await tester.tap(find.byKey(const Key('morale-brief-collapse')));
      await settle();
      expect(inBrief(_sameTeamName), findsOneWidget);
      expect(inBrief('远征中'), findsOneWidget);
      expect(inBrief('06:00'), findsOneWidget);
      expect(portraits(), findsNWidgets(2));
      expect(tester.getRect(find.byKey(_gameSurface)), gameBounds);

      await tester.tap(inBrief('编成记录'));
      await settle();
      expect(inBrief(_sameTeamName), findsOneWidget);
      expect(tester.widget<ShipPortrait>(portraits()).ship?.id, 102);
      now = now.add(const Duration(minutes: 6));
      await tester.pump(const Duration(seconds: 1));
      expect(inBrief('已恢复'), findsOneWidget);
      await port(40);
      await settle();
      expect(inBrief('09:00'), findsOneWidget);

      final settings = find.byKey(
        const Key('module-display-settings-$_briefId'),
      );
      Future<void> openDisplaySettings() async {
        final heading = inBrief('士气简报');
        await tester.ensureVisible(heading);
        await tester.longPress(heading);
        await settle();
        await tester.tap(
          find.byKey(const Key('morale-brief-display-settings')),
        );
        await settle();
        expect(settings, findsOneWidget);
      }

      Future<void> closeDisplaySettings() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settle();
        await tester.tap(find.byKey(const Key('dashboard-edit-done')));
        await settle();
        final presets = inBrief('编成记录');
        await tester.ensureVisible(presets);
        await tester.tap(presets);
        await settle();
      }

      Finder field(String name) => find.byKey(Key('$_briefId-display-$name'));
      final rowFields = {
        'portrait': '舰娘头像',
        'fleet': '舰队名字',
        'minimum-condition': '最低士气',
        'recovery-countdown': '恢复倒计时',
      };
      await openDisplaySettings();
      expect(
        find.descendant(of: settings, matching: find.text('显示内容')),
        findsOneWidget,
      );
      for (final entry in rowFields.entries) {
        final chip = tester.widget<FilterChip>(field(entry.key));
        expect((chip.label as Text).data, entry.value);
        expect(chip.selected, isTrue);
      }
      for (final name in ['portrait', 'fleet', 'minimum-condition']) {
        await tester.tap(field(name));
        await settle();
        expect(tester.widget<FilterChip>(field(name)).selected, isFalse);
      }
      await closeDisplaySettings();
      expect(portraits(), findsNothing);
      expect(inBrief(_sameTeamName), findsNothing);
      expect(inBrief('40'), findsNothing);
      expect(inBrief('09:00'), findsOneWidget);

      final reopenedPreferences = await LayoutSettingsController.load(
        SharedPreferencesLayoutSettingsStore(),
      );
      expect(reopenedPreferences.moduleDisplayFields(_briefId), {
        'recovery-countdown',
      });
      reopenedPreferences.dispose();

      await openDisplaySettings();
      await tester.tap(field('recovery-countdown'));
      await settle();
      expect(layout.moduleDisplayFields(_briefId), isEmpty);
      await closeDisplaySettings();
      expect(inBrief('09:00'), findsNothing);

      await openDisplaySettings();
      await tester.tap(find.byKey(const Key('$_briefId-display-reset')));
      await settle();
      for (final name in rowFields.keys) {
        expect(tester.widget<FilterChip>(field(name)).selected, isTrue);
      }
      await closeDisplaySettings();
      expect(portraits(), findsOneWidget);
      expect(inBrief(_sameTeamName), findsOneWidget);
      expect(inBrief('40'), findsOneWidget);
      expect(inBrief('09:00'), findsOneWidget);

      final presetId = 'preset:${state.state.fleetPresets!.single.trackingId}';
      final lookup = find.byKey(const Key('morale-lookup-page'));
      void expectDetailTeam(String id, {required int firstShip}) {
        expect(lookup, findsOneWidget);
        final toolTab = find.byKey(const Key('toolbox-tab-moraleLookup'));
        expect(
          find.descendant(of: toolTab, matching: find.text('士气速查')),
          findsOneWidget,
        );
        final selected = find
            .ancestor(
              of: find.byKey(Key('morale-team-$id')),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.selected != null,
              ),
            )
            .first;
        expect(tester.widget<Semantics>(selected).properties.selected, isTrue);
        final first = find
            .descendant(of: lookup, matching: find.byType(ShipPortrait))
            .first;
        final expectedPortrait = find.descendant(
          of: find.byKey(Key('morale-ship-row-$firstShip')),
          matching: find.byType(ShipPortrait),
        );
        expect(tester.widget(first), same(tester.widget(expectedPortrait)));
      }

      Future<void> openFromHome(String id, {required int firstShip}) async {
        final row = find.byKey(Key('morale-brief-row-$id'));
        await tester.ensureVisible(row);
        await tester.tap(row);
        await settle();
        expectDetailTeam(id, firstShip: firstShip);
      }

      Future<void> browseTo(String workspace) async {
        final item = find.byKey(Key('workspace-nav-$workspace'));
        await tester.ensureVisible(item);
        await tester.tap(item);
        await settle();
      }

      await tester.ensureVisible(inBrief('编成记录'));
      await tester.tap(inBrief('编成记录'));
      await settle();
      await openFromHome(presetId, firstShip: 9002);
      expect(find.byKey(const Key('morale-team-fleet:1')), findsNothing);
      await tester.tap(find.byKey(const Key('morale-group-fleets')));
      await settle();
      await tester.tap(find.byKey(const Key('morale-team-fleet:2')));
      await settle();
      expectDetailTeam('fleet:2', firstShip: 9003);

      await browseTo('game');
      expect(lookup, findsNothing);
      await browseTo('tools');
      expectDetailTeam('fleet:2', firstShip: 9003);
      await browseTo('game');
      await openFromHome(presetId, firstShip: 9002);
      await browseTo('game');
      await tester.ensureVisible(inBrief('当前舰队'));
      await tester.tap(inBrief('当前舰队'));
      await settle();
      await openFromHome('fleet:1', firstShip: 9001);
      expect(find.byKey(Key('morale-team-$presetId')), findsNothing);
      final trackSwitch = find.byKey(const Key('morale-track-switch'));
      await tester.tap(trackSwitch);
      await settle();
      expectDetailTeam('fleet:1', firstShip: 9001);
      await browseTo('game');
      final firstBriefRow = find.byKey(const Key('morale-brief-row-fleet:1'));
      expect(firstBriefRow, findsNothing);
      expect(find.byKey(const Key('morale-brief-row-fleet:2')), findsOneWidget);
      await browseTo('tools');
      expectDetailTeam('fleet:1', firstShip: 9001);
      await tester.tap(trackSwitch);
      await settle();
      await browseTo('game');
      expect(firstBriefRow, findsOneWidget);
      expect(lookup, findsNothing);
      expect(tester.getRect(find.byKey(_gameSurface)), gameBounds);

      for (final (mode, size) in [
        (UiDisplaySize.compact, const Size(844, 390)),
        (UiDisplaySize.minimal, const Size(390, 844)),
      ]) {
        tester.view.physicalSize = size;
        await layout.setUiDisplaySize(mode);
        await settle();
        expect(inBrief('士气简报'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await layout.setDashboardDisplayMode(DashboardDisplayMode.tabs);
      await settle();
      final tabs = tester.widget<DashboardTabs>(find.byType(DashboardTabs));
      expect(tabs.tabs.map((tab) => tab.id), [
        'fleet',
        _experienceId,
        _briefId,
      ]);
      final tab = find.byKey(const ValueKey('dashboard-tab-$_briefId'));
      expect(tab, findsOneWidget);
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      await settle();
      expect(portraits(), findsWidgets);

      tester.view.physicalSize = const Size(820, 1000);
      await layout.setHdEnabled(true);
      await settle();
      final hdCard = find.byKey(const ValueKey('hd-portrait-cell-$_briefId'));
      expect(hdCard, findsOneWidget);
      expect(
        find.descendant(of: hdCard, matching: inBrief('士气简报')),
        findsOneWidget,
      );
      expect(tab, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      morale.interruptCaptureContinuity();
    },
  );
}

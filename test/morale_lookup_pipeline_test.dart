import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_store.dart';
import 'package:yahagi_kancolle_browser/src/notice/game_info_notice_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_completion_drawer.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/top_notice_kind.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_page.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'cached presets display projections until live data unlocks shared notices',
    (tester) async {
      const cachedFishing = 'cached-fishing';
      const cachedEscort = 'cached-escort';
      const watched = 'preset:$cachedFishing';
      SharedPreferences.setMockInitialValues({
        'account.701.moraleLookup.rules.v1': jsonEncode({
          watched: {'tracked': true, 'threshold': 49},
        }),
      });
      final store = GameStateStore();
      store.save(
        const GameState(
          memberId: 701,
          hasLiveFleetPresets: true,
          fleetPresetCapacity: 17,
          fleetPresets: [
            FleetPreset(
              slot: 2,
              name: '捞鱼',
              shipIds: [901],
              trackingId: cachedFishing,
            ),
            FleetPreset(
              slot: 8,
              name: '护卫',
              shipIds: [901],
              trackingId: cachedEscort,
            ),
          ],
        ),
      );
      await store.flush();
      final session = AccountSession();
      final state = GameStateController(
        accountSession: session,
        gameStateStore: store,
      );
      final layout = await LayoutSettingsController.load(
        SharedPreferencesLayoutSettingsStore(),
      );
      await layout.setLocaleCode('zh');
      final header = TopNoticeController();
      final notice = GameInfoNoticeController(
        stateProvider: () => state.state,
        layoutSettingsController: layout,
        topNoticeController: header,
        accountSession: session,
      );
      var clock = DateTime.utc(2026, 12, 10, 18);
      var sequence = 0;
      late final GameApiEventPipeline pipeline;
      final morale = MoraleLookupController(
        accountSession: session,
        stateProvider: () => state.state,
        waitForGameState: () => state.idle,
        appliedPath: () => state.lastUpdatedPath,
        waitForQueuedCapture: () async {
          while (pipeline.pendingEventCount > 0) {
            await pipeline.dispatchIdle;
          }
        },
        hasLaterCapture: () => pipeline.pendingEventCount > 1,
        preferences: await SharedPreferences.getInstance(),
        clock: () => clock,
        onRecovery: (event) => notice.postMoraleRecovery(
          fleetName: event.name,
          minimumCondition: event.minimumCondition,
          estimated: event.estimated,
          watchId: event.teamId,
        ),
        onClearTeam: notice.clearMoraleRecoveryFor,
        onClearAll: notice.clearMoraleRecovery,
      );
      pipeline = GameApiEventPipeline(
        consumers: [session, state, notice, morale],
        settleGameState: () async {
          await state.idle;
          await morale.idle;
        },
      );
      addTearDown(() {
        morale.dispose();
        notice.dispose();
        header.dispose();
        layout.dispose();
        state.dispose();
        session.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuestCompletionDrawerHost(
              controller: header,
              child: const QuestCompletionHeaderSlot(
                toolbarVisible: true,
                child: Text('toolbar'),
              ),
            ),
          ),
        ),
      );

      Future<void> renderHeader() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
      }

      Future<void> dispatch(
        String path,
        Object data, {
        Map<String, Object?> request = const {},
      }) async {
        pipeline.add(
          kcsapiEvent(
            path,
            data,
            capturedAt: clock,
            sequence: ++sequence,
            requestParams: request,
          ),
        );
        await pipeline.dispatchIdle;
      }

      Map<String, Object?> portData(int first, int second) => {
        'api_basic': {'api_member_id': 701, 'api_level': 120},
        'api_ship': [
          {'api_id': 901, 'api_ship_id': 101, 'api_lv': 53, 'api_cond': first},
          {'api_id': 902, 'api_ship_id': 101, 'api_lv': 79, 'api_cond': second},
        ],
        'api_deck_port': [
          {
            'api_id': 1,
            'api_name': '現場',
            'api_ship': [902, -1],
            'api_mission': [0, 0, 0, 0],
          },
        ],
      };
      Future<void> port(int first, int second) =>
          dispatch('/kcsapi/api_port/port', portData(first, second));
      Map<String, Object?> preset(int slot, String name, int ship) => {
        'api_preset_no': slot,
        'api_name': name,
        'api_name_id': '',
        'api_ship': [ship, -1],
      };

      await dispatch('/kcsapi/api_get_member/basic', {'api_member_id': 701});
      expect(state.state.hasLiveFleetPresets, isFalse);
      expect(state.state.fleetPresets?.map((record) => record.trackingId), [
        cachedFishing,
        cachedEscort,
      ]);

      await port(43, 49);
      expect(state.state.hasLiveFleetPresets, isFalse);
      expect(morale.presetsLoaded, isFalse);
      MoraleLookupTeamView fishing() =>
          morale.teams.singleWhere((team) => team.id == watched);
      expect(fishing().tracked, isTrue);
      expect(fishing().threshold, 49);
      expect(fishing().minimumMorale, 43);
      expect(fishing().remaining, const Duration(minutes: 6));
      expect(
        morale.teams.singleWhere((team) => team.name == '护卫').ships.single.id,
        901,
      );

      final estimatedPresetText = find.text('捞鱼 · 最低士气预计已达 49');
      clock = clock.add(const Duration(minutes: 6));
      morale.refresh();
      expect(fishing().remaining, Duration.zero);
      expect(header.current, isNull);
      await renderHeader();
      expect(estimatedPresetText, findsNothing);

      await dispatch('/kcsapi/api_get_member/preset_deck', {
        'api_max_num': 17,
        'api_deck': {'2': preset(2, '捞鱼', 901), '8': preset(8, '护卫', 902)},
      });
      expect(morale.presetsLoaded, isTrue);
      expect(morale.teams.map((team) => team.name), ['捞鱼', '护卫', '現場']);
      final liveEscort = morale.teams.singleWhere((team) => team.name == '护卫');
      expect(liveEscort.ships.single.id, 902);
      expect(liveEscort.id, isNot('preset:$cachedEscort'));
      expect(fishing().remaining, Duration.zero);
      await port(49, 49);
      expect(header.current, isNull);
      await renderHeader();
      expect(estimatedPresetText, findsNothing);

      await port(43, 49);
      await dispatch(
        '/kcsapi/api_req_hensei/preset_order_change',
        {},
        request: {'api_preset_from': '2', 'api_preset_to': '12'},
      );
      expect(
        morale.teams.singleWhere((team) => team.id == watched).tracked,
        isTrue,
      );

      clock = clock.add(const Duration(minutes: 3));
      morale.refresh();
      expect(header.current, isNull);
      await renderHeader();
      expect(estimatedPresetText, findsNothing);
      clock = clock.add(const Duration(minutes: 3));
      morale.refresh();
      expect(header.current?.tone, TopNoticeTone.moraleRecovery);
      expect(header.current?.message, contains('预计'));
      await renderHeader();
      expect(estimatedPresetText, findsOneWidget);
      final estimatedNotice = header.current?.id;
      await port(49, 49);
      expect(header.current?.id, estimatedNotice);
      await renderHeader();
      expect(estimatedPresetText, findsOneWidget);

      await dispatch(
        '/kcsapi/api_req_hensei/preset_register',
        preset(12, '捞鱼改', 902),
      );
      final updated = morale.teams.singleWhere((team) => team.id == watched);
      expect(updated.tracked, isTrue);
      expect(updated.ships.single.id, 902);
      expect(updated.minimumMorale, 49);
      expect(header.current, isNull);

      await dispatch(
        '/kcsapi/api_req_hensei/preset_delete',
        {},
        request: {'api_preset_no': '12'},
      );
      expect(morale.teams.any((team) => team.id == watched), isFalse);
      await dispatch(
        '/kcsapi/api_req_hensei/preset_register',
        preset(12, '新队', 901),
      );
      expect(
        morale.teams.singleWhere((team) => team.name == '新队').tracked,
        isFalse,
      );

      // A fresh port snapshot was already queued when the estimate became due.
      // A preceding deck-only response must not publish the stale estimate.
      await port(46, 43);
      const currentFleet = 'fleet:1';
      morale.setTracked(currentFleet, true);
      clock = clock.add(const Duration(minutes: 6));
      pipeline.add(
        kcsapiEvent(
          '/kcsapi/api_get_member/deck',
          portData(46, 43)['api_deck_port'],
          capturedAt: clock,
          sequence: ++sequence,
        ),
      );
      pipeline.add(
        kcsapiEvent(
          '/kcsapi/api_port/port',
          portData(46, 40),
          capturedAt: clock,
          sequence: ++sequence,
        ),
      );
      await pipeline.dispatchIdle;
      await tester.pump();
      expect(header.current, isNull);
      expect(
        morale.teams.singleWhere((team) => team.id == currentFleet).remaining,
        const Duration(minutes: 9),
      );

      // The envelope claims success, but the reducer cannot use this port.
      // It arrived by the previous deadline, so do not publish the old estimate.
      clock = clock.add(const Duration(minutes: 9));
      await dispatch('/kcsapi/api_port/port', const []);
      expect(state.lastError, contains('GameApiParseException'));
      expect(header.current, isNull);
      final unobserved = morale.teams.singleWhere(
        (team) => team.id == currentFleet,
      );
      expect(unobserved.minimumMorale, isNull);
      expect(unobserved.remaining, isNull);
      await port(46, 40);

      final expeditionDeck = {
        'api_id': 1,
        'api_name': '現場',
        'api_ship': [902, -1],
        'api_mission': [
          1,
          5,
          clock.add(const Duration(minutes: 30)).millisecondsSinceEpoch,
          0,
        ],
      };
      await dispatch('/kcsapi/api_port/port', {
        ...portData(46, 40),
        'api_deck_port': [expeditionDeck],
      });
      for (final brokenDeck in <Object>[
        const <String, Object>{},
        const [],
        [
          {...expeditionDeck}..remove('api_mission'),
        ],
        [
          {...expeditionDeck, 'api_mission': []},
        ],
        [
          {...expeditionDeck, 'api_ship': []},
        ],
      ]) {
        clock = clock.add(const Duration(seconds: 1));
        await dispatch('/kcsapi/api_port/port', {
          ...portData(49, 49),
          'api_deck_port': brokenDeck,
        });
        expect(state.lastError, contains('GameApiParseException'));
        expect(state.state.fleets.single.mission.state, 1);
        final away = morale.teams.singleWhere(
          (team) => team.id == currentFleet,
        );
        expect(away.activity, MoraleLookupActivity.expedition);
        expect(away.minimumMorale, isNull);
        expect(away.remaining, isNull);
        expect(header.current, isNull);
      }
      await port(46, 40);
      expect(state.state.fleets.single.mission.state, 0);
      expect(
        morale.teams
            .singleWhere((team) => team.id == currentFleet)
            .minimumMorale,
        40,
      );

      await layout.setTopNoticeKindEnabled(TopNoticeKind.moraleRecovery, false);
      await port(46, 49);
      expect(header.current, isNull);
      final estimatedFleetText = find.text('現場 · 最低士气预计已达 49');
      final confirmedFleetText = find.text('現場 · 最低士气已达 49');
      await renderHeader();
      expect(estimatedPresetText, findsNothing);
      expect(estimatedFleetText, findsNothing);
      expect(confirmedFleetText, findsNothing);
      await layout.setTopNoticeKindEnabled(TopNoticeKind.moraleRecovery, true);
      await port(46, 49);
      expect(header.current, isNull);
      await renderHeader();
      expect(estimatedFleetText, findsNothing);
      expect(confirmedFleetText, findsNothing);

      await port(46, 46);
      clock = clock.add(const Duration(minutes: 3));
      morale.refresh();
      expect(header.current?.tone, TopNoticeTone.moraleRecovery);
      await renderHeader();
      expect(estimatedFleetText, findsOneWidget);
      session.reset();
      expect(morale.teams, isEmpty);
      await store.flush();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

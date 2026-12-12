import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/fleet/expedition_summary_card.dart';
import 'package:yahagi_kancolle_browser/src/fleet/fleet_information_center.dart';
import 'package:yahagi_kancolle_browser/src/fleet/morale_recovery_timer_controller.dart';
import 'package:yahagi_kancolle_browser/src/fleet/operation_status_views.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_portrait.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_status_style.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/layout/ui_scale.dart';
import 'package:yahagi_kancolle_browser/src/notification/notification_timer_anchor_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/battle_status_effect_settings.dart';

import 'fixtures/kcsapi_fixtures.dart';

void main() {
  testWidgets(
    'English fleet details fit narrow panels and preserve equipment names',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(portEvent)
        ..accept(slotItemEvent);
      await controller.idle;

      for (final size in [const Size(1180, 720), const Size(590, 700)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(size),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FleetInformationCenter(controller: controller),
            ),
          ),
        );
        await tester.pump();
        final detailsScrollable = find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Firing range'),
          180,
          scrollable: detailsScrollable,
        );
        expect(find.text('Firing range'), findsOneWidget);
        expect(find.text('Very long'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Ship details at $size');

        final detailsPosition = tester
            .state<ScrollableState>(detailsScrollable)
            .position;
        detailsPosition.jumpTo(detailsPosition.maxScrollExtent);
        await tester.pump();
        expect(find.text('Active'), findsWidgets);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Mechanism details at $size',
        );

        await tester.tap(find.byKey(const Key('fleet-equipment-row-9001-0')));
        await tester.pump();
        final equipmentName = tester.widget<Text>(
          find.byKey(const Key('fleet-detail-equipment-name-9001-0')),
        );
        expect(equipmentName.data, '12.7cm 连装炮');
        expect(
          tester.takeException(),
          isNull,
          reason: 'Equipment details at $size',
        );
      }
    },
  );

  for (final firstSlot in [-1, 9999, 7001]) {
    testWidgets(
      'aircraft count follows the original slot after item $firstSlot',
      (tester) async {
        final port =
            (jsonDecode(portEvent.responseBody) as Map)['api_data'] as Map;
        final ship = (port['api_ship'] as List).first as Map;
        ship
          ..['api_slot'] = [firstSlot, 7002, 7004]
          ..['api_onslot'] = [0, 18, 0];
        final controller = GameStateController();
        addTearDown(controller.dispose);
        controller
          ..accept(start2Event)
          ..accept(kcsapiEvent('/kcsapi/api_port/port', port))
          ..accept(slotItemEvent);
        await controller.idle;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FleetInformationCenter(controller: controller),
            ),
          ),
        );

        final index = firstSlot == 7001 ? 1 : 0;
        final row = find.byKey(Key('fleet-equipment-row-9001-$index'));
        await tester.tap(row);
        await tester.pump();
        final details = find
            .ancestor(
              of: find.byKey(Key('fleet-detail-equipment-name-9001-$index')),
              matching: find.byType(Row),
            )
            .first;
        for (final scope in [row, details]) {
          expect(
            find.descendant(of: scope, matching: find.text('18')),
            findsOneWidget,
          );
        }
      },
    );
  }

  testWidgets('marks only expansion-slot equipment after its name', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final port =
        jsonDecode(
              jsonEncode(
                (jsonDecode(portEvent.responseBody) as Map)['api_data'],
              ),
            )
            as Map<String, dynamic>;
    final firstShip = (port['api_ship'] as List).first as Map<String, dynamic>;
    firstShip
      ..['api_slot'] = <int>[7001, 9999, 7002]
      ..['api_slot_ex'] = 7004;
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(kcsapiEvent('/kcsapi/api_port/port', port))
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final expansion = find.byKey(const Key('fleet-equipment-expansion-9001-2'));
    final name = find.byKey(const Key('fleet-equipment-name-9001-2'));
    expect(expansion, findsOneWidget);
    expect(
      find.descendant(of: expansion, matching: find.text('增设')),
      findsOneWidget,
    );
    expect(
      tester.getRect(expansion).left,
      greaterThan(tester.getRect(name).right),
    );
    expect(
      find.byKey(const Key('fleet-equipment-expansion-9001-0')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('fleet-equipment-expansion-9001-1')),
      findsNothing,
    );
  });

  testWidgets(
    'fleet aircraft rank follows received equipment inventory updates',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(590, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(portEvent)
        ..accept(slotItemEvent);
      await controller.idle;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      );
      final rank = find.byKey(const Key('fleet-equipment-proficiency-9001-1'));
      String asset() =>
          (tester.widget<Image>(rank).image as AssetImage).assetName;
      expect(asset(), 'assets/images/airplane/alv6.png');

      void receiveRank(int level) {
        final items =
            (jsonDecode(slotItemEvent.responseBody) as Map)['api_data'] as List;
        controller.accept(
          kcsapiEvent('/kcsapi/api_get_member/slot_item', [
            for (final item in items)
              if ((item as Map)['api_id'] == 7002)
                {...Map<String, Object?>.from(item), 'api_alv': level}
              else
                item,
          ]),
        );
      }

      receiveRank(7);
      await controller.idle;
      await tester.pump();
      expect(asset(), 'assets/images/airplane/alv7.png');
      receiveRank(0);
      await controller.idle;
      await tester.pump();
      expect(rank, findsNothing);
    },
  );

  testWidgets(
    'changing accounts clears ship and equipment selection despite reused instance IDs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = GameStateController();
      addTearDown(controller.dispose);
      final port =
          (jsonDecode(portEvent.responseBody) as Map)['api_data'] as Map;
      void selectAccount(int memberId) {
        controller.accept(
          kcsapiEvent('/kcsapi/api_port/port', <String, Object?>{
            ...Map<String, Object?>.from(port),
            'api_basic': <String, Object?>{
              ...Map<String, Object?>.from(port['api_basic'] as Map),
              'api_member_id': memberId,
            },
          }),
        );
        controller.accept(slotItemEvent);
      }

      controller.accept(start2Event);
      selectAccount(1001);
      await controller.idle;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      );
      await tester.tap(find.byKey(const Key('fleet-roster-ship-9002')));
      await tester.pump();
      expect(find.byKey(const Key('fleet-focus-ship-9002')), findsOneWidget);
      selectAccount(2002);
      await controller.idle;
      await tester.pump();
      expect(find.byKey(const Key('fleet-focus-ship-9001')), findsOneWidget);
      await tester.tap(find.byKey(const Key('fleet-equipment-row-9001-0')));
      await tester.pump();
      expect(
        find.byKey(const Key('fleet-detail-equipment-icon-9001-0')),
        findsOneWidget,
      );
      selectAccount(1001);
      await controller.idle;
      await tester.pump();
      expect(
        find.byKey(const Key('fleet-detail-equipment-icon-9001-0')),
        findsNothing,
      );
    },
  );

  testWidgets('fleet center fatigue metric is clickable in countdown mode', (
    tester,
  ) async {
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;
    final now = DateTime.utc(2026, 8, 23, 12);
    final fleet = controller.state.fleets.first;
    final timerController = MoraleRecoveryTimerController(
      initialAnchors: {
        fleet.id: MoraleNotificationTimerAnchor(
          fleetSignature: NotificationTimerSignature.morale(fleet),
          observedAt: now,
          observedCondition: 32,
          targetAt: now.add(const Duration(minutes: 8, seconds: 42)),
        ),
      },
    );
    addTearDown(timerController.dispose);
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FleetInformationCenter(
            controller: controller,
            moraleRecoveryTimerController: timerController,
            moraleMetricMode: FleetMoraleMetricMode.recoveryCountdown,
            onToggleMoraleMetricMode: () => taps++,
            clock: () => now,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('恢复倒计时'), findsOneWidget);
    expect(find.text('08:42'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fleet-morale-metric')));
    expect(taps, 1);
  });

  testWidgets('transport shows paired S ranks and the combined breakdown', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 770);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final port = (jsonDecode(portEvent.responseBody) as Map)['api_data'] as Map;
    port['api_combined_flag'] = 3;
    final fleets = port['api_deck_port'] as List;
    (fleets.first as Map)['api_ship'] = <int>[9001, -1, -1, -1, -1, -1];
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(kcsapiEvent('/kcsapi/api_port/port', port))
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FleetInformationCenter(
            controller: controller,
            moraleSparkleMode: MoraleSparkleMode.off,
          ),
        ),
      ),
    );
    final transport = find.byKey(const Key('fleet-transport-metric'));
    expect(
      find.descendant(of: transport, matching: find.text('7（4）')),
      findsOneWidget,
    );
    final los = find.byKey(const Key('fleet-los-metric'));
    final fatigue = find.byKey(const Key('fleet-morale-metric'));
    expect(
      tester.getTopLeft(transport).dx,
      greaterThan(tester.getTopLeft(los).dx),
    );
    expect(
      tester.getTopLeft(transport).dx,
      lessThan(tester.getTopLeft(fatigue).dx),
    );
    expect(find.text('S：7（A：4）'), findsNothing);

    await tester.tap(transport);
    await tester.pump();
    final popup = find.byKey(const Key('fleet-transport-details-popover'));
    expect(
      find.descendant(of: popup, matching: find.text('第一舰队')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: popup, matching: find.text('第二舰队')),
      findsNWidgets(2),
    );
    expect(find.text('5 TP'), findsOneWidget);
    expect(find.text('2 TP'), findsOneWidget);
    expect(find.text('S：7（A：4）'), findsOneWidget);
    expect(find.text('S：4（A：2）'), findsOneWidget);
    expect(find.text('普通运输'), findsOneWidget);
    expect(find.text('战车运输'), findsOneWidget);
    expect(find.textContaining('2026 夏'), findsNothing);
    await tester.tap(find.byKey(const Key('fleet-transport-details-close')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('fleet-button-2')));
    await tester.pump();
    expect(
      find.descendant(of: transport, matching: find.text('7（4）')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders the approved compact three-column fleet workspace', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    final roster = find.byKey(const Key('fleet-roster-panel'));
    final focus = find.byKey(const Key('fleet-focus-panel'));
    final detail = find.byKey(const Key('fleet-detail-panel'));
    expect(roster, findsOneWidget);
    expect(focus, findsOneWidget);
    expect(detail, findsOneWidget);
    expect(tester.getTopLeft(roster).dx, lessThan(tester.getTopLeft(focus).dx));
    expect(tester.getTopLeft(focus).dx, lessThan(tester.getTopLeft(detail).dx));

    final rosterShip = find.byKey(const Key('fleet-roster-ship-9001'));
    expect(rosterShip, findsOneWidget);
    final rosterRect = tester.getRect(rosterShip);
    final portraitRect = tester.getRect(
      find.byKey(const Key('fleet-roster-portrait-9001')),
    );
    expect(portraitRect.left - rosterRect.left, closeTo(0, 0.1));
    expect(portraitRect.top - rosterRect.top, closeTo(0, 0.1));

    final focusShip = find.byKey(const Key('fleet-focus-ship-9001'));
    expect(focusShip, findsOneWidget);
    expect(tester.getSize(focusShip).height, lessThanOrEqualTo(72));
    final statusWidths = <double>[
      tester.getSize(find.byKey(const Key('fleet-focus-hp-track-9001'))).width,
      tester
          .getSize(find.byKey(const Key('fleet-focus-fuel-track-9001')))
          .width,
      tester
          .getSize(find.byKey(const Key('fleet-focus-ammo-track-9001')))
          .width,
    ];
    expect(statusWidths.toSet(), hasLength(1));

    expect(find.byKey(const Key('fleet-equipment-list')), findsOneWidget);
    final speedBadge = find.byKey(const Key('fleet-focus-speed-9001'));
    expect(speedBadge, findsOneWidget);
    final speedText = find.descendant(
      of: speedBadge,
      matching: find.text('高速+'),
    );
    expect(speedText, findsOneWidget);
    expect(
      tester.widget<Text>(speedText).style?.color,
      const Color(0xff7ed8cf),
    );
    final speedContainer = find.descendant(
      of: speedBadge,
      matching: find.byType(Container),
    );
    final speedDecoration = tester.widget<Container>(speedContainer).decoration;
    expect(speedDecoration, isA<BoxDecoration>());
    expect(
      (speedDecoration! as BoxDecoration).border,
      Border.all(color: const Color(0xff7ed8cf).withValues(alpha: 0.42)),
    );
    expect(find.text('超长'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNothing);
    expect(find.textContaining('更新于'), findsNothing);
  });

  testWidgets('ship3 equipment speed refresh updates the fleet label', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    final fleetSpeed = find.byKey(const Key('fleet-speed-metric'));
    expect(
      find.descendant(of: fleetSpeed, matching: find.text('高速')),
      findsOneWidget,
    );

    final previous = controller.state.ships[9002]!;
    controller.accept(
      kcsapiEvent('/kcsapi/api_get_member/ship3', <String, Object?>{
        'api_ship_data': <Object?>[
          <String, Object?>{
            'api_id': previous.id,
            'api_ship_id': previous.masterId,
            'api_lv': previous.level,
            'api_nowhp': previous.currentHp,
            'api_maxhp': previous.maxHp,
            'api_cond': previous.condition,
            'api_fuel': previous.currentFuel,
            'api_bull': previous.currentAmmo,
            'api_soku': 15,
            'api_slot': previous.slotIds,
            'api_onslot': previous.onSlot,
            'api_slot_ex': previous.extraSlotId,
          },
        ],
      }),
    );
    await controller.idle;
    await tester.pump();

    expect(
      find.descendant(of: fleetSpeed, matching: find.text('高速+')),
      findsOneWidget,
    );
  });

  testWidgets('equipment title keeps bonuses after the name and can wrap', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(590, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(
        kcsapiEvent('/kcsapi/api_get_member/slot_item', <Object?>[
          <String, Object?>{
            'api_id': 7001,
            'api_slotitem_id': 201,
            'api_level': 4,
            'api_alv': 0,
          },
          <String, Object?>{
            'api_id': 7002,
            'api_slotitem_id': 202,
            'api_level': 5,
            'api_alv': 6,
          },
          <String, Object?>{
            'api_id': 7004,
            'api_slotitem_id': 203,
            'api_level': 1,
            'api_alv': 0,
          },
        ]),
      );
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );
    final titleFlow = find.byKey(
      const Key('fleet-equipment-title-flow-9001-1'),
    );
    final name = find.byKey(const Key('fleet-equipment-name-9001-1'));
    final improvement = find.byKey(
      const Key('fleet-equipment-improvement-9001-1'),
    );
    final proficiency = find.byKey(
      const Key('fleet-equipment-proficiency-9001-1'),
    );
    expect(titleFlow, findsOneWidget);
    expect(name, findsOneWidget);
    expect(improvement, findsOneWidget);
    expect(proficiency, findsOneWidget);
    expect(tester.widget(titleFlow), isA<Wrap>());
    expect(
      tester.getTopLeft(improvement).dx,
      greaterThanOrEqualTo(tester.getTopRight(name).dx),
    );
    expect(
      tester.getTopLeft(proficiency).dx,
      greaterThanOrEqualTo(tester.getTopRight(improvement).dx),
    );
    final nameText = tester.widget<Text>(name);
    expect(nameText.maxLines, isNull);
    expect(nameText.softWrap, isNot(false));
    expect(nameText.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('fleet air power marks an unknown proficiency upper bound', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(
        kcsapiEvent('/kcsapi/api_start2/getData', <String, Object?>{
          'api_mst_ship': <Object?>[
            <String, Object?>{
              'api_id': 101,
              'api_name': '测试航母',
              'api_stype': 11,
              'api_soku': 10,
              'api_slot_num': 1,
            },
          ],
          'api_mst_slotitem': <Object?>[
            <String, Object?>{
              'api_id': 201,
              'api_name': '测试舰战',
              'api_tyku': 10,
              'api_type': <int>[0, 0, 6, 6, 0],
            },
          ],
        }),
      )
      ..accept(
        kcsapiEvent('/kcsapi/api_port/port', <String, Object?>{
          'api_basic': <String, Object?>{'api_level': 120},
          'api_ship': <Object?>[
            <String, Object?>{
              'api_id': 9001,
              'api_ship_id': 101,
              'api_lv': 1,
              'api_nowhp': 30,
              'api_maxhp': 30,
              'api_slot': <int>[7001],
              'api_onslot': <int>[18],
            },
          ],
          'api_deck_port': <Object?>[
            <String, Object?>{
              'api_id': 1,
              'api_name': '第一舰队',
              'api_ship': <int>[9001, -1, -1, -1, -1, -1],
              'api_mission': <int>[0, 0, 0, 0],
            },
          ],
        }),
      )
      ..accept(
        kcsapiEvent('/kcsapi/api_get_member/slot_item', <Object?>[
          <String, Object?>{
            'api_id': 7001,
            'api_slotitem_id': 201,
            'api_level': 0,
            'api_alv': 0,
          },
        ]),
      );
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('42+'), findsOneWidget);

    await tester.tap(find.byKey(const Key('fleet-air-power-metric')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('制空详情'), findsOneWidget);
    expect(find.text('最小'), findsOneWidget);
    expect(find.text('最大'), findsOneWidget);
    expect(find.text('不含熟练度加成'), findsOneWidget);
  });

  testWidgets('编成预设换走当前舰娘后详情立即切换', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(
        kcsapiEvent('/kcsapi/api_get_member/deck', <Object?>[
          <String, Object?>{
            'api_id': 1,
            'api_name': '第一舰队',
            'api_ship': <int>[9001, -1, -1, -1, -1, -1],
            'api_mission': <int>[0, 0, 0, 0],
          },
          <String, Object?>{
            'api_id': 2,
            'api_name': '第二舰队',
            'api_ship': <int>[9002, -1, -1, -1, -1, -1],
            'api_mission': <int>[0, 0, 0, 0],
          },
        ]),
      );
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );
    expect(find.byKey(const Key('fleet-focus-ship-9001')), findsOneWidget);

    controller.accept(
      kcsapiEvent('/kcsapi/api_req_hensei/preset_select', <String, Object?>{
        'api_id': 1,
        'api_name': '第一舰队',
        'api_ship': <int>[9002, -1, -1, -1, -1, -1],
        'api_mission': <int>[0, 0, 0, 0],
      }),
    );
    await controller.idle;
    await tester.pump();

    expect(find.byKey(const Key('fleet-focus-ship-9002')), findsOneWidget);
    expect(find.byKey(const Key('fleet-focus-ship-9001')), findsNothing);
  });

  testWidgets('游戏内用后备舰替换后详情跟随原选中编队位置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(
        kcsapiEvent('/kcsapi/api_get_member/deck', <Object?>[
          <String, Object?>{
            'api_id': 1,
            'api_name': '第一舰队',
            'api_ship': <int>[9001, -1, -1, -1, -1, -1],
            'api_mission': <int>[0, 0, 0, 0],
          },
          <String, Object?>{
            'api_id': 2,
            'api_name': '第二舰队',
            'api_ship': <int>[-1, -1, -1, -1, -1, -1],
            'api_mission': <int>[0, 0, 0, 0],
          },
        ]),
      );
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );
    expect(find.byKey(const Key('fleet-focus-ship-9001')), findsOneWidget);

    controller.accept(
      kcsapiEvent(
        '/kcsapi/api_req_hensei/change',
        null,
        includeApiData: false,
        requestParams: const <String, Object?>{
          'api_id': '1',
          'api_ship_idx': '0',
          'api_ship_id': '9002',
        },
      ),
    );
    await controller.idle;
    await tester.pump();

    expect(find.byKey(const Key('fleet-focus-ship-9002')), findsOneWidget);
    expect(find.byKey(const Key('fleet-focus-ship-9001')), findsNothing);
  });

  testWidgets('keeps all three fleet panels inside the compact viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(740, 360);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 740,
            height: 360,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    final rosterRect = tester.getRect(
      find.byKey(const Key('fleet-roster-panel')),
    );
    final focusRect = tester.getRect(
      find.byKey(const Key('fleet-focus-panel')),
    );
    final detailRect = tester.getRect(
      find.byKey(const Key('fleet-detail-panel')),
    );

    expect(rosterRect.left, greaterThanOrEqualTo(0));
    expect(rosterRect.right, lessThan(focusRect.left));
    expect(focusRect.right, lessThan(detailRect.left));
    expect(detailRect.right, lessThanOrEqualTo(740));
    expect(find.byType(Scrollable), findsWidgets);
    expect(
      tester
          .widgetList<Scrollable>(find.byType(Scrollable))
          .any((scrollable) => scrollable.axisDirection == AxisDirection.right),
      isFalse,
    );
  });

  testWidgets('aligns fleet title and fleet switches in one header row', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final titleRect = tester.getRect(find.text('舰队').first);
    final firstFleetRect = tester.getRect(
      find.byKey(const Key('fleet-button-1')),
    );
    expect(
      (titleRect.center.dy - firstFleetRect.center.dy).abs(),
      lessThanOrEqualTo(2),
    );
    expect(titleRect.left, lessThan(firstFleetRect.left));
  });

  testWidgets('uses the demo compact heights for fleet header and metrics', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    expect(tester.getSize(find.byKey(const Key('fleet-button-1'))).height, 32);
    expect(
      tester.getSize(find.byKey(const Key('fleet-los-metric'))).height,
      lessThanOrEqualTo(48),
    );
  });

  testWidgets('uses long 3 to 1 portrait capsules in the fleet roster', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(740, 360);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final capsule = tester.getSize(
      find.byKey(const Key('fleet-roster-ship-9001')),
    );
    expect(capsule.width / capsule.height, closeTo(3, 0.2));
    expect(find.text('全舰总览'), findsNothing);
    expect(find.text('2 艘'), findsNothing);
  });

  testWidgets(
    'portrait roster doubles height and enlarged area selects ships',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(portEvent)
        ..accept(slotItemEvent);
      await controller.idle;

      for (final size in [const Size(412, 915), const Size(800, 1280)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: FleetInformationCenter(controller: controller),
            ),
          ),
        );
        await tester.pump();
        final capsule = find.byKey(const Key('fleet-roster-ship-9002'));
        final rect = tester.getRect(capsule);
        expect(rect.width / rect.height, closeTo(1.5, 0.01));
        await tester.tapAt(Offset(rect.center.dx, rect.bottom - 3));
        await tester.pump();
        expect(
          find.byKey(const Key('fleet-focus-portrait-9002')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('uses 30 dp fleet selectors on phone layouts', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    expect(tester.getSize(find.byKey(const Key('fleet-button-1'))).height, 30);
  });

  testWidgets('keeps healthy status values white while bars stay green', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    for (final type in <String>['hp', 'fuel', 'ammo']) {
      final value = tester.widget<Text>(
        find.byKey(Key('fleet-focus-$type-value-9001')),
      );
      expect(value.style?.color, Colors.white);
      final progress = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byKey(Key('fleet-focus-$type-track-9001')),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(progress.color, const Color(0xff29a634));
    }
  });

  testWidgets('shows three digit fuel and ammo values without truncation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final startEnvelope =
        jsonDecode(start2Event.responseBody) as Map<String, Object?>;
    final startData =
        jsonDecode(jsonEncode(startEnvelope['api_data']))
            as Map<String, Object?>;
    final masterShips = startData['api_mst_ship']! as List<Object?>;
    (masterShips.first! as Map<String, Object?>)
      ..['api_fuel_max'] = 180
      ..['api_bull_max'] = 225;

    final portEnvelope =
        jsonDecode(portEvent.responseBody) as Map<String, Object?>;
    final portData =
        jsonDecode(jsonEncode(portEnvelope['api_data']))
            as Map<String, Object?>;
    final ownedShips = portData['api_ship']! as List<Object?>;
    (ownedShips.first! as Map<String, Object?>)
      ..['api_fuel'] = 58
      ..['api_bull'] = 67;

    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(kcsapiEvent('/kcsapi/api_start2/getData', startData))
      ..accept(kcsapiEvent('/kcsapi/api_port/port', portData))
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    for (final type in <String>['fuel', 'ammo']) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byKey(Key('fleet-focus-$type-value-9001')),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    }
    expect(find.text('58/180'), findsOneWidget);
    expect(find.text('67/225'), findsOneWidget);
  });

  testWidgets('keeps a five dp gap between status icons and values', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final icon = tester.getRect(
      find.byKey(const Key('fleet-focus-hp-icon-9001')),
    );
    final value = tester.getRect(
      find.byKey(const Key('fleet-focus-hp-value-9001')),
    );
    expect(value.left - icon.right, closeTo(5, 0.1));
  });

  testWidgets('uses the approved 2 by 3 fleet focus layout', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final envelope =
        jsonDecode(start2Event.responseBody) as Map<String, Object?>;
    final data =
        jsonDecode(jsonEncode(envelope['api_data'])) as Map<String, Object?>;
    final ships = data['api_mst_ship']! as List<Object?>;
    (ships.first! as Map<String, Object?>)['api_name'] = '航空戦艦陸奥改二';
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(kcsapiEvent('/kcsapi/api_start2/getData', data))
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final name = tester.widget<Text>(find.text('航空戦艦陸奥改二'));
    expect(name.style?.fontSize, 17);
    expect(name.overflow, isNot(TextOverflow.ellipsis));
    expect(
      tester.getSize(find.byKey(const Key('fleet-focus-portrait-9001'))),
      const Size(96, 42),
    );

    final hp = tester.getRect(
      find.byKey(const Key('fleet-focus-hp-track-9001')),
    );
    final fuel = tester.getRect(
      find.byKey(const Key('fleet-focus-fuel-track-9001')),
    );
    final ammo = tester.getRect(
      find.byKey(const Key('fleet-focus-ammo-track-9001')),
    );
    expect(hp.left, lessThan(fuel.left));
    expect(ammo.left, closeTo(fuel.left, 1));
    expect(hp.top, greaterThan(fuel.top));
    expect(ammo.top, greaterThan(fuel.top));
    expect(<double>{hp.width, fuel.width, ammo.width}, hasLength(1));
    expect(
      tester
          .getTopLeft(find.byKey(const Key('fleet-focus-meta-content-9001')))
          .dx,
      closeTo(
        tester
            .getTopLeft(find.byKey(const Key('fleet-focus-fuel-icon-9001')))
            .dx,
        1,
      ),
    );
  });

  testWidgets('fleet focus header has vertical slack on a real device scale', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 760);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(1600, 760),
            textScaler: TextScaler.linear(1.1),
          ),
          child: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('removes redundant equipment section headings', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    expect(find.text('舰娘详情'), findsNothing);
    expect(find.text('全部装备'), findsNothing);
    await tester.tap(find.byKey(const Key('fleet-equipment-row-9001-0')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('装备详情'), findsNothing);
    expect(
      find.byKey(const Key('fleet-detail-equipment-icon-9001-0')),
      findsOneWidget,
    );
  });

  testWidgets('switches the right panel between ship and equipment details', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    expect(find.text('舰娘详情'), findsNothing);
    expect(
      find.byKey(const Key('fleet-detail-equipment-icon-9001-0')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('fleet-equipment-row-9001-0')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('装备详情'), findsNothing);
    expect(
      find.byKey(const Key('fleet-detail-equipment-icon-9001-0')),
      findsOneWidget,
    );

    await tester.tap(
      find
          .ancestor(
            of: find.byKey(const Key('fleet-focus-ship-9001')),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('舰娘详情'), findsNothing);

    await tester.tap(find.byKey(const Key('fleet-roster-ship-9002')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('fleet-focus-ship-9002')), findsOneWidget);
  });

  for (final scenario in [
    (next: 103, level: 75, target: true, text: '夕張改二 · Lv.75'),
    (next: 0, level: 0, target: false, text: '无后续改造'),
    (next: 103, level: 75, target: false, text: '数据未齐'),
    (next: 103, level: 0, target: true, text: '数据未齐'),
  ]) {
    testWidgets('remodel capsule ${scenario.text} ${scenario.level}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final data =
          (jsonDecode(start2Event.responseBody)
                  as Map<String, dynamic>)['api_data']
              as Map<String, dynamic>;
      final ships = data['api_mst_ship'] as List<dynamic>;
      (ships.first as Map<String, dynamic>)
        ..['api_aftershipid'] = '${scenario.next}'
        ..['api_afterlv'] = scenario.level;
      if (scenario.target) {
        ships.add({
          'api_id': 103,
          'api_name': '夕張改二',
          'api_stype': 2,
          'api_aftershipid': '101',
          'api_afterlv': 80,
        });
      }
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(kcsapiEvent('/kcsapi/api_start2/getData', data))
        ..accept(portEvent);
      await controller.idle;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      );
      final capsule = find.byKey(const Key('fleet-remodel-capsule'));
      expect(capsule, findsOneWidget);
      expect(find.text('改造：${scenario.text}'), findsOneWidget);
      expect(
        tester.getTopLeft(capsule).dy,
        lessThan(tester.getTopLeft(find.text('耐久')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ship detail panel keeps only the parameter grid', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    final detail = find.byKey(const Key('fleet-detail-panel'));
    expect(
      find.descendant(of: detail, matching: find.byType(ShipPortrait)),
      findsNothing,
    );
    expect(
      find.descendant(of: detail, matching: find.textContaining('Lv.')),
      findsNothing,
    );
    expect(
      find.descendant(of: detail, matching: find.text('耐久')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('运')),
      findsOneWidget,
    );
  });

  testWidgets('equipment detail hides provisional visible bonuses', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final envelope =
        jsonDecode(start2Event.responseBody) as Map<String, Object?>;
    final data =
        jsonDecode(jsonEncode(envelope['api_data'])) as Map<String, Object?>;
    final ships = data['api_mst_ship']! as List<Object?>;
    (ships.first! as Map<String, Object?>)['api_name'] = '雪風改';
    final slotItems = data['api_mst_slotitem']! as List<Object?>;
    (slotItems.first! as Map<String, Object?>)
      ..['api_name'] = '12.7cm連装砲C型改二'
      ..['api_id'] = 266;
    final ownedEnvelope =
        jsonDecode(slotItemEvent.responseBody) as Map<String, Object?>;
    final ownedItems =
        jsonDecode(jsonEncode(ownedEnvelope['api_data'])) as List<Object?>;
    (ownedItems.first! as Map<String, Object?>)['api_slotitem_id'] = 266;
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(kcsapiEvent('/kcsapi/api_start2/getData', data))
      ..accept(portEvent)
      ..accept(kcsapiEvent('/kcsapi/api_get_member/slot_item', ownedItems));
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );
    await tester.tap(find.byKey(const Key('fleet-equipment-row-9001-0')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('fleet-equipment-bonus-0')), findsNothing);
  });

  testWidgets(
    'fleet roster shows outward hp frames and tiered enhanced animations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final envelope =
          jsonDecode(portEvent.responseBody) as Map<String, Object?>;
      final data =
          jsonDecode(jsonEncode(envelope['api_data'])) as Map<String, Object?>;
      final ships = data['api_ship']! as List<Object?>;
      final template = Map<String, Object?>.from(
        ships.first! as Map<String, Object?>,
      );
      ships
        ..clear()
        ..addAll(<Object?>[
          for (final values in <(int, int, int)>[
            (9101, 90, 60),
            (9102, 70, 60),
            (9103, 45, 18),
            (9104, 20, 49),
            (9105, 0, 49),
          ])
            <String, Object?>{
              ...template,
              'api_id': values.$1,
              'api_nowhp': values.$2,
              'api_maxhp': 100,
              'api_cond': values.$3,
              'api_slot': <int>[-1, -1, -1, -1],
            },
        ]);
      final decks = data['api_deck_port']! as List<Object?>;
      (decks.first! as Map<String, Object?>)['api_ship'] = <int>[
        9101,
        9102,
        9103,
        9104,
        9105,
        -1,
      ];
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(kcsapiEvent('/kcsapi/api_port/port', data))
        ..accept(slotItemEvent);
      await controller.idle;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      );

      for (final id in <int>[9101, 9102, 9103, 9104, 9105]) {
        expect(find.byKey(Key('fleet-fatigue-badge-$id')), findsOneWidget);
        final capsule = tester.getRect(
          find.byKey(Key('fleet-roster-ship-$id')),
        );
        final portrait = tester.getRect(
          find.byKey(Key('fleet-roster-portrait-$id')),
        );
        expect(portrait.left - capsule.left, closeTo(0, 0.1));
        expect(portrait.top - capsule.top, closeTo(0, 0.1));
        expect(capsule.right - portrait.right, closeTo(0, 0.1));
        expect(capsule.bottom - portrait.bottom, closeTo(0, 0.1));
        expect(find.byKey(Key('fleet-hp-outer-frame-$id')), findsOneWidget);
      }

      final dimOpacity = tester
          .widget<Opacity>(find.byKey(const Key('fleet-damage-pulse-9102')))
          .opacity;
      await tester.pump(const Duration(milliseconds: 600));
      final pulseOpacities = <double>[
        for (final id in <int>[9102, 9103, 9104])
          tester
              .widget<Opacity>(find.byKey(Key('fleet-damage-pulse-$id')))
              .opacity,
      ];
      expect(pulseOpacities.toSet(), hasLength(3));
      expect(pulseOpacities.first - dimOpacity, greaterThan(0.25));
      expect(find.byKey(const Key('fleet-damage-pulse-9101')), findsNothing);
      expect(find.byKey(const Key('fleet-damage-pulse-9105')), findsNothing);
      for (final id in <int>[9102, 9103, 9104]) {
        expect(find.byKey(Key('fleet-damage-tint-$id')), findsOneWidget);
      }
      expect(find.byKey(const Key('fleet-damage-tint-9101')), findsNothing);
      expect(find.byKey(const Key('fleet-damage-tint-9105')), findsNothing);

      for (final shipId in <int>[9101, 9102]) {
        expect(find.byKey(Key('fleet-morale-stars-$shipId')), findsOneWidget);
        for (var index = 0; index < 6; index++) {
          expect(
            find.byKey(Key('fleet-sparkle-$shipId-$index')),
            findsOneWidget,
          );
        }
      }
      final firstCapsule = tester.getRect(
        find.byKey(const Key('fleet-roster-ship-9101')),
      );
      final secondCapsule = tester.getRect(
        find.byKey(const Key('fleet-roster-ship-9102')),
      );
      expect(
        secondCapsule.top - firstCapsule.bottom,
        greaterThanOrEqualTo(10),
        reason: 'Two 4 dp outward frames need an additional 2 dp visible gap.',
      );
      for (var index = 0; index < 6; index++) {
        final first = tester.getRect(
          find.byKey(Key('fleet-sparkle-9101-$index')),
        );
        final second = tester.getRect(
          find.byKey(Key('fleet-sparkle-9102-$index')),
        );
        expect(
          first.left - firstCapsule.left,
          closeTo(second.left - secondCapsule.left, 0.1),
        );
        expect(
          first.top - firstCapsule.top,
          closeTo(second.top - secondCapsule.top, 0.1),
        );
      }
      expect(find.byKey(const Key('fleet-fatigue-face-18')), findsOneWidget);
      final fatigueText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('fleet-fatigue-badge-9103')),
          matching: find.byType(Text),
        ),
      );
      final fatigueSpans = (fatigueText.textSpan! as TextSpan).children!;
      expect((fatigueSpans[0] as TextSpan).style?.color, shipFatigueColor(18));
      expect((fatigueSpans[1] as TextSpan).style?.color, shipFatigueColor(18));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FleetInformationCenter(
              controller: controller,
              damagePulseMode: DamagePulseFilter.off,
            ),
          ),
        ),
      );
      await tester.pump();
      for (final id in <int>[9102, 9103, 9104]) {
        expect(find.byKey(Key('fleet-damage-pulse-$id')), findsNothing);
        expect(find.byKey(Key('fleet-damage-tint-$id')), findsNothing);
      }
    },
  );

  testWidgets('fixed status pages do not render the old secondary tabs', (
    tester,
  ) async {
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(
              controller: controller,
              page: FleetInformationPage.expedition,
            ),
          ),
        ),
      ),
    );

    expect(find.text('远征'), findsOneWidget);
    expect(find.byKey(const Key('fleet-center-fleet-tab')), findsNothing);
    expect(find.byKey(const Key('fleet-center-expedition-tab')), findsNothing);
    expect(find.byKey(const Key('fleet-center-repair-tab')), findsNothing);
    expect(
      find.byKey(const Key('fleet-center-construction-tab')),
      findsNothing,
    );
  });

  testWidgets(
    'completed construction shows full progress and completion text',
    (tester) async {
      final state = GameState(
        masterShips: const <int, MasterShip>{
          101: MasterShip(id: 101, name: '多摩', shipTypeId: 2),
        },
        constructionDocks: <ConstructionDock>[
          ConstructionDock(
            id: 1,
            state: 3,
            createdShipMasterId: 101,
            fuel: 30,
            ammunition: 30,
            steel: 30,
            bauxite: 30,
            developmentMaterial: 1,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: ConstructionDockStatusView(state: state),
            ),
          ),
        ),
      );

      final progress = find.byKey(const Key('construction-progress-1'));
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.descendant(
                of: progress,
                matching: find.byType(LinearProgressIndicator),
              ),
            )
            .value,
        1,
      );
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('建造完成'), findsOneWidget);
      expect(find.text('进度未知'), findsNothing);
    },
  );

  for (final (label, metricPrefix, expectedText) in const [
    (
      'LOS',
      'fleet-los',
      [
        ('索敌详情', 1),
        ('总索敌', 1),
        ('40', 1),
        ('33式', 1),
        ('× 1', 1),
        ('-25.63', 1),
        ('× 2', 1),
        ('-19.63', 1),
        ('× 3', 1),
        ('-13.63', 1),
        ('× 4', 1),
        ('-7.63', 1),
      ],
    ),
    (
      'air power',
      'fleet-air-power',
      [('制空详情', 1), ('最小', 1), ('最大', 1), ('不含熟练度加成', 1), ('0', 3)],
    ),
  ]) {
    testWidgets('fleet $label details fit a scaled short landscape panel', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 360);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(portEvent)
        ..accept(slotItemEvent);
      await controller.idle;

      const panelKey = Key('detailed-fleet-panel');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                key: panelKey,
                width: 520,
                height: 300,
                child: UiScale(
                  scale: 1.2,
                  child: FleetInformationCenter(controller: controller),
                ),
              ),
            ),
          ),
        ),
      );

      final panel = find.byKey(panelKey);
      final metric = find.byKey(Key('$metricPrefix-metric'));
      final popover = find.byKey(Key('$metricPrefix-details-popover'));
      await tester.tap(metric);
      await tester.pump();
      expect(popover, findsOneWidget);
      final panelBounds = tester.getRect(panel);
      final cardBounds = tester.getRect(popover);
      expect(cardBounds.intersect(panelBounds), cardBounds);
      Finder cardText(String text) =>
          find.descendant(of: popover, matching: find.text(text));
      for (final (text, count) in expectedText) {
        expect(cardText(text), findsNWidgets(count));
      }

      await tester.tap(find.byKey(Key('$metricPrefix-details-close')));
      await tester.pump();
      expect(popover, findsNothing);

      await tester.tap(metric);
      await tester.pump();
      expect(popover, findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(popover, findsNothing);
      expect(metric, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('shows a real fleet and expands equipment details', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('舰队'), findsOneWidget);
    expect(find.text('第一舰队'), findsOneWidget);
    expect(find.text('第二舰队'), findsOneWidget);
    expect(find.text('夕張'), findsOneWidget);
    expect(find.text('Lv. 50'), findsOneWidget);
    expect(find.text('12.7cm 连装炮'), findsNothing);
    expect(find.text('血量'), findsNothing);
    expect(find.text('燃料'), findsNothing);
    expect(find.text('弹药'), findsNothing);
    expect(find.text('活力 49'), findsNothing);
    expect(find.text('疲劳 49'), findsNothing);
    expect(find.text('士气 49'), findsOneWidget);
    expect(find.text('-25.63'), findsOneWidget);
    expect(find.text('40'), findsNothing);
    expect(find.byKey(const Key('ship-status-hp-icon-9001')), findsOneWidget);
    final hpIcon = tester.widget<Icon>(
      find.byKey(const Key('ship-status-hp-icon-9001')),
    );
    expect(hpIcon.icon, Icons.favorite_rounded);
    for (final type in <String>['fuel', 'ammo']) {
      final image = tester.widget<Image>(
        find.byKey(Key('ship-status-$type-icon-9001')),
      );
      final asset = image.image as AssetImage;
      expect(
        asset.assetName,
        type == 'fuel'
            ? 'assets/images/material/01.png'
            : 'assets/images/material/02.png',
      );
    }
    final portraitSize = tester.getSize(
      find.byKey(const Key('ship-portrait-9001')),
    );
    expect(portraitSize.width, inInclusiveRange(100, 180));
    expect(portraitSize.height, 54);
    expect(
      tester.getSize(find.byKey(const Key('ship-row-9001'))).height,
      lessThanOrEqualTo(76),
    );
    final hpPosition = tester.getTopLeft(
      find.byKey(const Key('ship-status-hp-9001')),
    );
    final fuelPosition = tester.getTopLeft(
      find.byKey(const Key('ship-status-fuel-9001')),
    );
    final ammoPosition = tester.getTopLeft(
      find.byKey(const Key('ship-status-ammo-9001')),
    );
    final identityTopCenter = tester.getCenter(
      find.byKey(const Key('ship-identity-top-9001')),
    );
    final fatigueCenter = tester.getCenter(
      find.byKey(const Key('ship-fatigue-9001')),
    );
    final supplyWarningCenter = tester.getCenter(
      find.byKey(const Key('ship-supply-warning-9001')),
    );
    final fuelCenter = tester.getCenter(
      find.byKey(const Key('ship-status-fuel-9001')),
    );
    final hpCenter = tester.getCenter(
      find.byKey(const Key('ship-status-hp-9001')),
    );
    final ammoCenter = tester.getCenter(
      find.byKey(const Key('ship-status-ammo-9001')),
    );
    expect(hpPosition.dx, lessThan(fuelPosition.dx));
    expect(fuelPosition.dx, ammoPosition.dx);
    expect(fuelPosition.dy, lessThan(ammoPosition.dy));
    expect((identityTopCenter.dy - fuelCenter.dy).abs(), lessThanOrEqualTo(2));
    expect((fatigueCenter.dy - fuelCenter.dy).abs(), lessThanOrEqualTo(2));
    expect(
      (supplyWarningCenter.dy - fuelCenter.dy).abs(),
      lessThanOrEqualTo(2),
    );
    expect((hpCenter.dy - ammoCenter.dy).abs(), lessThanOrEqualTo(2));
    final hpSize = tester.getSize(find.byKey(const Key('ship-status-hp-9001')));
    final statusColumnGap = ammoPosition.dx - (hpPosition.dx + hpSize.width);
    expect(statusColumnGap, inInclusiveRange(30, 40));

    final shipName = tester.widget<Text>(find.text('夕張'));
    final shipLevel = tester.widget<Text>(find.text('Lv. 50'));
    final shipType = tester.widget<Text>(find.text('軽巡洋艦'));
    final identityTop = find.byKey(const Key('ship-identity-top-9001'));
    final shipSpeed = tester.widget<Text>(
      find.descendant(of: identityTop, matching: find.text('高速+')),
    );
    final openingAsw = tester.widget<Text>(find.text('先反'));
    final fatigue = tester.widget<Text>(find.text('士气 49'));
    expect(
      tester.getSize(find.byKey(const Key('ship-identity-9001'))).width,
      inInclusiveRange(108, 130),
    );
    expect(shipName.style?.fontSize, greaterThanOrEqualTo(18));
    for (final text in <Text>[shipLevel, shipType, shipSpeed, openingAsw]) {
      expect(text.style?.fontSize, 13);
      expect(
        text.style?.fontWeight?.value,
        greaterThanOrEqualTo(FontWeight.w600.value),
      );
    }
    expect(fatigue.style?.fontSize, 13);
    expect(
      fatigue.style?.fontWeight?.value,
      greaterThanOrEqualTo(FontWeight.w700.value),
    );
    final hpValue = tester.widget<Text>(
      find.byKey(const Key('ship-status-hp-value-9001')),
    );
    expect(hpValue.style?.fontSize, 14);
    expect(
      hpValue.style?.fontWeight?.value,
      greaterThanOrEqualTo(FontWeight.w700.value),
    );
    for (final text in <Text>[shipName, shipLevel, shipType]) {
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(text.overflow, TextOverflow.ellipsis);
    }
    final identityName = find.byKey(const Key('ship-identity-name-9001'));
    final identityNext = find.byKey(const Key('ship-identity-next-9001'));
    expect(
      find.descendant(of: identityTop, matching: find.text('高速+')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: identityTop, matching: find.text('先反')),
      findsOneWidget,
    );
    final levelPosition = tester.getTopLeft(
      find.descendant(of: identityTop, matching: find.text('Lv. 50')),
    );
    final typePosition = tester.getTopLeft(
      find.descendant(of: identityTop, matching: find.text('軽巡洋艦')),
    );
    final speedPosition = tester.getTopLeft(
      find.descendant(of: identityTop, matching: find.text('高速+')),
    );
    final openingAswPosition = tester.getTopLeft(
      find.descendant(of: identityTop, matching: find.text('先反')),
    );
    expect(levelPosition.dx, lessThan(typePosition.dx));
    expect(typePosition.dx, lessThan(speedPosition.dx));
    expect(speedPosition.dx, lessThan(openingAswPosition.dx));
    expect(
      tester.getTopLeft(identityTop).dy,
      lessThan(tester.getTopLeft(identityName).dy),
    );
    expect(
      tester.getTopLeft(identityName).dy,
      lessThan(tester.getTopLeft(identityNext).dy),
    );
    final healthArea = find.byKey(const Key('ship-health-area-9001'));
    final topStatusLine = find.byKey(const Key('ship-status-top-line-9001'));
    final bottomStatusLine = find.byKey(
      const Key('ship-status-bottom-line-9001'),
    );
    expect(
      find.descendant(of: topStatusLine, matching: find.text('士气 49')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: identityTop, matching: find.text('士气 49')),
      findsNothing,
    );
    final supplyWarning = find.byKey(const Key('ship-supply-warning-9001'));
    expect(
      find.descendant(of: topStatusLine, matching: supplyWarning),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(supplyWarning).dx,
      lessThan(tester.getTopLeft(find.text('士气 49')).dx),
    );
    expect(
      tester.getTopLeft(find.text('士气 49')).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('ship-status-hp-9001'))).dy,
      ),
    );
    expect(
      find.descendant(
        of: bottomStatusLine,
        matching: find.byKey(const Key('ship-status-hp-9001')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: topStatusLine,
        matching: find.byKey(const Key('ship-status-fuel-9001')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: bottomStatusLine,
        matching: find.byKey(const Key('ship-status-ammo-9001')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: healthArea,
        matching: find.byKey(const Key('ship-status-hp-9001')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('夕張'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('12.7cm 连装炮'), findsOneWidget);
    expect(find.byKey(const Key('equipment-card-9001-0')), findsOneWidget);
    expect(find.byKey(const Key('equipment-card-9001-1')), findsOneWidget);
    expect(find.byKey(const Key('equipment-card-9001-2')), findsOneWidget);
    expect(find.text('火力 +3'), findsOneWidget);
    expect(find.text('对空 +2'), findsOneWidget);
    expect(find.text('命中 +1'), findsOneWidget);
    expect(find.text('射程 短'), findsOneWidget);
    expect(find.text('改修 +4'), findsNothing);
    final improvement = find.byKey(const Key('equipment-improvement-9001-0'));
    expect(improvement, findsOneWidget);
    expect(
      find.descendant(
        of: improvement,
        matching: find.byIcon(Icons.star_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: improvement, matching: find.text('4')),
      findsOneWidget,
    );
    final gunName = find.text('12.7cm 连装炮');
    expect(tester.getSize(gunName).width, lessThan(180));
    expect(
      tester.getTopLeft(improvement).dx - tester.getTopRight(gunName).dx,
      lessThanOrEqualTo(6),
    );
    expect(find.text('搭载 0'), findsNothing);
    expect(find.text('搭载'), findsNothing);

    final gunIcon = tester.widget<Image>(
      find.byKey(const Key('equipment-icon-9001-0')),
    );
    expect(
      (gunIcon.image as AssetImage).assetName,
      'assets/images/slotitem/1.png',
    );

    final aircraftIcon = tester.widget<Image>(
      find.byKey(const Key('equipment-icon-9001-1')),
    );
    expect(
      (aircraftIcon.image as AssetImage).assetName,
      'assets/images/slotitem/10.png',
    );
    final proficiency = find.byKey(const Key('equipment-proficiency-9001-1'));
    expect(proficiency, findsOneWidget);
    expect(
      (tester.widget<Image>(proficiency).image as AssetImage).assetName,
      'assets/images/airplane/alv6.png',
    );

    final aircraftOnSlot = find.byKey(const Key('equipment-onslot-9001-1'));
    expect(tester.getSize(aircraftOnSlot), const Size(30, 30));
    expect(
      find.descendant(of: aircraftOnSlot, matching: find.text('2')),
      findsOneWidget,
    );
    final aircraftSlotPosition = tester.getTopLeft(
      find.descendant(of: aircraftOnSlot, matching: find.text('2')),
    );
    final aircraftIconPosition = tester.getTopLeft(
      find.byKey(const Key('equipment-icon-9001-1')),
    );
    expect(aircraftSlotPosition.dx, lessThan(aircraftIconPosition.dx + 10));
    expect(aircraftSlotPosition.dy, lessThan(aircraftIconPosition.dy + 10));
    expect(find.byKey(const Key('equipment-onslot-9001-0')), findsNothing);
    final equipmentName = tester.widget<Text>(find.text('12.7cm 连装炮'));
    expect(equipmentName.maxLines, 1);
    expect(equipmentName.softWrap, isFalse);
    expect(equipmentName.overflow, TextOverflow.ellipsis);

    final firstCard = find.byKey(const Key('equipment-card-9001-0'));
    final secondCard = find.byKey(const Key('equipment-card-9001-1'));
    expect(tester.getTopLeft(firstCard).dy, tester.getTopLeft(secondCard).dy);
    expect(
      tester.getTopLeft(firstCard).dx,
      lessThan(tester.getTopLeft(secondCard).dx),
    );

    expect(find.byKey(const Key('equipment-mechanisms-9001')), findsNothing);
    expect(find.textContaining('可发动'), findsNothing);

    await tester.tap(
      find.descendant(of: identityTop, matching: find.text('先制对潜')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('先制对潜'), findsNWidgets(2));
    expect(find.textContaining('开幕雷击前'), findsOneWidget);
  }, skip: true);

  testWidgets('uses one equipment-card column on a narrow layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(340, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 820,
            height: 720,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );

    await tester.tap(find.text('夕張'));
    await tester.pump(const Duration(milliseconds: 300));

    final firstCard = find.byKey(const Key('equipment-card-9001-0'));
    final secondCard = find.byKey(const Key('equipment-card-9001-1'));
    expect(tester.getTopLeft(firstCard).dx, tester.getTopLeft(secondCard).dx);
    expect(
      tester.getTopLeft(firstCard).dy,
      lessThan(tester.getTopLeft(secondCard).dy),
    );
  }, skip: true);

  testWidgets(
    'shows expedition repair and construction pages from real state',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1180, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final readyController = GameStateController();
      final emptyController = GameStateController();
      addTearDown(readyController.dispose);
      addTearDown(emptyController.dispose);
      // This test exercises active docks; the fixture's July 2026 deadlines
      // must not make it silently turn into a completion test later on.
      final activePort =
          (jsonDecode(portEvent.responseBody) as Map)['api_data']
              as Map<String, dynamic>;
      for (final dock in activePort['api_ndock'] as List) {
        if (dock['api_state'] == 1) {
          dock['api_complete_time'] = DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch;
        }
      }
      readyController
        ..accept(start2Event)
        ..accept(kcsapiEvent('/kcsapi/api_port/port', activePort));
      await readyController.idle;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: FleetInformationCenter(controller: readyController),
            ),
          ),
        ),
      );

      const fleetPortraitSize = Size(180, 54);
      const fleetCapsuleHeight = 76.0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: FleetInformationCenter(
                controller: readyController,
                page: FleetInformationPage.expedition,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('expedition-row-2')), findsOneWidget);
      expect(find.byKey(const Key('expedition-portrait-2')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('expedition-portrait-2'))),
        fleetPortraitSize,
      );
      expect(
        tester.getSize(find.byKey(const Key('expedition-row-2'))).height,
        fleetCapsuleHeight,
      );
      expect(find.text('海上護衛任務'), findsOneWidget);
      expect(find.textContaining('%'), findsWidgets);
      expect(find.text('预计'), findsNothing);
      expect(find.textContaining('资料待更新'), findsNothing);
      expect(find.text('6 艘'), findsNothing);
      expect(find.textContaining('旗舰：'), findsNothing);
      for (final type in <String>['fuel', 'ammo', 'steel', 'bauxite']) {
        expect(find.byKey(Key('expedition-resource-2-$type')), findsNothing);
      }

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: FleetInformationCenter(
                controller: readyController,
                page: FleetInformationPage.repair,
              ),
            ),
          ),
        ),
      );

      for (var id = 1; id <= 4; id++) {
        expect(find.byKey(Key('repair-dock-row-$id')), findsOneWidget);
      }
      expect(find.text('未入渠'), findsOneWidget);
      expect(find.text('未解锁'), findsOneWidget);
      expect(find.text('吹雪'), findsOneWidget);
      expect(find.textContaining('修理进度'), findsWidgets);
      expect(find.byKey(const Key('repair-progress-1')), findsOneWidget);
      expect(find.byKey(const Key('repair-hp-1')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('repair-portrait-1'))),
        fleetPortraitSize,
      );
      expect(
        tester.getSize(find.byKey(const Key('repair-dock-row-1'))).height,
        fleetCapsuleHeight,
      );
      final repairHp = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('repair-hp-1')),
          matching: find.byType(Text),
        ),
      );
      expect(repairHp.style?.fontSize, greaterThanOrEqualTo(16));
      final fuelCost = tester.widget<Image>(
        find.byKey(const Key('repair-resource-1-fuel')),
      );
      final steelCost = tester.widget<Image>(
        find.byKey(const Key('repair-resource-1-steel')),
      );
      expect(
        (fuelCost.image as AssetImage).assetName,
        'assets/images/material/01.png',
      );
      expect(
        (steelCost.image as AssetImage).assetName,
        'assets/images/material/03.png',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('repair-dock-row-1')),
          matching: find.text('46'),
        ),
        findsOneWidget,
      );
      final hpRight = tester.getTopRight(find.byKey(const Key('repair-hp-1')));
      final progressLeft = tester.getTopLeft(
        find.byKey(const Key('repair-progress-1')),
      );
      expect(progressLeft.dx - hpRight.dx, greaterThanOrEqualTo(16));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: FleetInformationCenter(
                controller: readyController,
                page: FleetInformationPage.construction,
              ),
            ),
          ),
        ),
      );

      for (var id = 1; id <= 4; id++) {
        expect(find.byKey(Key('construction-dock-row-$id')), findsOneWidget);
      }
      expect(find.text('未建造'), findsOneWidget);
      expect(find.text('未解锁'), findsOneWidget);
      expect(find.text('夕張'), findsOneWidget);
      expect(find.text('常规建造'), findsOneWidget);
      expect(find.text('大型建造'), findsOneWidget);
      expect(find.text('结果已知'), findsNothing);
      expect(find.text('高速建造可完成'), findsNothing);
      expect(find.textContaining('第1建造'), findsNothing);
      final constructionProgress = find.byKey(
        const Key('construction-progress-1'),
      );
      expect(constructionProgress, findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.descendant(
                of: constructionProgress,
                matching: find.byType(LinearProgressIndicator),
              ),
            )
            .value,
        isNotNull,
      );
      expect(
        find.descendant(
          of: constructionProgress,
          matching: find.textContaining('%'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const Key('construction-portrait-1'))),
        fleetPortraitSize,
      );
      expect(
        tester.getSize(find.byKey(const Key('construction-dock-row-1'))).height,
        fleetCapsuleHeight,
      );
      for (final type in <String>[
        'fuel',
        'ammo',
        'steel',
        'bauxite',
        'development',
      ]) {
        final image = tester.widget<Image>(
          find.byKey(Key('construction-resource-1-$type')),
        );
        expect(image.image, isA<AssetImage>());
      }

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FleetInformationCenter(controller: emptyController),
        ),
      );

      expect(find.text('等待母港数据'), findsOneWidget);
    },
  );

  testWidgets('keeps operation cards usable on a narrow landscape layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );

    for (final page in <FleetInformationPage>[
      FleetInformationPage.expedition,
      FleetInformationPage.repair,
      FleetInformationPage.construction,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: FleetInformationCenter(controller: controller, page: page),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('横屏左右摄像头位置不会改变舰娘头像的卡片内起点', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    Future<double> portraitInset(EdgeInsets padding) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(900, 400),
              padding: padding,
              viewPadding: padding,
            ),
            child: Scaffold(
              body: FleetInformationCenter(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final rowLeft = tester
          .getTopLeft(find.byKey(const Key('ship-row-9001')))
          .dx;
      final portraitLeft = tester
          .getTopLeft(find.byKey(const Key('ship-portrait-9001')))
          .dx;
      return portraitLeft - rowLeft;
    }

    final leftCameraInset = await portraitInset(
      const EdgeInsets.only(left: 48),
    );
    final rightCameraInset = await portraitInset(
      const EdgeInsets.only(right: 48),
    );

    expect(leftCameraInset, closeTo(rightCameraInset, 0.01));
    expect(
      tester.getSize(find.byKey(const Key('ship-portrait-9001'))).width,
      144,
    );
  }, skip: true);

  testWidgets('正方形折叠屏复用手机舰娘卡且忽略列表顶部安全区', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 1024);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(1024, 1024),
            padding: EdgeInsets.only(top: 48),
            viewPadding: EdgeInsets.only(top: 48),
          ),
          child: Scaffold(body: FleetInformationCenter(controller: controller)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('ship-identity-top-9001')), findsOneWidget);
    final metricsBottom = tester
        .getBottomRight(find.byKey(const Key('fleet-los-metric')))
        .dy;
    final firstShipTop = tester
        .getTopLeft(find.byKey(const Key('ship-row-9001')))
        .dy;
    expect(firstShipTop - metricsBottom, closeTo(10, 1));
    expect(find.text('最低士气'), findsOneWidget);

    final firstFleet = find.byKey(const Key('fleet-button-1'));
    final firstNameCell = find.descendant(
      of: firstFleet,
      matching: find.byKey(const Key('fleet-name-cell-1')),
    );
    final firstStatusCell = find.descendant(
      of: firstFleet,
      matching: find.byKey(const Key('fleet-status-cell-1')),
    );
    expect(
      tester.getSize(firstNameCell).width,
      closeTo(tester.getSize(firstStatusCell).width, 1),
    );
    expect(
      tester
          .getCenter(
            find.descendant(of: firstNameCell, matching: find.byType(Text)),
          )
          .dx,
      closeTo(tester.getCenter(firstNameCell).dx, 1),
    );
    final standby = tester.widget<Text>(
      find.descendant(of: firstStatusCell, matching: find.text('母港待命')),
    );
    final returned = tester.widget<Text>(find.text('已返母港'));
    expect(standby.style?.color, Colors.white);
    expect(returned.style?.color, Colors.white);
    final standbyDot = find.byKey(const Key('fleet-selector-status-dot-1'));
    expect(tester.getSize(standbyDot), const Size.square(7));
    expect(
      (tester.widget<Container>(standbyDot).decoration as BoxDecoration?)
          ?.color,
      const Color(0xff29a634),
    );
    expect(find.textContaining('·'), findsNothing);
    expect(find.textContaining('艘'), findsNothing);
  }, skip: true);

  testWidgets('平板竖屏复用方形折叠屏舰娘卡并以两列显示装备', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: FleetInformationCenter(controller: controller)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('ship-identity-9001')), findsNothing);
    final shipRow = tester.getRect(find.byKey(const Key('ship-row-9001')));
    for (final type in <String>['fuel', 'ammo']) {
      final bar = tester.getRect(find.byKey(Key('ship-status-$type-9001')));
      expect(bar.right, lessThanOrEqualTo(shipRow.right));
      expect(bar.width, greaterThan(8));
    }

    await tester.tap(find.text('夕張'));
    await tester.pump(const Duration(milliseconds: 300));

    final firstCard = find.byKey(const Key('equipment-card-9001-0'));
    final secondCard = find.byKey(const Key('equipment-card-9001-1'));
    expect(tester.getTopLeft(firstCard).dy, tester.getTopLeft(secondCard).dy);
    expect(
      tester.getTopLeft(firstCard).dx,
      lessThan(tester.getTopLeft(secondCard).dx),
    );
    expect(tester.takeException(), isNull);
  }, skip: true);

  testWidgets('opens fleet center with the requested fleet selected', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 1180,
            height: 720,
            child: FleetInformationCenter(
              controller: controller,
              initialFleetId: 2,
            ),
          ),
        ),
      ),
    );

    Material selectedMaterial(Key key) => tester.widget<Material>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(Material))
          .first,
    );
    expect(
      selectedMaterial(const Key('fleet-button-2')).color,
      const Color(0xff5b4829),
    );
    expect(
      selectedMaterial(const Key('fleet-button-1')).color,
      const Color(0xff102331),
    );
  });

  testWidgets('远征检查切换页面后保留最后选择的舰队', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    final port =
        (jsonDecode(portEvent.responseBody) as Map)['api_data']
            as Map<String, dynamic>;
    final fleets = port['api_deck_port'] as List;
    (fleets[2] as Map)['api_ship'] = <int>[9001, -1, -1, -1, -1, -1];
    controller
      ..accept(start2Event)
      ..accept(kcsapiEvent('/kcsapi/api_port/port', port))
      ..accept(slotItemEvent);
    await controller.idle;

    var selectedFleetId = 2;
    var showExpedition = true;
    late StateSetter updateHost;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: StatefulBuilder(
          builder: (context, setState) {
            updateHost = setState;
            return Scaffold(
              body: showExpedition
                  ? FleetInformationCenter(
                      controller: controller,
                      page: FleetInformationPage.expedition,
                      expeditionMode: ExpeditionSummaryMode.check,
                      initialFleetId: selectedFleetId,
                      onFleetSelected: (id) =>
                          setState(() => selectedFleetId = id),
                    )
                  : const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('fleet-button-3')));
    await tester.pumpAndSettle();
    expect(selectedFleetId, 3);

    updateHost(() => showExpedition = false);
    await tester.pump();
    updateHost(() => showExpedition = true);
    await tester.pumpAndSettle();

    final selected = tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(const Key('fleet-button-3')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(selected.color, const Color(0xff5b4829));
  });

  testWidgets('手机竖屏下舰队、入渠、建造页面无溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    for (final page in <FleetInformationPage>[
      FleetInformationPage.fleet,
      FleetInformationPage.repair,
      FleetInformationPage.construction,
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 412,
              height: 915,
              child: FleetInformationCenter(controller: controller, page: page),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('手机竖屏舰娘卡 HP、燃料、弹药三条完整可见', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = GameStateController();
    addTearDown(controller.dispose);
    controller
      ..accept(start2Event)
      ..accept(portEvent)
      ..accept(slotItemEvent);
    await controller.idle;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 412,
            height: 915,
            child: FleetInformationCenter(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    for (final keyName in <String>['hp', 'fuel', 'ammo']) {
      final bar = find.byKey(Key('ship-status-$keyName-9001'));
      expect(bar, findsOneWidget);
      final rect = tester.getRect(bar);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(412));
      expect(rect.width, greaterThan(8));
    }
    final hpWidth = tester
        .getSize(find.byKey(const Key('ship-status-hp-9001')))
        .width;
    final fuelWidth = tester
        .getSize(find.byKey(const Key('ship-status-fuel-9001')))
        .width;
    expect(hpWidth / fuelWidth, closeTo(1.3, 0.08));
    final nameRight = tester
        .getTopRight(find.byKey(const Key('ship-identity-name-9001')))
        .dx;
    final lvLeft = tester.getTopLeft(find.text('Lv. 50')).dx;
    expect(lvLeft - nameRight, greaterThanOrEqualTo(30));

    final statusValues = <Finder>[
      find.text('Lv. 50'),
      find.byKey(const Key('ship-status-hp-value-9001')),
      find.byKey(const Key('ship-status-fuel-value-9001')),
      find.byKey(const Key('ship-status-ammo-value-9001')),
    ];
    for (final value in statusValues) {
      final text = tester.widget<Text>(value);
      expect(text.style?.fontSize, 10);
      expect(text.style?.fontWeight, FontWeight.w700);
      expect(
        find.ancestor(of: value, matching: find.byType(FittedBox)),
        findsNothing,
      );
    }
    final hpText = tester.widget<Text>(
      find.byKey(const Key('ship-status-hp-value-9001')),
    );
    expect(hpText.style?.color, Colors.white);
    final hpBar = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('ship-status-hp-9001')),
    );
    expect(hpBar.color, const Color(0xff29a634));
    expect(tester.takeException(), isNull);
  }, skip: true);

  testWidgets(
    'fleet detail portraits show repair and fatigue badges together',
    (tester) async {
      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Event)
        ..accept(portEvent)
        ..accept(slotItemEvent);
      await controller.idle;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1180,
              height: 720,
              child: FleetInformationCenter(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('fleet-repair-badge-9001')), findsOneWidget);
      expect(find.byKey(const Key('fleet-repair-badge-9002')), findsOneWidget);
      expect(find.text('入渠'), findsNWidgets(2));
      expect(find.byKey(const Key('fleet-fatigue-badge-9001')), findsOneWidget);
      expect(find.byKey(const Key('fleet-fatigue-badge-9002')), findsOneWidget);
    },
  );

  testWidgets(
    'ship parameter details renders mechanism capsules at bottom with rate',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final start2Evt = kcsapiEvent(
        '/kcsapi/api_start2/getData',
        <String, Object?>{
          'api_mst_stype': <Object?>[
            <String, Object?>{'api_id': 10, 'api_name': '航空戦艦'},
          ],
          'api_mst_ship': <Object?>[
            <String, Object?>{
              'api_id': 553,
              'api_name': '伊势改二',
              'api_stype': 10,
              'api_ctype': 2,
              'api_sortno': 82,
              'api_slot_num': 5,
            },
          ],
          'api_mst_slotitem': <Object?>[
            <String, Object?>{
              'api_id': 274,
              'api_name': '12cm 30连装喷进炮改二',
              'api_type': <int>[0, 0, 21, 15, 0],
              'api_tyku': 8,
            },
          ],
        },
      );

      final portEvt = kcsapiEvent('/kcsapi/api_port/port', <String, Object?>{
        'api_ship': <Object?>[
          <String, Object?>{
            'api_id': 1001,
            'api_ship_id': 553,
            'api_lv': 99,
            'api_nowhp': 77,
            'api_maxhp': 77,
            'api_karyoku': <int>[88, 88],
            'api_soukou': <int>[80, 80],
            'api_raisou': <int>[0, 0],
            'api_taiku': <int>[95, 95],
            'api_kaihi': <int>[70, 70],
            'api_taisen': <int>[0, 0],
            'api_sakuteki': <int>[50, 50],
            'api_lucky': <int>[40, 40],
            'api_soku': 10,
            'api_leng': 3,
            'api_slot': <int>[2001, -1, -1, -1, -1],
            'api_slot_ex': 0,
            'api_onslot': <int>[0, 0, 0, 0, 0],
            'api_fuel': 100,
            'api_bull': 100,
            'api_cond': 49,
          },
        ],
        'api_deck_port': <Object?>[
          <String, Object?>{
            'api_id': 1,
            'api_name': '第1舰队',
            'api_ship': <int>[1001, -1, -1, -1, -1, -1],
          },
        ],
      });

      final slotItemEvt = kcsapiEvent(
        '/kcsapi/api_get_member/slot_item',
        <Object?>[
          <String, Object?>{
            'api_id': 2001,
            'api_slotitem_id': 274,
            'api_level': 0,
          },
        ],
      );

      final controller = GameStateController();
      addTearDown(controller.dispose);
      controller
        ..accept(start2Evt)
        ..accept(portEvt)
        ..accept(slotItemEvt);
      await controller.idle;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 1280,
              height: 800,
              child: FleetInformationCenter(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final rocketChip = find.textContaining('喷2');
      expect(rocketChip, findsWidgets);
    },
  );
}

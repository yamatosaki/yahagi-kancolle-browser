import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/fleet/fleet_summary_card.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_portrait.dart';
import 'package:yahagi_kancolle_browser/src/game_state/combat_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/layout/flat_portrait_backdrop.dart';
import 'package:yahagi_kancolle_browser/src/layout/flat_underline_tabs.dart';
import 'package:yahagi_kancolle_browser/src/layout/panel_style.dart';
import 'package:yahagi_kancolle_browser/src/settings/ui_display_size.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_brief_card.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';
import 'package:yahagi_kancolle_browser/src/widgets/app_segmented_style.dart';

const _fleetName = '演习和海域周回同时使用的很长很长很长舰队';
const _presetName = '出击远征编成';
const _flagship = MasterShip(id: 91, name: '吹雪改二', shipTypeId: 2);
const _otherShip = MasterShip(id: 126, name: '大淀改', shipTypeId: 3);

void main() {
  for (final size in UiDisplaySize.values) {
    for (final width in [220.0, 280.0]) {
      testWidgets('$size at $width shows a single live flagship row', (
        tester,
      ) async {
        final fixture = _Fixture();
        addTearDown(fixture.dispose);
        await fixture.load();
        final requestedTeams = <String>[];
        await tester.pumpWidget(
          fixture.app(size: size, width: width, onOpenTeam: requestedTeams.add),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('士气简报'), findsOneWidget);
        expect(find.text('当前舰队'), findsOneWidget);
        expect(find.text('编成记录'), findsOneWidget);
        expect(find.text(_presetName), findsNothing);
        final row = find.byKey(const Key('morale-brief-row-fleet:1'));
        final name = find.descendant(of: row, matching: find.text(_fleetName));
        final portrait = find.descendant(
          of: row,
          matching: find.byType(ShipPortrait),
        );
        expect(tester.widget<ShipPortrait>(portrait).ship, _flagship);
        expect(find.text(_flagship.name), findsNothing);
        expect(find.text('43'), findsOneWidget);
        expect(find.text('06:00'), findsOneWidget);
        final morale = tester.getBottomRight(find.text('43'));
        final time = tester.getTopRight(find.text('06:00'));
        expect(morale.dx, time.dx);
        expect(morale.dy, lessThanOrEqualTo(time.dy));
        final readout = tester
            .getRect(find.text('43'))
            .expandToInclude(tester.getRect(find.text('06:00')));
        final rowCenter = tester.getCenter(row).dy;
        expect(tester.getCenter(name).dy, closeTo(rowCenter, .6));
        expect(readout.center.dy, closeTo(rowCenter, .6));
        expect(tester.getTopLeft(name).dx, lessThan(time.dx));
        expect(tester.widget<Text>(name).overflow, TextOverflow.ellipsis);
        expect(
          tester.widget<Text>(name).style?.color,
          isNot(const Color(0xffffcf67)),
        );
        if (size == UiDisplaySize.minimal) {
          expect(find.byType(FlatPortraitBackdrop), findsOneWidget);
          expect(
            tester.getTopLeft(name).dx,
            lessThan(tester.getTopRight(portrait).dx),
          );
        } else {
          expect(find.byType(FlatPortraitBackdrop), findsNothing);
          expect(
            tester.getTopRight(portrait).dx,
            lessThan(tester.getTopLeft(name).dx),
          );
        }
        await tester.tap(row);
        expect(requestedTeams, ['fleet:1']);
        await fixture.finish(tester);
      });

      testWidgets('$size at $width matches the fleet selector at 160% text', (
        tester,
      ) async {
        final fixture = _Fixture();
        final fleet = GameStateController(
          initialState: const GameState(
            fleets: [
              Fleet(id: 1, name: 'Current fleets', shipIds: []),
              Fleet(id: 2, name: 'Fleet presets', shipIds: []),
            ],
          ),
        );
        addTearDown(fixture.dispose);
        addTearDown(fleet.dispose);
        await fleet.initialize();
        await fixture.load();
        await tester.pumpWidget(
          fixture.app(
            size: size,
            width: width,
            locale: const Locale('en'),
            textScale: 1.6,
            fleetReference: fleet,
          ),
        );
        expect(tester.takeException(), isNull);

        final moraleCard = find.byType(MoraleBriefCard);
        final fleetCard = find.byType(FleetSummaryCard);
        Finder label(Finder card, String value) =>
            find.descendant(of: card, matching: find.text(value));
        Finder segment(Finder label) => find.ancestor(
          of: label,
          matching: find.byWidgetPredicate(
            (widget) => widget is InkWell && widget.onTap != null,
          ),
        );
        final moraleCurrentLabel = label(moraleCard, 'Current fleets');
        final fleetCurrentLabel = label(fleetCard, 'Current fleets');
        final moralePresets = segment(label(moraleCard, 'Fleet presets'));
        final moraleCurrent = segment(moraleCurrentLabel);
        final fleetPresets = segment(label(fleetCard, 'Fleet presets'));
        final fleetCurrent = segment(fleetCurrentLabel);
        expect(
          tester.getSize(moraleCurrent).height,
          tester.getSize(fleetCurrent).height,
        );
        expect(
          tester.getTopLeft(moraleCurrent).dx -
              tester.getTopRight(moralePresets).dx,
          closeTo(
            tester.getTopLeft(fleetPresets).dx -
                tester.getTopRight(fleetCurrent).dx,
            .01,
          ),
        );
        expect(
          tester.getSize(moralePresets).width,
          closeTo(tester.getSize(moraleCurrent).width, .01),
        );

        final moraleSwitcher = find.byKey(
          const Key('morale-brief-group-switcher'),
        );
        final fleetSwitcher = find.byKey(const Key('fleet-summary-switcher'));
        final flat = size == UiDisplaySize.minimal;
        expect(
          tester.getSize(moraleSwitcher).height,
          tester.getSize(fleetSwitcher).height,
        );
        expect(
          tester.getSize(moraleSwitcher).width,
          closeTo(tester.getSize(fleetSwitcher).width, .01),
        );
        expect(
          tester.getSize(moraleSwitcher).height,
          flat ? FlatUnderlineTabs.height : AppSegmentedStyle.compactHeight,
        );
        expect(
          tester.getTopLeft(moralePresets) - tester.getTopLeft(moraleSwitcher),
          tester.getTopLeft(fleetCurrent) - tester.getTopLeft(fleetSwitcher),
        );
        final moraleStyle = tester.widget<Text>(moraleCurrentLabel).style;
        final fleetStyle = tester.widget<Text>(fleetCurrentLabel).style;
        expect(moraleStyle?.fontSize, fleetStyle?.fontSize);
        expect(moraleStyle?.fontWeight, fleetStyle?.fontWeight);
        expect(moraleStyle?.color, fleetStyle?.color);

        if (flat) {
          for (final card in [moraleCard, fleetCard]) {
            expect(
              find.descendant(
                of: card,
                matching: find.byType(FlatUnderlineTabs),
              ),
              findsOneWidget,
            );
          }
          BorderSide underline(Finder area) {
            final decoration =
                tester
                        .widget<DecoratedBox>(
                          find.descendant(
                            of: area,
                            matching: find.byWidgetPredicate((widget) {
                              if (widget is! DecoratedBox) return false;
                              final decoration = widget.decoration;
                              return decoration is BoxDecoration &&
                                  decoration.border is Border;
                            }),
                          ),
                        )
                        .decoration
                    as BoxDecoration;
            return (decoration.border as Border).bottom;
          }

          expect(underline(moraleCurrent), underline(fleetCurrent));
          expect(underline(moraleCurrent).width, 2);
          expect(underline(moralePresets).color, Colors.transparent);
        } else {
          Material segmentMaterial(String key) =>
              tester.widget<Material>(find.byKey(Key(key)));
          final activeMorale = segmentMaterial('morale-brief-group-fleets');
          final activeFleet = segmentMaterial('fleet-summary-selector-1');
          expect(activeMorale.shape, activeFleet.shape);
          expect(activeMorale.color, activeFleet.color);
          expect(
            segmentMaterial('morale-brief-group-presets').color,
            segmentMaterial('fleet-summary-selector-2').color,
          );
          BoxDecoration track(Finder switcher) =>
              tester
                      .widget<DecoratedBox>(
                        find.descendant(
                          of: switcher,
                          matching: find.byWidgetPredicate((widget) {
                            if (widget is! DecoratedBox) return false;
                            final decoration = widget.decoration;
                            return decoration is BoxDecoration &&
                                decoration.borderRadius ==
                                    AppSegmentedStyle.radius(compact: true);
                          }),
                        ),
                      )
                      .decoration
                  as BoxDecoration;
          expect(track(moraleSwitcher), track(fleetSwitcher));
        }

        bool? selected(Finder area, String label) => tester
            .widget<Semantics>(
              find.ancestor(
                of: area,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Semantics && widget.properties.label == label,
                ),
              ),
            )
            .properties
            .selected;
        expect(selected(moraleCurrent, 'Current fleets'), isTrue);
        expect(selected(moralePresets, 'Fleet presets'), isFalse);

        await tester.tap(moralePresets);
        await tester.pumpAndSettle();
        expect(label(moraleCard, _presetName), findsOneWidget);
        expect(selected(moralePresets, 'Fleet presets'), isTrue);
        expect(tester.takeException(), isNull);
        await fixture.finish(tester);
      });
    }
  }

  testWidgets('saved group shows activity colors without an open callback', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    fixture.makeBusy();
    await fixture.load();
    await tester.pumpWidget(fixture.app(width: 220));
    await tester.tap(find.text('编成记录'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(_fleetName), findsNothing);
    final row = find.byKey(const Key('morale-brief-row-preset:work'));
    expect(
      find.descendant(of: row, matching: find.text(_presetName)),
      findsOneWidget,
    );
    final sortie = find.descendant(of: row, matching: find.text('有舰出击'));
    final expedition = find.descendant(of: row, matching: find.text('有舰远征'));
    expect(tester.widget<Text>(sortie).style?.color, const Color(0xffff6f68));
    expect(
      tester.widget<Text>(expedition).style?.color,
      const Color(0xffffcf67),
    );
    expect(find.descendant(of: row, matching: find.text('-')), findsNothing);
    final portrait = find.descendant(
      of: row,
      matching: find.byType(ShipPortrait),
    );
    expect(tester.widget<ShipPortrait>(portrait).ship, isNull);
    expect(
      find.descendant(
        of: row,
        matchRoot: true,
        matching: find.byWidgetPredicate(
          (widget) =>
              (widget is InkResponse && widget.onTap != null) ||
              (widget is GestureDetector && widget.onTap != null) ||
              (widget is Semantics &&
                  (widget.properties.button == true ||
                      widget.properties.selected != null)),
        ),
      ),
      findsNothing,
    );
    await fixture.finish(tester);
  });

  for (final size in UiDisplaySize.values) {
    testWidgets('$size readouts use one font size and center busy states', (
      tester,
    ) async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      await fixture.load();
      await tester.pumpWidget(fixture.app(size: size, width: 220));
      double? fontSize(String value) =>
          tester.widget<Text>(find.text(value)).style?.fontSize;
      final numericSize = fontSize('43');
      expect(numericSize, isNotNull);
      final countdownSize = fontSize('06:00');

      fixture.elapse(const Duration(minutes: 6));
      await tester.pump(const Duration(minutes: 6));
      final readySize = fontSize('已恢复');

      fixture.makeBusy();
      await fixture.port();
      fixture.controller.setTracked('fleet:2', true);
      await tester.pumpWidget(fixture.app(size: size, width: 220));
      final sortieSize = fontSize('出击中');
      final expeditionSize = fontSize('远征中');
      for (final (fleet, name, status) in [
        (1, _fleetName, '出击中'),
        (2, '第二舰队', '远征中'),
      ]) {
        final row = find.byKey(Key('morale-brief-row-fleet:$fleet'));
        final center = tester.getCenter(row).dy;
        expect(tester.getCenter(find.text(name)).dy, closeTo(center, .6));
        expect(tester.getCenter(find.text(status)).dy, closeTo(center, .6));
        if (size == UiDisplaySize.minimal) {
          final backdrop = find.descendant(
            of: row,
            matching: find.byType(FlatPortraitBackdrop),
          );
          expect(tester.getCenter(backdrop).dy, closeTo(center, .6));
        }
      }

      await tester.tap(find.text('编成记录'));
      await tester.pumpAndSettle();
      expect([
        countdownSize,
        readySize,
        sortieSize,
        expeditionSize,
        fontSize('有舰出击'),
        fontSize('有舰远征'),
      ], everyElement(numericSize));
      final mixed = find.byKey(const Key('morale-brief-row-preset:work'));
      final readout = tester
          .getRect(find.text('有舰出击'))
          .expandToInclude(tester.getRect(find.text('有舰远征')));
      final mixedCenter = tester.getCenter(mixed).dy;
      expect(
        tester.getCenter(find.text(_presetName)).dy,
        closeTo(mixedCenter, .6),
      );
      expect(readout.center.dy, closeTo(mixedCenter, .6));
      expect(tester.takeException(), isNull);
      await fixture.finish(tester);
    });
  }

  testWidgets('minimal leaves missing flagship artwork blank', (tester) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await fixture.load();
    await tester.pumpWidget(fixture.app(size: UiDisplaySize.minimal));
    await tester.tap(find.text('编成记录'));
    await tester.pumpAndSettle();

    expect(find.text(_presetName), findsOneWidget);
    expect(find.byType(FlatPortraitBackdrop), findsNothing);
    expect(find.byType(ShipPortrait), findsNothing);
    await fixture.finish(tester);
  });

  for (final size in UiDisplaySize.values) {
    testWidgets('$size applies every combination of the four row fields', (
      tester,
    ) async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      await fixture.load();
      final row = find.byKey(const Key('morale-brief-row-fleet:1'));
      final selected = <String>[];
      for (var mask = 15; mask >= 0; mask--) {
        final portrait = (mask & 1) != 0;
        final name = (mask & 2) != 0;
        final morale = (mask & 4) != 0;
        final countdown = (mask & 8) != 0;
        await tester.pumpWidget(
          fixture.app(
            size: size,
            width: 220,
            textScale: 1.6,
            showPortrait: portrait,
            showFleetName: name,
            showMinimumMorale: morale,
            showCountdown: countdown,
            onOpenTeam: selected.add,
          ),
        );
        expect(tester.takeException(), isNull, reason: 'fields $mask');
        expect(find.text('士气简报'), findsOneWidget);
        expect(find.byType(ShipPortrait), findsNWidgets(portrait ? 1 : 0));
        expect(
          find.byType(FlatPortraitBackdrop),
          findsNWidgets(portrait && size.isMinimal ? 1 : 0),
        );
        expect(find.text(_fleetName), findsNWidgets(name ? 1 : 0));
        expect(find.text('43'), findsNWidgets(morale ? 1 : 0));
        expect(find.text('06:00'), findsNWidgets(countdown ? 1 : 0));
        expect(row, findsNWidgets(mask == 0 ? 0 : 1));
        if (mask == 8 || mask == 4) {
          final metric = find.text(mask == 8 ? '06:00' : '43');
          expect(
            tester.getCenter(metric).dy,
            closeTo(tester.getCenter(row).dy, .6),
          );
          expect(
            tester.getTopRight(metric).dx,
            greaterThan(tester.getRect(row).center.dx),
          );
          await tester.tap(row);
        }
      }
      expect(selected, ['fleet:1', 'fleet:1']);
      await fixture.finish(tester);
    });
  }

  testWidgets('busy labels remain available with either morale readout', (
    tester,
  ) async {
    final fixture = _Fixture()..makeBusy();
    addTearDown(fixture.dispose);
    await fixture.load();
    for (final (morale, countdown) in [
      (true, false),
      (false, true),
      (false, false),
    ]) {
      await tester.pumpWidget(
        fixture.app(
          size: UiDisplaySize.minimal,
          width: 600,
          showMinimumMorale: morale,
          showCountdown: countdown,
        ),
      );
      final visible = morale || countdown ? findsOneWidget : findsNothing;
      expect(find.text('出击中'), visible);
      expect(find.text('远征中'), visible);
      expect(find.text('有舰出击'), visible);
      expect(find.text('有舰远征'), visible);
    }
    await fixture.finish(tester);
  });

  testWidgets('empty presets distinguish awaiting capture from an empty list', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    fixture.state = fixture.state.copyWith(fleetPresets: const []);
    await fixture.port();
    await tester.pumpWidget(fixture.app());
    await tester.tap(find.text('编成记录'));
    await tester.pumpAndSettle();
    expect(find.text('打开游戏里的「编成记录」读取名单。'), findsOneWidget);

    await fixture.accept('/kcsapi/api_get_member/preset_deck', {});
    await tester.pumpAndSettle();
    expect(find.text('没有已保存的编成'), findsOneWidget);
    await fixture.finish(tester);
  });

  testWidgets(
    'only tracked teams appear and switching tracking updates the card',
    (tester) async {
      final fixture = _Fixture();
      addTearDown(fixture.dispose);
      await fixture.load(track: false);
      await tester.pumpWidget(fixture.app(width: 220));
      final fleet = find.byKey(const Key('morale-brief-row-fleet:1'));
      final preset = find.byKey(const Key('morale-brief-row-preset:work'));
      expect(find.text('在士气速查中开启「提醒此队」后显示。'), findsOneWidget);
      expect(fleet, findsNothing);
      expect(preset, findsNothing);

      fixture.controller.setTracked('preset:work', true);
      await tester.pump();
      expect(preset, findsOneWidget);
      expect(fleet, findsNothing);

      await tester.pumpWidget(fixture.app(width: 600));
      expect(preset, findsOneWidget);
      expect(fleet, findsNothing);
      fixture.controller.setTracked('fleet:1', true);
      await tester.pump();
      expect(fleet, findsOneWidget);
      fixture.controller.setTracked('preset:work', false);
      await tester.pump();
      expect(preset, findsNothing);
      expect(fleet, findsOneWidget);
      await fixture.finish(tester);
    },
  );

  testWidgets('morale keeps rising after reaching a lower reminder threshold', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await fixture.load();
    fixture.controller.setThreshold('fleet:1', 46);
    await tester.pumpWidget(fixture.app(size: UiDisplaySize.minimal));
    expect(find.text('43'), findsOneWidget);
    expect(find.text('03:00'), findsOneWidget);

    fixture.elapse(const Duration(minutes: 3));
    await tester.pump(const Duration(minutes: 3));
    expect(find.text('46'), findsOneWidget);
    expect(find.text('已恢复'), findsOneWidget);

    fixture.elapse(const Duration(minutes: 3));
    await tester.pump(const Duration(minutes: 3));
    expect(find.text('49'), findsOneWidget);
    expect(find.text('46'), findsNothing);
    expect(find.text('已恢复'), findsOneWidget);
    await fixture.finish(tester);
  });

  testWidgets('visible estimates tick and refresh after workspace return', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await fixture.load();
    await tester.pumpWidget(fixture.app());
    expect(find.text('06:00'), findsOneWidget);
    fixture.elapse(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('05:59'), findsOneWidget);

    final projectionsBeforeHidden = fixture.clockReads;
    await tester.pumpWidget(fixture.app(workspaceActive: false));
    final projectionsAfterHide = fixture.clockReads;
    expect(projectionsAfterHide, greaterThanOrEqualTo(projectionsBeforeHidden));
    fixture.elapse(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.clockReads, projectionsAfterHide);
    await tester.pumpWidget(fixture.app(tickerEnabled: false));
    final projectionsWhileDisabled = fixture.clockReads;
    fixture.elapse(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.clockReads, projectionsWhileDisabled);
    await tester.pumpWidget(fixture.app());
    expect(find.text('05:57'), findsOneWidget);

    await tester.pumpWidget(fixture.app(collapsed: true));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('morale-brief-row-fleet:1')), findsNothing);
    expect(find.text('当前舰队'), findsNothing);
    final projectionsAfterCollapse = fixture.clockReads;
    fixture.elapse(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.clockReads, projectionsAfterCollapse);
    expect(find.text('05:56'), findsNothing);

    await tester.pumpWidget(fixture.app());
    expect(find.text('05:56'), findsOneWidget);
    await fixture.finish(tester);
  });

  testWidgets('wide card compares both groups and handles large English text', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    fixture.makeBusy();
    await fixture.load();
    await tester.pumpWidget(fixture.app(width: 600));
    final preset = find.byKey(const Key('morale-brief-row-preset:work'));
    final fleet = find.byKey(const Key('morale-brief-row-fleet:1'));
    expect(tester.getTopLeft(preset).dx, lessThan(tester.getTopLeft(fleet).dx));
    expect(tester.getTopLeft(preset).dy, tester.getTopLeft(fleet).dy);

    await tester.pumpWidget(
      fixture.app(width: 220, locale: const Locale('en'), textScale: 1.6),
    );
    await tester.tap(find.text('Fleet presets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ships on sortie'), findsOneWidget);
    expect(find.text('Ships away'), findsOneWidget);
    await fixture.finish(tester);
  });

  testWidgets('narrow minimal collapse shows only the tappable header', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await fixture.load();
    var toggles = 0;
    await tester.pumpWidget(
      fixture.app(
        size: UiDisplaySize.minimal,
        width: 220,
        collapsed: true,
        onToggle: () => toggles++,
      ),
    );

    final collapse = find.byKey(const Key('morale-brief-collapse'));
    expect(find.text('士气简报'), findsOneWidget);
    expect(
      find.byKey(const Key('morale-brief-collapsed-summary')),
      findsNothing,
    );
    expect(find.text(_fleetName), findsNothing);
    expect(find.text('06:00'), findsNothing);
    await tester.tap(collapse);
    expect(toggles, 1);
    expect(tester.takeException(), isNull);
    await fixture.finish(tester);
  });
}

final class _Fixture {
  _Fixture() {
    controller = MoraleLookupController(
      accountSession: session,
      stateProvider: () => state,
      waitForGameState: () async {},
      onRecovery: (_) {},
      onClearTeam: (_) {},
      clock: () {
        clockReads++;
        return now;
      },
    );
  }

  final session = AccountSession(initialMemberId: 101);
  late final MoraleLookupController controller;
  DateTime now = DateTime.utc(2026, 12, 12);
  int clockReads = 0;
  GameState state = const GameState(
    memberId: 101,
    hasPortData: true,
    hasLiveFleetPresets: true,
    fleets: [
      Fleet(id: 1, name: _fleetName, shipIds: [-1, 2, 1]),
    ],
    fleetPresets: [
      FleetPreset(
        slot: 1,
        name: _presetName,
        shipIds: [99, 1, 2],
        trackingId: 'work',
      ),
    ],
    ships: {
      1: OwnedShip(id: 1, masterId: 126, level: 99),
      2: OwnedShip(id: 2, masterId: 91, level: 99),
    },
    masterShips: {91: _flagship, 126: _otherShip},
  );

  void elapse(Duration duration) => now = now.add(duration);

  void makeBusy() {
    state = state.copyWith(
      combatState: const CombatState(isActive: true, sortieFleetId: 1),
      fleets: const [
        Fleet(id: 1, name: _fleetName, shipIds: [2]),
        Fleet(
          id: 2,
          name: '第二舰队',
          shipIds: [1],
          mission: FleetMission(state: 1, missionId: 5),
        ),
      ],
    );
  }

  Future<void> load({bool track = true}) async {
    await accept('/kcsapi/api_get_member/preset_deck', {});
    await port();
    if (track) {
      for (final team in controller.teams) {
        controller.setTracked(team.id, true);
      }
    }
  }

  Future<void> port() => accept('/kcsapi/api_port/port', {
    'api_ship': [
      {'api_id': 1, 'api_cond': 43},
      {'api_id': 2, 'api_cond': 49},
    ],
  });

  Future<void> accept(String path, Object data) async {
    controller.accept(
      CapturedApiEvent(
        path: path,
        responseBody: jsonEncode({'api_result': 1, 'api_data': data}),
        source: CaptureSource.manual,
        capturedAt: now,
      ),
    );
    await controller.idle;
  }

  Widget app({
    UiDisplaySize size = UiDisplaySize.normal,
    double width = 280,
    bool collapsed = false,
    bool showPortrait = true,
    bool showFleetName = true,
    bool showMinimumMorale = true,
    bool showCountdown = true,
    bool workspaceActive = true,
    bool tickerEnabled = true,
    VoidCallback? onToggle,
    Locale locale = const Locale('zh'),
    double textScale = 1,
    GameStateController? fleetReference,
    ValueChanged<String>? onOpenTeam,
  }) {
    final morale = MoraleBriefCard(
      state: state,
      controller: controller,
      uiSize: size,
      collapsed: collapsed,
      showPortrait: showPortrait,
      showFleetName: showFleetName,
      showMinimumMorale: showMinimumMorale,
      showCountdown: showCountdown,
      onToggle: onToggle,
      workspaceActive: workspaceActive,
      onOpenTeam: onOpenTeam,
    );
    return MaterialApp(
      theme: ThemeData.dark(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(
        body: TickerMode(
          enabled: tickerEnabled,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: fleetReference == null
                    ? morale
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          morale,
                          PanelStyleScope(
                            style: size == UiDisplaySize.minimal
                                ? PanelStyle.flat
                                : PanelStyle.card,
                            child: FleetSummaryCard(
                              controller: fleetReference,
                              collapsed: false,
                              onToggleCollapse: () {},
                              onOpenFleet: (_) {},
                              visible: const {},
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.interruptCaptureContinuity();
  }

  void dispose() {
    controller.dispose();
    session.dispose();
  }
}

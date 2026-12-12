import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/fleet/ship_portrait.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_page.dart';

const _presetsTab = Key('morale-group-presets');
const _fleetsTab = Key('morale-group-fleets');
const _longTeamName = '演习和海域周回同时使用的很长很长很长很长很长编成名称';
const _fubuki = MasterShip(id: 91, name: '吹雪改二', shipTypeId: 2);
const _ships = <MoraleLookupShipView>[
  MoraleLookupShipView(
    id: 1,
    master: _fubuki,
    level: 70,
    morale: 43,
    remaining: Duration(minutes: 3),
  ),
  MoraleLookupShipView(
    id: 2,
    master: _fubuki,
    level: 70,
    morale: 49,
    remaining: Duration.zero,
  ),
  MoraleLookupShipView(
    id: 3,
    master: _fubuki,
    level: 70,
    morale: 49,
    remaining: Duration.zero,
  ),
  MoraleLookupShipView(
    id: 4,
    master: _fubuki,
    level: 70,
    morale: 49,
    remaining: Duration.zero,
  ),
  MoraleLookupShipView(
    id: 5,
    master: _fubuki,
    level: 70,
    morale: 49,
    remaining: Duration.zero,
  ),
  MoraleLookupShipView(
    id: 6,
    master: _fubuki,
    level: 70,
    morale: 49,
    remaining: Duration.zero,
  ),
];
const _teams = <MoraleLookupTeamView>[
  MoraleLookupTeamView(
    id: 'preset:7',
    name: _longTeamName,
    isPreset: true,
    tracked: true,
    threshold: 46,
    minimumMorale: 43,
    remaining: Duration(minutes: 3),
    activity: MoraleLookupActivity.idle,
    ships: _ships,
  ),
  MoraleLookupTeamView(
    id: 'fleet:2',
    name: '第2舰队',
    isPreset: false,
    tracked: false,
    threshold: 49,
    minimumMorale: 49,
    remaining: Duration.zero,
    activity: MoraleLookupActivity.expedition,
    ships: _ships,
  ),
  MoraleLookupTeamView(
    id: 'fleet:3',
    name: '第3舰队',
    isPreset: false,
    tracked: false,
    threshold: 46,
    minimumMorale: 43,
    remaining: Duration(minutes: 3),
    activity: MoraleLookupActivity.sortie,
    ships: _ships,
  ),
];

void main() {
  for (final size in const [
    Size(390, 844),
    Size(844, 390),
    Size(768, 1024),
    Size(1024, 768),
  ]) {
    testWidgets('morale list and one-column roster at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_page());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('morale-ship-headers')), findsOneWidget);
      final row1 = find.byKey(const Key('morale-ship-row-1'));
      final row2 = find.byKey(const Key('morale-ship-row-2'));
      final portrait = find.descendant(
        of: row1,
        matching: find.byType(ShipPortrait),
      );
      final portraitSize = tester.getSize(portrait);
      expect(portraitSize.height, 51);
      if (size.width == 390) {
        expect(portraitSize.width, inExclusiveRange(78, 117));
      } else {
        expect(portraitSize.width, 117);
      }
      expect(tester.getTopLeft(row1).dx, tester.getTopLeft(row2).dx);
      expect(tester.getTopLeft(row1).dy, lessThan(tester.getTopLeft(row2).dy));
      final shipName = find.descendant(of: row1, matching: find.text('吹雪改二'));
      final shipLevel = find.descendant(
        of: row1,
        matching: find.text('Lv. 70'),
      );
      final nameSize = tester.widget<Text>(shipName).style?.fontSize;
      expect(nameSize, greaterThan(12));
      expect(tester.widget<Text>(shipLevel).style?.fontSize, greaterThan(9));
      expect(
        tester.getTopLeft(shipLevel).dy - tester.getBottomLeft(shipName).dy,
        3,
      );
      final shipType = find.descendant(
        of: row1,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              const ['駆逐艦', '驱逐舰', '驅逐艦'].contains(widget.data),
        ),
      );
      for (final text in [
        shipType,
        find.byKey(const Key('morale-ship-morale-1')),
        find.byKey(const Key('morale-ship-time-1')),
        find.byKey(const Key('morale-ship-time-2')),
      ]) {
        expect(tester.widget<Text>(text).style?.fontSize, nameSize);
      }
      final presets = find.byKey(_presetsTab);
      final fleets = find.byKey(_fleetsTab);
      final teamHeaders = find.byKey(const Key('morale-team-headers'));
      expect(
        find.descendant(of: presets, matching: find.text('编成记录')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fleets, matching: find.text('当前舰队')),
        findsOneWidget,
      );
      expect(tester.getTopLeft(presets).dy, tester.getTopLeft(fleets).dy);
      expect(
        tester.getTopLeft(presets).dx,
        lessThan(tester.getTopLeft(fleets).dx),
      );
      expect(
        tester.getBottomLeft(presets).dy,
        lessThanOrEqualTo(tester.getTopLeft(teamHeaders).dy),
      );

      Finder heading(Finder group, String label) =>
          find.descendant(of: group, matching: find.text(label));
      final teamHeadingStyle = tester
          .widget<Text>(heading(teamHeaders, '编队'))
          .style!;
      for (final label in [heading(presets, '编成记录'), heading(fleets, '当前舰队')]) {
        expect(
          tester.widget<Text>(label).style?.fontSize,
          teamHeadingStyle.fontSize,
        );
      }
      final shipHeaders = find.byKey(const Key('morale-ship-headers'));
      for (final label in [
        heading(teamHeaders, '恢复倒计时'),
        for (final name in ['舰娘', if (size.width != 390) '舰种', '士气', '恢复倒计时'])
          heading(shipHeaders, name),
      ]) {
        final style = tester.widget<Text>(label).style!;
        expect(style.fontSize, teamHeadingStyle.fontSize);
        expect(style.color, teamHeadingStyle.color);
        expect(style.fontWeight, teamHeadingStyle.fontWeight);
      }
      final summary = find.byKey(const Key('morale-selected-summary'));
      for (final text in [
        for (final label in ['最低士气', '恢复倒计时'])
          find.descendant(of: summary, matching: find.text(label)),
        find.byKey(const Key('morale-selected-morale')),
        find.byKey(const Key('morale-selected-time')),
      ]) {
        expect(tester.widget<Text>(text).style?.fontSize, nameSize);
      }
      final name = find.byKey(const Key('morale-selected-name'));
      expect(tester.widget<Text>(name).overflow, TextOverflow.ellipsis);
      expect(_text(tester, 'morale-selected-morale'), '43');
      expect(_text(tester, 'morale-selected-time'), '03:00');
      expect(_text(tester, 'morale-team-time-preset:7'), '03:00');
      expect(_text(tester, 'morale-ship-time-1'), '03:00');
      expect(_text(tester, 'morale-ship-time-2'), '已恢复');

      final presetRow = find.byKey(const Key('morale-team-preset:7'));
      final fleetRow = find.byKey(const Key('morale-team-fleet:2'));
      expect(presetRow, findsOneWidget);
      expect(fleetRow, findsNothing);
      await _switchGroup(tester, _fleetsTab);
      expect(presetRow, findsNothing);
      expect(fleetRow, findsOneWidget);
      expect(_text(tester, 'morale-selected-name'), '第2舰队');
      await _switchGroup(tester, _presetsTab);
      expect(presetRow, findsOneWidget);
      expect(fleetRow, findsNothing);
      expect(_text(tester, 'morale-selected-name'), _longTeamName);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the narrow roster keeps a name column with larger text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_page(textScaler: const TextScaler.linear(1.25)));
    await tester.pumpAndSettle();

    final row = find.byKey(const Key('morale-ship-row-1'));
    final portrait = find.descendant(
      of: row,
      matching: find.byType(ShipPortrait),
    );
    final name = find.descendant(of: row, matching: find.text('吹雪改二'));
    expect(tester.getSize(portrait).height, 51);
    expect(tester.getSize(portrait).width, lessThan(78));
    expect(tester.getSize(name).width, greaterThan(30));
    expect(_text(tester, 'morale-ship-time-1'), '03:00');
    expect(_text(tester, 'morale-ship-time-2'), '已恢复');
    expect(tester.takeException(), isNull);
  });

  testWidgets('activity hides the left timer and uses a dash in the roster', (
    tester,
  ) async {
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    await _switchGroup(tester, _fleetsTab);

    for (final (id, activity, color) in [
      ('fleet:2', '远征中', const Color(0xffffcf67)),
      ('fleet:3', '出击中', const Color(0xffff6f68)),
    ]) {
      expect(find.byKey(Key('morale-team-time-$id')), findsNothing);
      final left = find.descendant(
        of: find.byKey(Key('morale-team-$id')),
        matching: find.text(activity),
      );
      expect(tester.widget<Text>(left).style?.color, color);
      await tester.tap(find.byKey(Key('morale-team-$id')));
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-morale'), activity);
      expect(_textColor(tester, 'morale-selected-morale'), color);
      expect(_text(tester, 'morale-selected-time'), '-');
      expect(_text(tester, 'morale-ship-morale-1'), activity);
      expect(_textColor(tester, 'morale-ship-morale-1'), color);
      expect(_text(tester, 'morale-ship-time-1'), '-');
    }
  });

  for (final size in const [Size(320, 500), Size(390, 292), Size(844, 245)]) {
    testWidgets('saved team marks its busy members independently at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const onExpedition = MoraleLookupShipView(
        id: 1,
        master: _fubuki,
        level: 70,
        morale: null,
        remaining: null,
        activity: MoraleLookupActivity.expedition,
      );
      await tester.pumpWidget(
        _page(
          textScaler: size.width == 320 ? const TextScaler.linear(1.25) : null,
          teams: [
            MoraleLookupTeamView(
              id: 'preset:mixed',
              name: _longTeamName,
              isPreset: true,
              tracked: true,
              threshold: 46,
              minimumMorale: null,
              remaining: null,
              activity: MoraleLookupActivity.sortie,
              ships: [
                onExpedition,
                const MoraleLookupShipView(
                  id: 2,
                  master: _fubuki,
                  level: 73,
                  morale: null,
                  remaining: null,
                  activity: MoraleLookupActivity.sortie,
                ),
                _ships[2],
              ],
            ),
            const MoraleLookupTeamView(
              id: 'preset:expedition',
              name: '远征编成',
              isPreset: true,
              tracked: false,
              threshold: 46,
              minimumMorale: null,
              remaining: null,
              activity: MoraleLookupActivity.expedition,
              ships: [onExpedition],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('morale-team-time-preset:mixed')),
        findsNothing,
      );
      final mixedLeft = find.byKey(const Key('morale-team-preset:mixed'));
      final leftSortie = find.descendant(
        of: mixedLeft,
        matching: find.text('有舰出击'),
      );
      final leftExpedition = find.descendant(
        of: mixedLeft,
        matching: find.text('有舰远征'),
      );
      expect(
        tester.widget<Text>(leftSortie).style?.color,
        const Color(0xffff6f68),
      );
      expect(
        tester.widget<Text>(leftExpedition).style?.color,
        const Color(0xffffcf67),
      );
      final sortieBounds = tester.getRect(leftSortie);
      final expeditionBounds = tester.getRect(leftExpedition);
      if (size.width < 800) {
        expect(sortieBounds.bottom, lessThanOrEqualTo(expeditionBounds.top));
        expect(sortieBounds.right, closeTo(expeditionBounds.right, 0.1));
      } else {
        expect(sortieBounds.top, closeTo(expeditionBounds.top, 0.1));
        expect(sortieBounds.right, lessThan(expeditionBounds.left));
      }
      final name = find.descendant(
        of: mixedLeft,
        matching: find.text(_longTeamName),
      );
      expect(tester.getRect(name).right, lessThan(expeditionBounds.left));
      expect(_text(tester, 'morale-selected-morale'), '有舰出击');
      expect(_text(tester, 'morale-selected-time'), '-');
      expect(_text(tester, 'morale-ship-morale-1'), '远征中');
      expect(
        _textColor(tester, 'morale-ship-morale-1'),
        const Color(0xffffcf67),
      );
      expect(_text(tester, 'morale-ship-time-1'), '-');
      expect(_text(tester, 'morale-ship-morale-2'), '出击中');
      expect(
        _textColor(tester, 'morale-ship-morale-2'),
        const Color(0xffff6f68),
      );
      expect(_text(tester, 'morale-ship-time-2'), '-');
      expect(_text(tester, 'morale-ship-morale-3'), '49');
      expect(_text(tester, 'morale-ship-time-3'), '已恢复');

      final expedition = find.byKey(const Key('morale-team-preset:expedition'));
      expect(
        find.descendant(of: expedition, matching: find.text('远征中')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: expedition, matching: find.text('有舰出击')),
        findsNothing,
      );
      await tester.ensureVisible(expedition);
      await tester.tap(expedition);
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-morale'), '远征中');
      expect(
        _textColor(tester, 'morale-selected-morale'),
        const Color(0xffffcf67),
      );
      expect(_text(tester, 'morale-selected-time'), '-');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reminder and valid edited threshold target the selected team', (
    tester,
  ) async {
    final toggles = <(String, bool)>[];
    final thresholds = <(String, int)>[];
    await tester.pumpWidget(
      _page(
        onTrack: (id, tracked) => toggles.add((id, tracked)),
        onThreshold: (id, value) => thresholds.add((id, value)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('morale-track-switch')));
    await tester.pumpAndSettle();
    expect(toggles, [('preset:7', false)]);
    await _switchGroup(tester, _fleetsTab);
    await tester.tap(find.byKey(const Key('morale-team-fleet:2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('morale-track-switch')));
    await tester.pumpAndSettle();
    expect(toggles.last, ('fleet:2', true));

    await tester.tap(find.byKey(const Key('morale-edit-threshold')));
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('morale-threshold-input'));
    final apply = find.byKey(const Key('morale-apply-threshold'));
    await tester.enterText(input, '50');
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(thresholds, isEmpty);
    await tester.enterText(input, '44');
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(thresholds, [('fleet:2', 44)]);
  });

  testWidgets('remembers selections per group and as snapshots reorder', (
    tester,
  ) async {
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    await _switchGroup(tester, _fleetsTab);
    await tester.tap(find.byKey(const Key('morale-team-fleet:3')));
    await tester.pumpAndSettle();

    await _switchGroup(tester, _presetsTab);
    expect(_text(tester, 'morale-selected-name'), _longTeamName);
    await _switchGroup(tester, _fleetsTab);
    expect(_text(tester, 'morale-selected-name'), '第3舰队');

    await tester.pumpWidget(_page(teams: _teams.reversed.toList()));
    await tester.pumpAndSettle();
    expect(_text(tester, 'morale-selected-name'), '第3舰队');

    await tester.pumpWidget(_page(teams: [_teams.first, _teams[1]]));
    await tester.pumpAndSettle();
    expect(_text(tester, 'morale-selected-name'), '第2舰队');
  });

  testWidgets(
    'a requested team opens once per request and stays account scoped',
    (tester) async {
      Widget target({int memberId = 101, int request = 1}) => _page(
        memberId: memberId,
        initialTeamId: 'fleet:3',
        openTeamRequest: request,
      );
      await tester.pumpWidget(target());
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-name'), '第3舰队');
      expect(find.byKey(const Key('morale-team-preset:7')), findsNothing);

      await tester.tap(find.byKey(const Key('morale-team-fleet:2')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(target());
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-name'), '第2舰队');

      await tester.pumpWidget(target(request: 2));
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-name'), '第3舰队');

      await tester.pumpWidget(target(memberId: 102, request: 2));
      await tester.pumpAndSettle();
      expect(_text(tester, 'morale-selected-name'), _longTeamName);
      await _switchGroup(tester, _fleetsTab);
      expect(_text(tester, 'morale-selected-name'), '第2舰队');
    },
  );

  for (final (locale, presets, fleets, heading) in [
    (const Locale('zh'), '编成记录', '当前舰队', '编队'),
    (const Locale('en'), 'Fleet presets', 'Current fleets', 'Teams'),
  ]) {
    testWidgets('320dp ${locale.languageCode} group labels follow large text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final headers = find.byKey(const Key('morale-team-headers'));
      final headingText = find.descendant(
        of: headers,
        matching: find.text(heading),
      );

      for (final scale in [1.0, 1.6]) {
        await tester.pumpWidget(
          _page(locale: locale, textScaler: TextScaler.linear(scale)),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final headingSize = _effectiveFontSize(tester, headingText);
        expect(headingSize, closeTo(13 * scale, .1));
        for (final (key, label) in [
          (_presetsTab, presets),
          (_fleetsTab, fleets),
        ]) {
          final tab = find.byKey(key);
          final text = find.descendant(of: tab, matching: find.text(label));
          expect(_effectiveFontSize(tester, text), closeTo(headingSize, .1));
          expect(
            tester.getBottomLeft(tab).dy,
            lessThanOrEqualTo(tester.getTopLeft(headers).dy),
          );
        }
      }
      await _switchGroup(tester, _fleetsTab);
      expect(_text(tester, 'morale-selected-name'), '第2舰队');
    });
  }

  testWidgets('reveals a requested late preset after hydration and resize', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final saved = List.generate(
      28,
      (index) => MoraleLookupTeamView(
        id: 'preset:saved-$index',
        name: '编成 ${index + 1}',
        isPreset: true,
        tracked: false,
        threshold: 49,
        minimumMorale: 46,
        remaining: const Duration(minutes: 3),
        activity: MoraleLookupActivity.idle,
        ships: const [],
      ),
    );
    final target = saved.last;
    final row = find.byKey(Key('morale-team-${target.id}'));
    Widget detail(List<MoraleLookupTeamView> teams, {int request = 1}) => _page(
      memberId: 101,
      teams: teams,
      initialTeamId: target.id,
      openTeamRequest: request,
    );

    await tester.pumpWidget(detail([_teams[1]]));
    await tester.pumpAndSettle();
    expect(_text(tester, 'morale-selected-name'), '第2舰队');

    await tester.pumpWidget(detail([_teams[1], ...saved]));
    await tester.pumpAndSettle();
    expect(_text(tester, 'morale-selected-name'), target.name);
    expect(row.hitTestable(), findsOneWidget);

    tester.view.physicalSize = const Size(390, 310);
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsOneWidget);

    final teamList = find.ancestor(of: row, matching: find.byType(ListView));
    await tester.drag(teamList, const Offset(0, 220));
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsNothing);
    expect(_text(tester, 'morale-selected-name'), target.name);

    await tester.pumpWidget(detail([_teams[1], ...saved], request: 2));
    await tester.pumpAndSettle();
    expect(row.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unconfigured team opens the threshold editor at 49', (
    tester,
  ) async {
    const state = GameState(
      memberId: 101,
      hasPortData: true,
      fleets: [
        Fleet(id: 1, name: '测试舰队', shipIds: [1]),
      ],
      ships: {1: OwnedShip(id: 1, masterId: 91, level: 70)},
      masterShips: {91: _fubuki},
    );
    final session = AccountSession(initialMemberId: 101);
    final now = DateTime.utc(2026, 12, 12);
    final controller = MoraleLookupController(
      accountSession: session,
      stateProvider: () => state,
      waitForGameState: () async {},
      onRecovery: (_) {},
      onClearTeam: (_) {},
      clock: () => now,
    );
    addTearDown(() {
      controller.dispose();
      session.dispose();
    });
    controller.accept(
      CapturedApiEvent(
        path: '/kcsapi/api_port/port',
        responseBody:
            '{"api_result":1,"api_data":{"api_ship":[{"api_id":1,"api_cond":43}]}}',
        source: CaptureSource.manual,
        capturedAt: now,
      ),
    );
    await controller.idle;
    await tester.pumpWidget(_page(teams: controller.teams));
    await tester.pumpAndSettle();
    await _switchGroup(tester, _fleetsTab);
    expect(_text(tester, 'morale-selected-time'), '06:00');
    final edit = find.byKey(const Key('morale-edit-threshold'));
    expect(
      find.descendant(of: edit, matching: find.text('49')),
      findsOneWidget,
    );
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('morale-threshold-input')),
          )
          .initialValue,
      '49',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'shows the game preset loading help in a small English workspace',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 245);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _page(
          teams: [_teams[1]],
          locale: const Locale('en'),
          presetsLoaded: false,
          textScaler: const TextScaler.linear(1.25),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await _switchGroup(tester, _presetsTab);
      expect(
        find
            .text('Open Fleet Presets in the game to load the list.')
            .hitTestable(),
        findsOneWidget,
      );
      await _switchGroup(tester, _fleetsTab);
      expect(_text(tester, 'morale-selected-morale'), 'Expedition');
      expect(
        tester
            .widget<Text>(find.byKey(const Key('morale-selected-morale')))
            .style
            ?.fontSize,
        14,
      );
      expect(_text(tester, 'morale-selected-time'), '-');
    },
  );
}

Future<void> _switchGroup(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

String? _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data;

double _effectiveFontSize(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final transform = paragraph.getTransformTo(null);
  final start = MatrixUtils.transformPoint(transform, Offset.zero);
  final end = MatrixUtils.transformPoint(transform, const Offset(0, 1));
  return paragraph.textScaler.scale(
        tester.widget<Text>(text).style!.fontSize!,
      ) *
      (end - start).distance;
}

Color? _textColor(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).style?.color;

Widget _page({
  List<MoraleLookupTeamView> teams = _teams,
  Locale locale = const Locale('zh'),
  TextScaler? textScaler,
  bool presetsLoaded = true,
  int memberId = 0,
  String? initialTeamId,
  int openTeamRequest = 0,
  void Function(String, bool)? onTrack,
  void Function(String, int)? onThreshold,
}) => MaterialApp(
  locale: locale,
  builder: textScaler == null
      ? null
      : (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: MoraleLookupPage(
      state: GameState(
        memberId: memberId,
        masterShipTypes: const {2: MasterShipType(id: 2, name: '駆逐艦')},
      ),
      teams: teams,
      presetsLoaded: presetsLoaded,
      initialTeamId: initialTeamId,
      openTeamRequest: openTeamRequest,
      onTrackChanged: onTrack ?? (_, _) {},
      onThresholdChanged: onThreshold ?? (_, _) {},
    ),
  ),
);

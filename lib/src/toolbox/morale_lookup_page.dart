import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollDirection;
import 'package:flutter/services.dart';

import '../fleet/ship_portrait.dart';
import '../fleet/ship_status_style.dart';
import '../game_state/game_state.dart';
import '../layout/briefing_tabs.dart';
import '../layout/flat_text_toggle.dart';
import '../localization/game_name_localizations.dart';
import '../theme/app_palette.dart';
import 'morale_lookup_strings.dart';

enum MoraleLookupActivity { idle, sortie, expedition }

@immutable
class MoraleLookupTeamView {
  const MoraleLookupTeamView({
    required this.id,
    required this.name,
    required this.isPreset,
    required this.tracked,
    required this.threshold,
    required this.minimumMorale,
    required this.remaining,
    required this.activity,
    required this.ships,
  });

  final String id;
  final String name;
  final bool isPreset;
  final bool tracked;
  final int threshold;
  final int? minimumMorale;
  final Duration? remaining;
  final MoraleLookupActivity activity;
  final List<MoraleLookupShipView> ships;

  bool get _partialActivity =>
      isPreset &&
      activity != MoraleLookupActivity.idle &&
      ships.any((ship) => ship.activity != activity);

  bool get _hasMixedActivities =>
      isPreset &&
      ships.any((ship) => ship.activity == MoraleLookupActivity.sortie) &&
      ships.any((ship) => ship.activity == MoraleLookupActivity.expedition);
}

@immutable
class MoraleLookupShipView {
  const MoraleLookupShipView({
    required this.id,
    required this.master,
    required this.level,
    required this.morale,
    required this.remaining,
    this.activity = MoraleLookupActivity.idle,
  });

  final int id;
  final MasterShip? master;
  final int? level;
  final int? morale;
  final Duration? remaining;
  final MoraleLookupActivity activity;
}

class MoraleLookupPage extends StatefulWidget {
  const MoraleLookupPage({
    super.key,
    required this.state,
    required this.teams,
    required this.presetsLoaded,
    required this.onTrackChanged,
    required this.onThresholdChanged,
    this.initialTeamId,
    this.openTeamRequest,
  });

  final GameState state;
  final List<MoraleLookupTeamView> teams;
  final bool presetsLoaded;
  final void Function(String, bool) onTrackChanged;
  final void Function(String, int) onThresholdChanged;
  final String? initialTeamId;
  final int? openTeamRequest;

  @override
  State<MoraleLookupPage> createState() => _MoraleLookupPageState();
}

class _MoraleLookupPageState extends State<MoraleLookupPage> {
  bool? _showPresets;
  final _selectedIds = <bool, String>{};
  String? _pendingTeamId;
  String? _revealTeamId;
  late final _revealTeamKey = GlobalKey();
  (BoxConstraints, double, int)? _lastRevealLayout;

  @override
  void initState() {
    super.initState();
    _pendingTeamId = widget.initialTeamId;
    _selectRequestedTeam();
  }

  @override
  void didUpdateWidget(covariant MoraleLookupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.memberId != widget.state.memberId) {
      _showPresets = null;
      _selectedIds.clear();
      _pendingTeamId = null;
      _revealTeamId = null;
      return;
    }
    if (oldWidget.openTeamRequest != widget.openTeamRequest ||
        oldWidget.initialTeamId != widget.initialTeamId) {
      _pendingTeamId = widget.initialTeamId;
    }
    _selectRequestedTeam();
  }

  void _selectRequestedTeam() {
    final id = _pendingTeamId;
    if (id == null) return;
    for (final team in widget.teams) {
      if (team.id != id) continue;
      _showPresets = team.isPreset;
      _selectedIds[team.isPreset] = id;
      _pendingTeamId = null;
      _revealTeamId = id;
      _lastRevealLayout = null;
      return;
    }
  }

  void _revealOpenedTeam(
    BuildContext context,
    BoxConstraints constraints,
    List<MoraleLookupTeamView> teams,
  ) {
    final id = _revealTeamId;
    if (id == null) return;
    final index = teams.indexWhere((team) => team.id == id);
    if (index < 0) return;
    final scale = MediaQuery.textScalerOf(context).scale(_columnHeadingSize);
    final layout = (constraints, scale, index);
    if (_lastRevealLayout == layout) return;
    _lastRevealLayout = layout;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _revealTeamId != id || _lastRevealLayout != layout) {
        return;
      }
      final target = _revealTeamKey.currentContext;
      if (target == null) return;
      final render = target.findRenderObject();
      final position = Scrollable.maybeOf(
        target,
        axis: Axis.vertical,
      )?.position;
      final viewport = RenderAbstractViewport.maybeOf(render);
      if (render == null ||
          viewport == null ||
          position == null ||
          !position.hasContentDimensions ||
          position.viewportDimension <= 0) {
        return;
      }
      final start = viewport.getOffsetToReveal(render, 0).offset;
      final end = viewport.getOffsetToReveal(render, 1).offset;
      if (start < position.pixels) {
        position.ensureVisible(
          render,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      } else if (end > position.pixels) {
        position.ensureVisible(
          render,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  MoraleLookupTeamView? _preferredTeam(
    List<MoraleLookupTeamView> teams, {
    String? selectedId,
  }) {
    MoraleLookupTeamView? tracked;
    for (final team in teams) {
      if (team.id == selectedId) return team;
      if (team.tracked) tracked ??= team;
    }
    return tracked ?? teams.firstOrNull;
  }

  Future<void> _editThreshold(MoraleLookupTeamView team) async {
    final memberId = widget.state.memberId;
    final threshold = await showDialog<int>(
      context: context,
      builder: (context) => _ThresholdDialog(initialValue: team.threshold),
    );
    if (threshold == null || !mounted || widget.state.memberId != memberId) {
      return;
    }
    if (widget.teams.any((candidate) => candidate.id == team.id)) {
      widget.onThresholdChanged(team.id, threshold);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = MoraleLookupStrings.of(context);
    final showPresets =
        _showPresets ?? _preferredTeam(widget.teams)?.isPreset ?? false;
    final teams = widget.teams
        .where((team) => team.isPreset == showPresets)
        .toList(growable: false);
    final selected = _preferredTeam(
      teams,
      selectedId: _selectedIds[showPresets],
    );
    if (selected != null) {
      _showPresets ??= showPresets;
      _selectedIds[showPresets] = selected.id;
    }
    return ColoredBox(
      key: const Key('morale-lookup-page'),
      color: appColor(context, const Color(0xff091923)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          _revealOpenedTeam(context, constraints, teams);
          final width = constraints.maxWidth
              .clamp(320.0, double.infinity)
              .toDouble();
          final double listWidth = switch (width) {
            >= 960 => 250,
            >= 640 when constraints.maxHeight < 450 => 164,
            >= 640 => 195,
            _ => (width * .26).clamp(86, 160).toDouble(),
          };
          final body = SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: listWidth,
                    child: _TeamList(
                      teams: teams,
                      showPresets: showPresets,
                      compactEnglishTabs:
                          strings.locale.languageCode == 'en' &&
                          listWidth < 120 &&
                          constraints.maxHeight < 320,
                      presetsLoaded: widget.presetsLoaded,
                      selectedId: selected?.id,
                      revealTeamId: _revealTeamId,
                      revealTeamKey: _revealTeamKey,
                      onManualScroll: () => _revealTeamId = null,
                      onGroupChanged: (presets) => setState(() {
                        _pendingTeamId = null;
                        _revealTeamId = null;
                        _showPresets = presets;
                      }),
                      onSelected: (id) => setState(() {
                        _pendingTeamId = null;
                        _revealTeamId = null;
                        _selectedIds[showPresets] = id;
                      }),
                      strings: strings,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: selected == null
                        ? _Pane(
                            child: showPresets
                                ? const SizedBox.expand()
                                : Center(
                                    child: _label(
                                      context,
                                      strings.awaitingFleet,
                                    ),
                                  ),
                          )
                        : _Roster(
                            team: selected,
                            state: widget.state,
                            strings: strings,
                            onTrackChanged: () => widget.onTrackChanged(
                              selected.id,
                              !selected.tracked,
                            ),
                            onEditThreshold: () => _editThreshold(selected),
                          ),
                  ),
                ],
              ),
            ),
          );
          return width > constraints.maxWidth
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: body,
                )
              : body;
        },
      ),
    );
  }
}

class _Pane extends StatelessWidget {
  const _Pane({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: appColor(context, const Color(0xff102733)),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: _line(context)),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _TeamList extends StatelessWidget {
  const _TeamList({
    required this.teams,
    required this.showPresets,
    required this.compactEnglishTabs,
    required this.presetsLoaded,
    required this.selectedId,
    required this.revealTeamId,
    required this.revealTeamKey,
    required this.onManualScroll,
    required this.onGroupChanged,
    required this.onSelected,
    required this.strings,
  });

  final List<MoraleLookupTeamView> teams;
  final bool showPresets;
  final bool compactEnglishTabs;
  final bool presetsLoaded;
  final String? selectedId;
  final String? revealTeamId;
  final GlobalKey revealTeamKey;
  final VoidCallback onManualScroll;
  final ValueChanged<bool> onGroupChanged;
  final ValueChanged<String> onSelected;
  final MoraleLookupStrings strings;

  @override
  Widget build(BuildContext context) {
    return _Pane(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: BriefingTabs(
              key: const Key('morale-lookup-group-switcher'),
              cardFontSize: _columnHeadingSize,
              adaptiveCardLabels: true,
              cardLabelFor: compactEnglishTabs
                  ? (option) => option.key == const Key('morale-group-presets')
                        ? 'Saved'
                        : 'Fleets'
                  : null,
              options: [
                for (final presets in [true, false])
                  FlatTextToggleOption(
                    key: Key('morale-group-${presets ? 'presets' : 'fleets'}'),
                    label: presets ? strings.presets : strings.fleets,
                    selected: presets == showPresets,
                    onTap: () => onGroupChanged(presets),
                  ),
              ],
            ),
          ),
          Padding(
            key: const Key('morale-team-headers'),
            padding: const EdgeInsets.fromLTRB(7, 5, 7, 5),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _columnHeading(context, strings.teams),
                ),
                const SizedBox(width: 2),
                Expanded(
                  flex: 3,
                  child: _columnHeading(
                    context,
                    strings.recovery,
                    trailing: true,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: _line(context)),
          Expanded(
            child: NotificationListener<UserScrollNotification>(
              onNotification: (notification) {
                if (notification.direction != ScrollDirection.idle) {
                  onManualScroll();
                }
                return false;
              },
              child: ListView(
                key: ValueKey(showPresets),
                primary: false,
                padding: const EdgeInsets.all(4),
                children: [
                  if (showPresets && teams.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 1, 4, 6),
                      child: _label(
                        context,
                        presetsLoaded ? strings.noPresets : strings.presetHelp,
                        size: 10,
                        maxLines: 4,
                      ),
                    ),
                  // All team rows are lightweight. Lay them out together so a
                  // jump can reveal the exact row even beyond the scroll cache.
                  if (teams.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final team in teams)
                          KeyedSubtree(
                            key: team.id == revealTeamId
                                ? revealTeamKey
                                : ValueKey(team.id),
                            child: _row(context, team),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, MoraleLookupTeamView team) {
    final selected = team.id == selectedId;
    // Wrap within the status column so the name keeps its share of the row.
    final status = team._hasMixedActivities
        ? Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            runSpacing: 2,
            children: [
              for (final activity in const [
                MoraleLookupActivity.sortie,
                MoraleLookupActivity.expedition,
              ])
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _morale(
                    context,
                    strings,
                    value: null,
                    activity: activity,
                    partialActivity: true,
                    size: 13,
                  ),
                ),
            ],
          )
        : _morale(
            context,
            strings,
            value: team.minimumMorale,
            activity: team.activity,
            partialActivity: team._partialActivity,
            size: 13,
          );
    return Tooltip(
      message: team.name,
      child: Semantics(
        selected: selected,
        button: true,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? appColor(context, const Color(0xff2c2c26)) : null,
            border: selected
                ? Border.all(color: appColor(context, const Color(0xff876b42)))
                : Border.all(color: Colors.transparent),
            borderRadius: BorderRadius.circular(7),
          ),
          child: InkWell(
            key: Key('morale-team-${team.id}'),
            borderRadius: BorderRadius.circular(7),
            onTap: () => onSelected(team.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(
                            context,
                            team.name,
                            size: 12,
                            strong: true,
                            color: selected ? _gold(context) : null,
                          ),
                          _label(
                            context,
                            strings.shipCount(team.ships.length),
                            size: 9,
                            color: _quiet(context),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .65,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          status,
                          if (team.activity == MoraleLookupActivity.idle)
                            _timer(
                              context,
                              strings,
                              team.remaining,
                              size: 9,
                              key: Key('morale-team-time-${team.id}'),
                            ),
                        ],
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
}

class _Roster extends StatelessWidget {
  const _Roster({
    required this.team,
    required this.state,
    required this.strings,
    required this.onTrackChanged,
    required this.onEditThreshold,
  });

  final MoraleLookupTeamView team;
  final GameState state;
  final MoraleLookupStrings strings;
  final VoidCallback onTrackChanged;
  final VoidCallback onEditThreshold;

  @override
  Widget build(BuildContext context) => _Pane(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 410;
        const rowInset = 7.0;
        const portraitGap = 5.0;
        final shipTextSize = compact ? 14.0 : 15.0;
        final showTypes = constraints.maxWidth >= 510;
        final typeWidth = showTypes ? 116.0 : 0.0;
        final moraleWidth = compact ? 47.0 : 66.0;
        final timeWidth = compact ? 56.0 : 96.0;
        final identityWidth =
            constraints.maxWidth -
            2 * (rowInset + _ShipColumns.gap) -
            typeWidth -
            moraleWidth -
            timeWidth;
        // Leave room for four CJK glyphs before expanding the portrait.
        final nameWidth =
            MediaQuery.textScalerOf(context).scale(shipTextSize) * 4;
        final portraitWidth = (identityWidth - portraitGap - nameWidth)
            .clamp(50.0, 117.0)
            .toDouble();
        final name = Row(
          children: [
            Flexible(
              child: _label(
                context,
                team.name,
                key: const Key('morale-selected-name'),
                size: compact ? 15 : 17,
                strong: true,
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 94),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: appColor(context, const Color(0xff173947)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  child: _label(
                    context,
                    team.isPreset ? strings.presets : strings.fleets,
                    size: 10,
                    color: appColor(context, const Color(0xffafd5e4)),
                  ),
                ),
              ),
            ),
          ],
        );
        final headerOnOneLine = constraints.maxWidth >= 530;
        final summary = Wrap(
          key: const Key('morale-selected-summary'),
          alignment: headerOnOneLine ? WrapAlignment.end : WrapAlignment.start,
          spacing: 9,
          runSpacing: 3,
          children: [
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _label(
                  context,
                  strings.lowest,
                  size: shipTextSize,
                  color: _quiet(context),
                ),
                _morale(
                  context,
                  strings,
                  value: team.minimumMorale,
                  activity: team.activity,
                  partialActivity: team._partialActivity,
                  key: const Key('morale-selected-morale'),
                  size: shipTextSize,
                  activitySize: shipTextSize,
                ),
              ],
            ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _label(
                  context,
                  strings.recovery,
                  size: shipTextSize,
                  color: _quiet(context),
                ),
                _timer(
                  context,
                  strings,
                  team.activity == MoraleLookupActivity.idle
                      ? team.remaining
                      : null,
                  key: const Key('morale-selected-time'),
                  size: shipTextSize,
                ),
              ],
            ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (headerOnOneLine)
                    Row(
                      children: [
                        Expanded(child: name),
                        const SizedBox(width: 8),
                        // Longer translations can wrap while the name keeps its space.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * .7,
                          ),
                          child: summary,
                        ),
                      ],
                    )
                  else ...[
                    name,
                    const SizedBox(height: 3),
                    summary,
                  ],
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 3,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _ReminderSwitch(
                        checked: team.tracked,
                        strings: strings,
                        onPressed: onTrackChanged,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ExcludeSemantics(
                            child: _label(context, strings.threshold, size: 10),
                          ),
                          const SizedBox(width: 4),
                          Semantics(
                            label: strings.threshold,
                            value: '${team.threshold}',
                            button: true,
                            onTap: onEditThreshold,
                            excludeSemantics: true,
                            child: Material(
                              color: appColor(context, const Color(0xff0c202b)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                                side: BorderSide(color: _line(context)),
                              ),
                              child: InkWell(
                                key: const Key('morale-edit-threshold'),
                                borderRadius: BorderRadius.circular(5),
                                onTap: onEditThreshold,
                                child: SizedBox(
                                  width: 37,
                                  height: 28,
                                  child: Center(
                                    child: _label(
                                      context,
                                      '${team.threshold}',
                                      size: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: _line(context)),
            Padding(
              key: const Key('morale-ship-headers'),
              padding: const EdgeInsets.symmetric(
                horizontal: rowInset,
                vertical: 5,
              ),
              child: _ShipColumns(
                identity: _columnHeading(context, strings.ship),
                type: showTypes
                    ? _columnHeading(context, strings.shipType)
                    : null,
                morale: _columnHeading(context, strings.morale, trailing: true),
                timer: _columnHeading(
                  context,
                  strings.recovery,
                  trailing: true,
                ),
                typeWidth: typeWidth,
                moraleWidth: moraleWidth,
                timeWidth: timeWidth,
                fitReadouts: false,
              ),
            ),
            Divider(height: 1, color: _line(context)),
            Expanded(
              child: team.ships.isEmpty
                  ? Center(child: _label(context, strings.noShips))
                  : ListView.builder(
                      key: ValueKey('morale-roster-${team.id}'),
                      primary: false,
                      padding: const EdgeInsets.symmetric(horizontal: rowInset),
                      itemCount: team.ships.length,
                      itemBuilder: (context, index) {
                        final ship = team.ships[index];
                        final master = ship.master;
                        final gameType =
                            state.masterShipTypes[master?.shipTypeId];
                        final names = gameNames(context);
                        final type = gameType == null
                            ? '-'
                            : names.shipTypeName(
                                gameType.name,
                                typeId: gameType.id,
                              );
                        final name = master == null
                            ? '#${ship.id}'
                            : names.shipName(master.name, shipId: master.id);
                        final activity = team.isPreset
                            ? ship.activity
                            : team.activity;
                        return Container(
                          key: Key('morale-ship-row-${ship.id}'),
                          constraints: const BoxConstraints(minHeight: 58),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: _line(context)),
                            ),
                          ),
                          child: _ShipColumns(
                            identity: Row(
                              children: [
                                ShipPortrait(
                                  ship: master,
                                  serverOrigin: state.serverOrigin,
                                  width: portraitWidth,
                                  height: 51,
                                ),
                                const SizedBox(width: portraitGap),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _label(
                                        context,
                                        name,
                                        size: shipTextSize,
                                        strong: true,
                                      ),
                                      if (ship.level != null) ...[
                                        const SizedBox(height: 3),
                                        _label(
                                          context,
                                          'Lv. ${ship.level}',
                                          size: compact ? 10 : 11,
                                          color: _quiet(context),
                                        ),
                                      ],
                                      if (!showTypes)
                                        _label(
                                          context,
                                          type,
                                          size: shipTextSize,
                                          color: _quiet(context),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            type: showTypes
                                ? _label(
                                    context,
                                    type,
                                    size: shipTextSize,
                                    color: _quiet(context),
                                  )
                                : null,
                            morale: _morale(
                              context,
                              strings,
                              value: ship.morale,
                              activity: activity,
                              key: Key('morale-ship-morale-${ship.id}'),
                              size: shipTextSize,
                              activitySize: shipTextSize,
                            ),
                            timer: _timer(
                              context,
                              strings,
                              activity == MoraleLookupActivity.idle
                                  ? ship.remaining
                                  : null,
                              key: Key('morale-ship-time-${ship.id}'),
                              size: shipTextSize,
                            ),
                            typeWidth: typeWidth,
                            moraleWidth: moraleWidth,
                            timeWidth: timeWidth,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    ),
  );
}

class _ShipColumns extends StatelessWidget {
  const _ShipColumns({
    required this.identity,
    required this.type,
    required this.morale,
    required this.timer,
    required this.typeWidth,
    required this.moraleWidth,
    required this.timeWidth,
    this.fitReadouts = true,
  });

  final Widget identity;
  final Widget? type;
  final Widget morale;
  final Widget timer;
  final double typeWidth;
  final double moraleWidth;
  final double timeWidth;
  final bool fitReadouts;
  static const gap = 4.0;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: identity),
      if (type case final type?) SizedBox(width: typeWidth, child: type),
      const SizedBox(width: gap),
      SizedBox(width: moraleWidth, child: _readout(morale)),
      const SizedBox(width: gap),
      SizedBox(width: timeWidth, child: _readout(timer)),
    ],
  );

  Widget _readout(Widget child) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: fitReadouts ? FittedBox(fit: BoxFit.scaleDown, child: child) : child,
  );
}

class _ReminderSwitch extends StatelessWidget {
  const _ReminderSwitch({
    required this.checked,
    required this.strings,
    required this.onPressed,
  });

  final bool checked;
  final MoraleLookupStrings strings;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final thumb = appColor(
      context,
      checked ? const Color(0xff4b3619) : const Color(0xffa7b1b7),
    );
    return Semantics(
      label: strings.track,
      toggled: checked,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        key: const Key('morale-track-switch'),
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: SizedBox(
          height: 28,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 42,
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: checked
                      ? _gold(context)
                      : appColor(context, const Color(0xff343f47)),
                  border: Border.all(
                    color: appColor(
                      context,
                      checked
                          ? const Color(0xfff0be59)
                          : const Color(0xff56636c),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: checked
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _label(
                          context,
                          checked ? strings.on : strings.off,
                          size: 8,
                          strong: true,
                          color: appColor(
                            context,
                            checked
                                ? const Color(0xff372711)
                                : const Color(0xffe0e6eb),
                          ),
                        ),
                      ),
                    ),
                    AnimatedAlign(
                      duration: const Duration(milliseconds: 140),
                      alignment: checked
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumb,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              _label(context, strings.track, size: 10),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThresholdDialog extends StatefulWidget {
  const _ThresholdDialog({required this.initialValue});

  final int initialValue;

  @override
  State<_ThresholdDialog> createState() => _ThresholdDialogState();
}

class _ThresholdDialogState extends State<_ThresholdDialog> {
  final _form = GlobalKey<FormState>();
  late int _threshold;

  void _apply() {
    final form = _form.currentState!;
    if (!form.validate()) return;
    form.save();
    Navigator.pop(context, _threshold);
  }

  @override
  Widget build(BuildContext context) {
    final strings = MoraleLookupStrings.of(context);
    final material = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(strings.threshold),
      content: Form(
        key: _form,
        child: TextFormField(
          key: const Key('morale-threshold-input'),
          initialValue: '${widget.initialValue}',
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          validator: (text) {
            final value = int.tryParse(text ?? '');
            return value != null && value <= 49 ? null : strings.thresholdRange;
          },
          onSaved: (text) => _threshold = int.parse(text!),
          onFieldSubmitted: (_) => _apply(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(material.cancelButtonLabel),
        ),
        TextButton(
          key: const Key('morale-apply-threshold'),
          onPressed: _apply,
          child: Text(material.okButtonLabel),
        ),
      ],
    );
  }
}

Color _line(BuildContext context) => appColor(context, const Color(0xff294657));
Color _quiet(BuildContext context) =>
    appColor(context, const Color(0xffa6bdc9));
Color _gold(BuildContext context) => appColor(context, const Color(0xffffcf67));

const _columnHeadingSize = 13.0;

Text _columnHeading(
  BuildContext context,
  String label, {
  bool trailing = false,
}) => _label(
  context,
  label,
  size: _columnHeadingSize,
  strong: true,
  maxLines: 2,
  textAlign: trailing ? TextAlign.end : TextAlign.start,
);

Text _label(
  BuildContext context,
  String value, {
  Key? key,
  double size = 13,
  bool strong = false,
  Color? color,
  int maxLines = 1,
  TextAlign? textAlign,
}) => Text(
  value,
  key: key,
  maxLines: maxLines,
  textAlign: textAlign,
  overflow: TextOverflow.ellipsis,
  style: appTextStyle(
    context,
    TextStyle(
      color: color ?? appColor(context, const Color(0xffe5eef2)),
      fontSize: size,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
      height: 1.2,
    ),
  ),
);

Text _morale(
  BuildContext context,
  MoraleLookupStrings strings, {
  required int? value,
  required MoraleLookupActivity activity,
  required double size,
  double activitySize = 10,
  bool partialActivity = false,
  Key? key,
}) {
  if (activity != MoraleLookupActivity.idle) {
    final onSortie = activity == MoraleLookupActivity.sortie;
    return _label(
      context,
      switch ((onSortie, partialActivity)) {
        (true, true) => strings.partialSortie,
        (true, false) => strings.sortie,
        (false, true) => strings.partialExpedition,
        (false, false) => strings.expedition,
      },
      key: key,
      size: activitySize,
      strong: true,
      color: onSortie
          ? appColor(context, const Color(0xffff6f68))
          : _gold(context),
    );
  }
  return _label(
    context,
    value == null ? '-' : '$value',
    key: key,
    size: size,
    strong: true,
    color: value == null
        ? _quiet(context)
        : appColor(context, shipFatigueColor(value)),
  );
}

Text _timer(
  BuildContext context,
  MoraleLookupStrings strings,
  Duration? remaining, {
  required double size,
  Key? key,
}) {
  final ready = remaining != null && remaining <= Duration.zero;
  final seconds = remaining == null
      ? 0
      : (remaining.inMilliseconds + 999) ~/ 1000;
  final label = remaining == null
      ? '-'
      : ready
      ? strings.recovered
      : '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  return _label(
    context,
    label,
    size: size,
    key: key,
    strong: ready,
    color: ready ? appColor(context, const Color(0xff65d493)) : _quiet(context),
  );
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../fleet/dashboard_card.dart';
import '../fleet/ship_portrait.dart';
import '../fleet/ship_status_style.dart';
import '../game_state/game_state.dart';
import '../layout/briefing_tabs.dart';
import '../layout/dashboard_editing_scope.dart';
import '../layout/flat_portrait_backdrop.dart';
import '../layout/flat_style.dart';
import '../layout/flat_text_toggle.dart';
import '../layout/panel_style.dart';
import '../performance/second_tick_scope.dart';
import '../settings/module_display_settings.dart';
import '../settings/ui_display_size.dart';
import '../theme/app_palette.dart';
import 'morale_lookup_controller.dart';
import 'morale_lookup_page.dart';
import 'morale_lookup_strings.dart';

class MoraleBriefCard extends StatefulWidget {
  const MoraleBriefCard({
    super.key,
    required this.state,
    required this.controller,
    required this.uiSize,
    this.flat = false,
    this.collapsed = false,
    this.onToggle,
    this.onOpenTeam,
    this.showLogo = true,
    this.showName = true,
    this.showPortrait = true,
    this.showFleetName = true,
    this.showMinimumMorale = true,
    this.showCountdown = true,
    this.onEditRequested,
    this.workspaceActive = true,
  });

  final GameState state;
  final MoraleLookupController? controller;
  final UiDisplaySize uiSize;
  final bool flat;
  final bool collapsed;
  final VoidCallback? onToggle;
  final ValueChanged<String>? onOpenTeam;
  final bool showLogo;
  final bool showName;
  final bool showPortrait;
  final bool showFleetName;
  final bool showMinimumMorale;
  final bool showCountdown;
  final VoidCallback? onEditRequested;
  final bool workspaceActive;

  @override
  State<MoraleBriefCard> createState() => _MoraleBriefCardState();
}

class _MoraleBriefCardState extends State<MoraleBriefCard> {
  static const _wideGroupWidth = 536.0;

  bool? _showPresets;

  @override
  void didUpdateWidget(MoraleBriefCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.memberId != widget.state.memberId ||
        oldWidget.controller != widget.controller) {
      _showPresets = null;
    }
  }

  bool _showsPresets(List<MoraleLookupTeamView> teams) =>
      _showPresets ??
      (!teams.any((team) => team.tracked && !team.isPreset) &&
          teams.any((team) => team.tracked && team.isPreset));

  bool get _showsReadout => widget.showMinimumMorale || widget.showCountdown;

  @override
  Widget build(BuildContext context) {
    final flat =
        widget.flat ||
        widget.uiSize.isMinimal ||
        PanelStyleScope.isFlat(context);
    return PanelStyleScope(
      style: flat ? PanelStyle.flat : PanelStyle.card,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final controller = widget.controller;
          final width = constraints.maxWidth;
          if (controller == null || widget.collapsed) {
            return _card(context, width, flat, const []);
          }
          return ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final teams = controller.teams;
              if (!_showsReadout ||
                  !widget.workspaceActive ||
                  DashboardEditingScope.isEditing(context)) {
                return _card(context, width, flat, teams);
              }
              final showPresets = _showsPresets(teams);
              final visible = teams.where(
                (team) =>
                    team.tracked &&
                    team.minimumMorale != null &&
                    (width >= _wideGroupWidth || team.isPreset == showPresets),
              );
              final remaining = visible.fold(Duration.zero, (longest, team) {
                final time = widget.showMinimumMorale
                    ? controller.displayRefreshRemaining(team)
                    : team.remaining ?? Duration.zero;
                return time > longest ? time : longest;
              });
              if (remaining == Duration.zero) {
                return _card(context, width, flat, teams);
              }
              return SecondTickBuilder(
                stopAt: DateTime.now().add(remaining),
                builder: (context, _, _) =>
                    _card(context, width, flat, controller.teams),
              );
            },
          );
        },
      ),
    );
  }

  Widget _card(
    BuildContext context,
    double width,
    bool flat,
    List<MoraleLookupTeamView> teams,
  ) {
    final strings = MoraleLookupStrings.of(context);
    final onEdit = widget.onEditRequested;
    return DashboardCard(
      title: strings.briefTitle,
      icon: const Icon(Icons.sentiment_satisfied_outlined),
      showLogo: widget.showLogo,
      showTitle: widget.showName,
      collapsed: widget.collapsed,
      onToggleCollapse: widget.onToggle ?? () {},
      collapseButtonKey: const Key('morale-brief-collapse'),
      headerAction: onEdit != null
          ? displaySettingsGear(
              context,
              key: const Key('morale-brief-display-settings'),
              tooltip: strings.briefTitle,
              onPressed: onEdit,
            )
          : null,
      child: widget.collapsed
          ? const SizedBox.shrink()
          : _groups(context, width, flat, teams),
    );
  }

  Widget _groups(
    BuildContext context,
    double width,
    bool flat,
    List<MoraleLookupTeamView> teams,
  ) {
    final strings = MoraleLookupStrings.of(context);
    final wide = width >= _wideGroupWidth;
    final showPresets = _showsPresets(teams);
    final groups = [
      for (final presets in [true, false])
        if (wide || presets == showPresets)
          _group(context, teams, presets: presets, wide: wide, flat: flat),
    ];
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: groups.first),
          const SizedBox(width: 10),
          Expanded(child: groups.last),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BriefingTabs(
          key: const Key('morale-brief-group-switcher'),
          options: [
            for (final presets in [true, false])
              FlatTextToggleOption(
                key: Key(
                  'morale-brief-group-${presets ? 'presets' : 'fleets'}',
                ),
                label: presets ? strings.presets : strings.fleets,
                selected: presets == showPresets,
                onTap: () => setState(() => _showPresets = presets),
              ),
          ],
        ),
        SizedBox(height: flat ? flatRowSpacing : 4),
        groups.single,
      ],
    );
  }

  Widget _group(
    BuildContext context,
    List<MoraleLookupTeamView> teams, {
    required bool presets,
    required bool wide,
    required bool flat,
  }) {
    final strings = MoraleLookupStrings.of(context);
    final group = teams.where((team) => team.isPreset == presets);
    final tracked = group.where((team) => team.tracked).toList();
    final showsText = widget.showFleetName || _showsReadout;
    final visible = [
      for (final team in tracked)
        if (showsText ||
            (widget.showPortrait && team.ships.firstOrNull?.master != null))
          team,
    ];
    final compact = widget.uiSize.isCompactOrSmaller;
    final onOpenTeam = widget.onOpenTeam;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              presets ? strings.presets : strings.fleets,
              style: appTextStyle(
                context,
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        if (tracked.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              group.isNotEmpty
                  ? strings.noTrackedTeams
                  : presets
                  ? widget.controller?.presetsLoaded == true
                        ? strings.noPresets
                        : strings.presetHelp
                  : strings.awaitingFleet,
              style: appTextStyle(
                context,
                TextStyle(
                  fontSize: 11,
                  color: appColor(context, flatMutedColor),
                ),
              ),
            ),
          ),
        for (final (index, team) in visible.indexed) ...[
          if (!flat && index > 0) SizedBox(height: compact ? 3 : 4),
          _TeamRow(
            team: team,
            state: widget.state,
            flat: flat,
            compact: compact,
            showPortrait: widget.showPortrait,
            showFleetName: widget.showFleetName,
            showMinimumMorale: widget.showMinimumMorale,
            showCountdown: widget.showCountdown,
            onTap: onOpenTeam == null ? null : () => onOpenTeam(team.id),
          ),
        ],
      ],
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.team,
    required this.state,
    required this.flat,
    required this.compact,
    required this.showPortrait,
    required this.showFleetName,
    required this.showMinimumMorale,
    required this.showCountdown,
    required this.onTap,
  });

  final MoraleLookupTeamView team;
  final GameState state;
  final bool flat;
  final bool compact;
  final bool showPortrait;
  final bool showFleetName;
  final bool showMinimumMorale;
  final bool showCountdown;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final flagship = team.ships.firstOrNull;
    final hasFlagshipPortrait = showPortrait && flagship?.master != null;
    final ownedShip = flagship == null ? null : state.ships[flagship.id];
    Widget portrait(double width, double height) => ShipPortrait(
      ship: flagship?.master,
      serverOrigin: state.serverOrigin,
      isDamaged: ownedShip != null && shipUsesDamagedPortrait(ownedShip),
      width: width,
      height: height,
    );
    final radius = flat ? BorderRadius.zero : BorderRadius.circular(8);
    final palette = AppPalette.of(context);
    final separator = palette.isDark ? flatDividerColor : palette.border;
    final padding = flat
        ? const EdgeInsets.symmetric(horizontal: 2, vertical: 3)
        : EdgeInsets.fromLTRB(4, compact ? 3 : 4, 6, compact ? 3 : 4);
    final inlinePortrait = !flat && showPortrait;
    final showReadout = showMinimumMorale || showCountdown;
    final content = LayoutBuilder(
      builder: (context, box) => Padding(
        padding: padding,
        child: Row(
          children: [
            if (inlinePortrait)
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: portrait(
                  math.min(box.maxWidth * .35, compact ? 60 : 66),
                  compact ? 28 : 32,
                ),
              ),
            if (inlinePortrait && showFleetName) const SizedBox(width: 6),
            if (showFleetName)
              Expanded(
                child: Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appTextStyle(
                    context,
                    TextStyle(
                      color: appColor(context, const Color(0xffe5eef2)),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      shadows: flat && hasFlagshipPortrait
                          ? flatOnImageShadows(context)
                          : null,
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            if (showReadout) ...[
              if (showFleetName) const SizedBox(width: 4),
              _TeamReadout(
                team: team,
                maxWidth: inlinePortrait || showFleetName
                    ? box.maxWidth * .44
                    : math.max(0, box.maxWidth - padding.horizontal),
                showMinimumMorale: showMinimumMorale,
                showCountdown: showCountdown,
              ),
            ],
          ],
        ),
      ),
    );
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 34),
      child: content,
    );
    return DecoratedBox(
      key: Key('morale-brief-row-${team.id}'),
      decoration: BoxDecoration(
        border: flat ? Border(bottom: BorderSide(color: separator)) : null,
      ),
      child: Material(
        color: flat
            ? Colors.transparent
            : appColor(context, const Color(0xff1c3547)),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: flat
              ? BorderSide.none
              : BorderSide(
                  width: 1.2,
                  color: appColor(context, const Color(0xff4c6b84)),
                ),
        ),
        child: Semantics(
          button: onTap != null,
          label: showFleetName ? null : team.name,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: flat && hasFlagshipPortrait
                ? FlatPortraitBackdrop(image: portrait, child: row)
                : row,
          ),
        ),
      ),
    );
  }
}

class _TeamReadout extends StatelessWidget {
  const _TeamReadout({
    required this.team,
    required this.maxWidth,
    required this.showMinimumMorale,
    required this.showCountdown,
  });

  final MoraleLookupTeamView team;
  final double maxWidth;
  final bool showMinimumMorale;
  final bool showCountdown;

  @override
  Widget build(BuildContext context) {
    final strings = MoraleLookupStrings.of(context);
    final activities = [
      for (final activity in [
        MoraleLookupActivity.sortie,
        MoraleLookupActivity.expedition,
      ])
        if (team.activity == activity ||
            (team.isPreset &&
                team.ships.any((ship) => ship.activity == activity)))
          activity,
    ];
    final partial =
        team.isPreset &&
        team.ships.any((ship) => ship.activity != team.activity);
    final minimum = team.minimumMorale;
    final remaining = team.remaining;
    final ready = remaining != null && remaining <= Duration.zero;
    final quiet = appColor(context, const Color(0xffa6bdc9));
    Text metric(String text, Color color, FontWeight weight) => Text(
      text,
      textAlign: TextAlign.right,
      maxLines: 2,
      style: appTextStyle(
        context,
        TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: weight,
          height: 1.1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (activities.isNotEmpty)
            for (final activity in activities)
              metric(
                switch ((activity, partial)) {
                  (MoraleLookupActivity.sortie, true) => strings.partialSortie,
                  (MoraleLookupActivity.sortie, false) => strings.sortie,
                  (_, true) => strings.partialExpedition,
                  (_, false) => strings.expedition,
                },
                appColor(
                  context,
                  activity == MoraleLookupActivity.sortie
                      ? const Color(0xffff6f68)
                      : const Color(0xffffcf67),
                ),
                FontWeight.w800,
              )
          else ...[
            if (showMinimumMorale)
              Tooltip(
                message: strings.lowest,
                child: metric(
                  minimum?.toString() ?? '-',
                  minimum == null
                      ? quiet
                      : appColor(context, shipFatigueColor(minimum)),
                  FontWeight.w800,
                ),
              ),
            if (showMinimumMorale && showCountdown) const SizedBox(height: 1),
            if (showCountdown)
              Tooltip(
                message: strings.recovery,
                child: metric(
                  remaining == null
                      ? '-'
                      : ready
                      ? strings.recovered
                      : _countdown(remaining),
                  ready ? appColor(context, const Color(0xff65d493)) : quiet,
                  FontWeight.w700,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

String _countdown(Duration time) {
  final seconds = (time.inMilliseconds + 999) ~/ Duration.millisecondsPerSecond;
  final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
  final remainder = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$remainder';
}

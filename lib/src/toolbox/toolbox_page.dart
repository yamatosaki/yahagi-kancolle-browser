import 'dart:async';

import '../theme/app_palette.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

import '../game_state/game_state.dart';
import '../widgets/lazy_indexed_stack.dart';
import 'composition_image_page.dart';
import 'exp_calc/exp_calc_page.dart';
import 'fleet_export_page.dart';
import 'morale_lookup_controller.dart';
import 'morale_lookup_page.dart';
import 'sortie_map_query/sortie_map_query_page.dart';
import 'sortie_map_query/sortie_map_catalog_controller.dart';
import 'sortie_map_query/enemy_catalog_controller.dart';
import 'toolbox_mode.dart';
import 'game_mods/game_mods_controller.dart';
import 'game_mods/game_mods_page.dart';

export 'toolbox_mode.dart' show ToolboxMode;
export 'composition_image_page.dart' show CompositionImageDraftController;

class ToolboxPage extends StatelessWidget {
  const ToolboxPage({
    super.key,
    required this.state,
    this.mode = ToolboxMode.export,
    this.workspaceVisible = true,
    this.sortieMapCatalogController,
    this.enemyCatalogController,
    this.compositionInitiallyShowSaved = true,
    this.compositionDraftController,
    this.gameModsController,
    this.moraleLookupController,
    this.moraleTeamId,
    this.moraleOpenTeamRequest = 0,
  });

  final GameState state;
  final ToolboxMode mode;
  final bool workspaceVisible;
  final SortieMapCatalogController? sortieMapCatalogController;
  final EnemyCatalogController? enemyCatalogController;
  final bool compositionInitiallyShowSaved;
  final CompositionImageDraftController? compositionDraftController;
  final GameModsController? gameModsController;
  final MoraleLookupController? moraleLookupController;
  final String? moraleTeamId;
  final int moraleOpenTeamRequest;

  @override
  Widget build(BuildContext context) => LazyIndexedStack(
    index: mode.index,
    children: [
      FleetExportPage(state: state),
      CompositionImagePage(
        state: state,
        sortieMapCatalogController: sortieMapCatalogController,
        visible: workspaceVisible && mode == ToolboxMode.composition,
        initiallyShowSaved: compositionInitiallyShowSaved,
        draftController: compositionDraftController,
      ),
      ExpCalcPage(state: state, catalogController: sortieMapCatalogController),
      SortieMapQueryPage(
        state: state,
        visible: workspaceVisible && mode == ToolboxMode.mapQuery,
        catalogController: sortieMapCatalogController,
        enemyCatalogController: enemyCatalogController,
      ),
      _MoraleLookupPane(
        state: state,
        controller: moraleLookupController,
        visible: workspaceVisible && mode == ToolboxMode.moraleLookup,
        initialTeamId: moraleTeamId,
        openTeamRequest: moraleOpenTeamRequest,
      ),
      GameModsPage(
        controller: gameModsController,
        visible: workspaceVisible && mode == ToolboxMode.mods,
      ),
      ColoredBox(
        key: const Key('toolbox-other-page'),
        color: appColor(context, const Color(0xff091923)),
        child: Center(
          child: Text(
            AppLocalizations.of(context)!.otherToolsComingSoon,
            style: appTextStyle(
              context,
              TextStyle(
                color: appColor(context, Color(0xffecf3f5)),
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _MoraleLookupPane extends StatefulWidget {
  const _MoraleLookupPane({
    required this.state,
    required this.controller,
    required this.visible,
    required this.initialTeamId,
    required this.openTeamRequest,
  });

  final GameState state;
  final MoraleLookupController? controller;
  final bool visible;
  final String? initialTeamId;
  final int openTeamRequest;

  @override
  State<_MoraleLookupPane> createState() => _MoraleLookupPaneState();
}

class _MoraleLookupPaneState extends State<_MoraleLookupPane> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _updateClock();
  }

  @override
  void didUpdateWidget(covariant _MoraleLookupPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible ||
        oldWidget.controller != widget.controller) {
      _updateClock();
    }
  }

  void _updateClock() {
    _clock?.cancel();
    _clock = widget.visible && widget.controller != null
        ? Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}))
        : null;
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller == null) {
      return MoraleLookupPage(
        state: widget.state,
        teams: const [],
        presetsLoaded: false,
        onTrackChanged: (_, _) {},
        onThresholdChanged: (_, _) {},
      );
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (_, _) => MoraleLookupPage(
        key: ValueKey(widget.state.memberId),
        state: widget.state,
        teams: controller.teams,
        presetsLoaded: controller.presetsLoaded,
        initialTeamId: widget.initialTeamId,
        openTeamRequest: widget.openTeamRequest,
        onTrackChanged: controller.setTracked,
        onThresholdChanged: controller.setThreshold,
      ),
    );
  }
}

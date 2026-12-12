import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_browser_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_channel.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_resource_cache_store.dart';
import 'package:yahagi_kancolle_browser/src/capture/capture_mode.dart';
import 'package:yahagi_kancolle_browser/src/capture/capture_mode_controller.dart';
import 'package:yahagi_kancolle_browser/src/capture/capture_mode_store.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/prototype_status_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/data_settings_page.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

Widget cleanupHost(Widget body) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: TopNoticeHost(child: Scaffold(body: body)),
);

Finder dialogText(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

final class BrowserProbe extends Fake implements GameBrowserPort {
  BrowserProbe(this.onClear);

  final Future<void> Function() onClear;
  final calls = <String>[];

  @override
  Future<void> clearCache() async {
    calls.add('web');
    await onClear();
  }

  @override
  Future<void> clearSession() async {
    calls.add('session');
  }
}

final class ResourceProbe extends Fake implements GameResourceCachePort {
  int clearCalls = 0;

  @override
  Future<bool> configure(GameResourceCacheMode mode) async => true;

  @override
  Future<GameResourceCacheStatus> status() async =>
      const GameResourceCacheStatus(
        mode: GameResourceCacheMode.full,
        state: GameResourceCacheState.complete,
        cachedBytes: 3200000000,
        maxBytes: 10000000000,
        targetBytes: 3200000000,
        downloadedBytes: 3200000000,
        bytesPerSecond: 0,
        remainingSeconds: null,
        missingCount: 0,
        damagedCount: 0,
        fileCount: 137,
        capacityBlocked: false,
      );

  @override
  Future<bool> clear() async {
    clearCalls++;
    return true;
  }
}

final class _CacheStore extends Fake implements GameResourceCacheStore {
  @override
  Future<GameResourceCacheMode> load() async => GameResourceCacheMode.full;
}

final class _CaptureStore extends Fake implements CaptureModeStore {
  @override
  Future<CaptureMode?> read() async => CaptureMode.game;
}

Future<GameBrowserController> pumpWebSettings(
  WidgetTester tester, {
  required BrowserProbe port,
  ResourceProbe? resources,
  AccountSession? session,
}) async {
  final browser = GameBrowserController(
    port: port,
    onSessionReset: session?.reset,
  );
  final mode = await CaptureModeController.load(_CaptureStore());
  final capture = GameCaptureController();
  final status = PrototypeStatusController();
  final game = GameStateController(accountSession: session);
  final cache = resources == null
      ? null
      : GameResourceCacheController(store: _CacheStore(), port: resources);
  addTearDown(browser.dispose);
  addTearDown(mode.dispose);
  addTearDown(capture.dispose);
  addTearDown(status.dispose);
  addTearDown(game.dispose);
  if (cache != null) {
    addTearDown(cache.dispose);
    await cache.initialize();
    expect(cache.initialized, isTrue);
    expect(cache.status.fileCount, 137);
  }
  await tester.pumpWidget(
    cleanupHost(
      DataSettingsPage(
        captureModeController: mode,
        browserController: browser,
        gameCaptureController: capture,
        prototypeStatusController: status,
        gameStateController: game,
        gameResourceCacheController: cache,
      ),
    ),
  );
  return browser;
}

Future<AppLocalizations> openWebConfirmation(WidgetTester tester) async {
  final tile = find.byKey(const Key('settings-clear-web-cache'));
  final strings = AppLocalizations.of(tester.element(tile))!;
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
  expect(dialogText(strings.clearWebCacheConfirmTitle), findsOneWidget);
  expect(dialogText(strings.clearWebCacheConfirmDesc), findsOneWidget);
  expect(dialogText(strings.confirmClear), findsOneWidget);
  return strings;
}

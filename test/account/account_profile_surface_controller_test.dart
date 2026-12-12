import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/browser/account_profile_surface_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_browser_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';

import '../fixtures/kcsapi_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('replacement waits for old native surface and capture reset', () async {
    final events = <String>[];
    final retirement = Completer<void>();
    final browser = GameBrowserController(
      onSessionReset: () => events.add('reset'),
    );
    final controller = AccountProfileSurfaceController(
      browser: browser,
      clearProfile: (_) async {},
      onRetiring: () => events.add('fence'),
      waitForUnmount: () async {
        events.add('unmount');
      },
    );
    addTearDown(controller.dispose);
    addTearDown(browser.dispose);
    controller.useInitialProfile('original');
    controller.addListener(() {
      if (!controller.showsSurface) {
        controller.onRetired(controller.revision, retirement.future);
      } else {
        events.add('mount:${controller.profileName}');
        controller.onPrepared(controller.revision);
      }
    });

    final operation = controller.switchTo('other');
    expect(controller.showsSurface, isTrue);
    expect(controller.acceptsCaptures, isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(events, ['fence', 'unmount']);
    expect(controller.showsSurface, isFalse);

    retirement.complete();
    await operation;
    expect(events, ['fence', 'unmount', 'reset', 'mount:other']);
    expect(controller.acceptsCaptures, isTrue);
  });

  testWidgets('retirement fences an old recovery alarm before account reset', (
    tester,
  ) async {
    final account = AccountSession();
    final game = GameStateController(accountSession: account);
    final notices = <MoraleLookupNotice>[];
    var resetNotices = 0;
    var clock = DateTime.utc(2026, 12, 10, 18);
    late final GameApiEventPipeline pipeline;
    final morale = MoraleLookupController(
      accountSession: account,
      stateProvider: () => game.state,
      waitForGameState: () => game.idle,
      appliedPath: () => game.lastUpdatedPath,
      waitForQueuedCapture: () async {
        while (pipeline.pendingEventCount > 0) {
          await pipeline.dispatchIdle;
        }
      },
      hasLaterCapture: () => pipeline.pendingEventCount > 1,
      clock: () => clock,
      onRecovery: notices.add,
      onClearTeam: (_) {},
      onClearAll: () => resetNotices++,
    );
    pipeline = GameApiEventPipeline(
      consumers: [account, game, morale],
      settleGameState: () async {
        await game.idle;
        await morale.idle;
      },
    );
    final browser = GameBrowserController(onSessionReset: account.reset);
    final retired = Completer<void>();
    final surface = AccountProfileSurfaceController(
      browser: browser,
      clearProfile: (_) async {},
      onRetiring: () {
        pipeline.invalidatePendingEvents(waitForLoginStart: true);
        morale.interruptCaptureContinuity();
      },
      waitForUnmount: () => retired.future,
    );
    addTearDown(() {
      surface.dispose();
      browser.dispose();
      morale.dispose();
      game.dispose();
      account.dispose();
    });
    pipeline.add(
      kcsapiEvent('/kcsapi/api_port/port', {
        'api_basic': {'api_member_id': 101},
        'api_ship': [
          {'api_id': 1, 'api_ship_id': 101, 'api_cond': 46},
        ],
        'api_deck_port': [
          {
            'api_id': 1,
            'api_name': '旧账号捞鱼队',
            'api_ship': [1],
          },
        ],
      }, capturedAt: clock),
    );
    await pipeline.dispatchIdle;
    morale.setTracked('fleet:1', true);
    expect(morale.teams.single.remaining, const Duration(minutes: 3));
    final baselineResets = resetNotices;

    clock = clock.add(const Duration(seconds: 179));
    await tester.pump(const Duration(seconds: 179));
    final switching = surface.switchTo('next');
    await tester.pump();
    expect(surface.acceptsCaptures, isFalse);
    expect(account.current.memberId, 101);
    expect(resetNotices, baselineResets + 1);
    expect(morale.teams.single.remaining, isNull);

    clock = clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(notices, isEmpty);
    retired.complete();
    await tester.pump();
    surface.onPrepared(surface.revision);
    await switching;
    expect(account.current.isKnown, isFalse);
    expect(morale.teams, isEmpty);
  });

  test(
    'retry still waits for retirement after a bounded wait failed',
    () async {
      final oldRetirement = Completer<void>();
      final browser = GameBrowserController();
      final controller = AccountProfileSurfaceController(
        browser: browser,
        clearProfile: (_) async {},
        waitForUnmount: () async {},
        startupTimeout: const Duration(milliseconds: 40),
      );
      addTearDown(controller.dispose);
      addTearDown(browser.dispose);
      controller.useInitialProfile('original');
      controller.addListener(() {
        if (controller.showsSurface) {
          controller.onPrepared(controller.revision);
        } else {
          controller.onRetired(controller.revision, oldRetirement.future);
        }
      });

      await expectLater(
        controller.switchTo('other'),
        throwsA(isA<TimeoutException>()),
      );
      final retry = controller.switchTo('original');
      await Future<void>.delayed(Duration.zero);
      expect(controller.revision, 0);
      expect(controller.showsSurface, isFalse);
      oldRetirement.complete();
      await retry;
      expect(controller.profileName, 'original');
      expect(controller.showsSurface, isTrue);
    },
  );

  test(
    'removing the current profile clears it only after retirement',
    () async {
      final events = <String>[];
      final browser = GameBrowserController(
        onSessionReset: () => events.add('reset'),
      );
      final controller = AccountProfileSurfaceController(
        browser: browser,
        clearProfile: (name) async => events.add('clear:$name'),
        waitForUnmount: () async => events.add('unmount'),
      );
      addTearDown(controller.dispose);
      addTearDown(browser.dispose);
      controller.useInitialProfile('current');
      controller.addListener(() {
        if (!controller.showsSurface) {
          controller.onRetired(controller.revision, Future<void>.value());
        } else {
          controller.onPrepared(controller.revision);
        }
      });

      await controller.clear('stored');
      expect(controller.showsSurface, isTrue);
      await controller.clear('current');
      expect(controller.showsSurface, isFalse);
      expect(events, ['clear:stored', 'unmount', 'reset', 'clear:current']);

      await controller.switchTo(null);
      expect(controller.showsSurface, isTrue);
      expect(controller.profileName, isNull);
    },
  );

  test('a stale create callback cannot report the replacement ready', () async {
    final browser = GameBrowserController();
    final controller = AccountProfileSurfaceController(
      browser: browser,
      clearProfile: (_) async {},
      waitForUnmount: () async {},
    );
    addTearDown(controller.dispose);
    addTearDown(browser.dispose);
    var finished = false;
    final operation = controller.switchTo('other').whenComplete(() {
      finished = true;
    });
    await Future<void>.delayed(Duration.zero);
    expect(controller.revision, 1);
    controller.onPrepared(0);
    await Future<void>.delayed(Duration.zero);
    expect(finished, isFalse);
    controller.onPrepared(1);
    await operation;
  });

  test(
    'platform clear explicitly addresses default and named profiles',
    () async {
      const channel = MethodChannel('test/account_profiles');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'accountProfilesSupported' ? true : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      const platform = MethodChannelAccountProfiles(channel: channel);

      expect(await platform.isSupported(), isTrue);
      await platform.clear(null);
      await platform.clear('named');
      expect(calls.map((call) => call.method), [
        'accountProfilesSupported',
        'clearAccountProfile',
        'clearAccountProfile',
      ]);
      expect(calls[1].arguments, {'profileName': null});
      expect(calls[2].arguments, {'profileName': 'named'});
    },
  );
}

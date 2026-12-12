import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profile_capture_gate.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/morale_lookup_controller.dart';

const _port = '/kcsapi/api_port/port';
const _basic = '/kcsapi/api_get_member/basic';
const _requirements = '/kcsapi/api_get_member/require_info';

CapturedApiEvent _event(
  int memberId, {
  String path = _port,
  String capture = 'current',
  CaptureSource source = CaptureSource.fetch,
  String origin = 'https://w04.kancolle-server.com',
}) {
  final identity = {'api_member_id': memberId, 'api_nickname': '提督$memberId'};
  return CapturedApiEvent(
    path: path,
    responseBody: jsonEncode({
      'api_result': 1,
      'api_data': path == _port || path == _requirements
          ? {'api_basic': identity}
          : identity,
    }),
    source: source,
    sourceOrigin: origin,
    capturedAt: DateTime(2026),
    captureSessionId: capture,
  );
}

final class _RequirementsRecorder implements GameApiEventConsumer {
  final events = <CapturedApiEvent>[];

  @override
  void accept(CapturedApiEvent event) => events.add(event);

  @override
  bool supportsPath(String path) => path == _requirements;

  @override
  Future<void> get idle => Future<void>.value();
}

void main() {
  test(
    'only a real port response from the current session saves an account',
    () async {
      final profiles = await AccountProfilesController.load(
        store: MemoryAccountProfilesStore(),
        runtime: AccountProfileRuntime(
          switchTo: (_) async {},
          clear: (_) async {},
        ),
        available: true,
      );
      addTearDown(profiles.dispose);
      final session = AccountSession();
      addTearDown(session.dispose);
      final requirements = _RequirementsRecorder();
      final gate = AccountProfileCaptureGate(
        accounts: profiles,
        surfaceAvailable: () => true,
        captureSessionId: () => 'current',
      );
      final pipeline = GameApiEventPipeline(
        consumers: [session, requirements],
        acceptForAccount: gate.accept,
      );

      pipeline.add(_event(1, capture: 'old'));
      pipeline.add(_event(2, source: CaptureSource.manual));
      pipeline.add(_event(3, origin: 'https://ooi.moe'));
      await pipeline.idle;
      expect(session.current.isKnown, isFalse);
      expect(profiles.accounts, isEmpty);

      pipeline.add(_event(4, path: _basic));
      await pipeline.idle;
      expect(profiles.accounts, isEmpty);

      pipeline.add(_event(4));
      await pipeline.idle;
      expect(profiles.current!.memberId, 4);
      expect(profiles.current!.profileName, isNull);
      expect(profiles.current!.serverName, '舞鶴鎮守府');

      final wrongRequirements = _event(5, path: _requirements);
      final currentRequirements = _event(4, path: _requirements);
      pipeline.add(wrongRequirements);
      pipeline.add(currentRequirements);
      await pipeline.idle;
      expect(pipeline.wasEventAccepted(wrongRequirements), isFalse);
      expect(pipeline.wasEventAccepted(currentRequirements), isTrue);
      expect(requirements.events, hasLength(1));
      expect(profiles.current!.memberId, 4);

      final wrong = _event(5);
      pipeline.add(wrong);
      await pipeline.idle;
      expect(pipeline.wasEventAccepted(wrong), isFalse);
      expect(session.current.memberId, 4);
      expect(profiles.issue, AccountProfileIssue.identityMismatch);
    },
  );

  test(
    'only an unusable port from the fenced source cancels morale estimates',
    () async {
      final profiles = await AccountProfilesController.load(
        store: MemoryAccountProfilesStore(),
        runtime: AccountProfileRuntime(
          switchTo: (_) async {},
          clear: (_) async {},
        ),
        available: true,
      );
      final session = AccountSession();
      final game = GameStateController(accountSession: session);
      final notices = <MoraleLookupNotice>[];
      final invalidated = <DateTime>[];
      var clock = DateTime.utc(2026, 12, 12);
      var available = true;
      var sequence = 0;
      final morale = MoraleLookupController(
        accountSession: session,
        stateProvider: () => game.state,
        waitForGameState: () => game.idle,
        appliedPath: () => game.lastUpdatedPath,
        clock: () => clock,
        onRecovery: notices.add,
        onClearTeam: (_) {},
      );
      final gate = AccountProfileCaptureGate(
        accounts: profiles,
        surfaceAvailable: () => available,
        captureSessionId: () => 'current',
        onInvalidPort: (capturedAt) {
          invalidated.add(capturedAt);
          morale.discardInvalidPort(capturedAt);
        },
      );
      final pipeline = GameApiEventPipeline(
        consumers: [session, game, morale],
        acceptForAccount: gate.accept,
        settleGameState: () async {
          await game.idle;
          await morale.idle;
        },
      );
      addTearDown(() {
        morale.dispose();
        game.dispose();
        session.dispose();
        profiles.dispose();
      });

      CapturedApiEvent packet(
        String body, {
        String path = _port,
        String capture = 'current',
        CaptureSource source = CaptureSource.fetch,
        String origin = 'https://w04.kancolle-server.com',
      }) => CapturedApiEvent(
        path: path,
        responseBody: body,
        source: source,
        sourceOrigin: origin,
        capturedAt: clock,
        captureSessionId: capture,
        sequence: ++sequence,
      );

      Future<void> send(CapturedApiEvent event, {bool accepted = false}) async {
        pipeline.add(event);
        await pipeline.dispatchIdle;
        expect(pipeline.wasEventAccepted(event), accepted, reason: event.path);
      }

      String livePort(int id) => jsonEncode({
        'api_result': 1,
        'api_data': {
          'api_basic': {'api_member_id': id},
          'api_ship': [
            {'api_id': 1, 'api_ship_id': 101, 'api_cond': 46},
          ],
          'api_deck_port': [
            {
              'api_id': 1,
              'api_name': '轮捞',
              'api_ship': [1],
              'api_mission': [0, 0, 0, 0],
            },
          ],
        },
      });

      await send(packet(livePort(4)), accepted: true);
      morale.setTracked('fleet:1', true);
      expect(morale.teams.single.remaining, const Duration(minutes: 3));

      const broken = '{"api_result":1,';
      await send(packet(broken, capture: 'previous'));
      await send(packet(broken, source: CaptureSource.manual));
      await send(packet(broken, origin: 'http://w04.kancolle-server.com'));
      await send(packet(broken, origin: 'https://w04.kancolle-server.com:444'));
      await send(
        packet(broken, origin: 'https://w04.kancolle-server.com.example.org'),
      );
      await send(packet(broken, path: _basic));
      await send(packet('{"api_result":0,"api_data":null}'));
      available = false;
      await send(packet(broken));
      available = true;
      expect(invalidated, isEmpty);
      expect(morale.teams.single.minimumMorale, 46);

      clock = clock.add(const Duration(minutes: 3));
      await send(packet(broken));
      expect(invalidated, [clock]);
      expect(morale.teams.single.remaining, isNull);
      expect(notices, isEmpty);
      expect(session.current.memberId, 4);

      await send(packet(livePort(4)), accepted: true);
      expect(morale.teams.single.minimumMorale, 46);
      clock = clock.add(const Duration(minutes: 3));
      await send(
        packet(
          '{"api_result":1,"api_data":{"api_basic":{"api_member_id":"invalid"}}}',
        ),
      );
      expect(invalidated, [clock.subtract(const Duration(minutes: 3)), clock]);
      expect(morale.teams.single.remaining, isNull);
      expect(notices, isEmpty);

      await send(packet(livePort(5)));
      expect(session.current.memberId, 4);
      expect(profiles.issue, AccountProfileIssue.identityMismatch);
      await send(packet(broken));
      expect(invalidated, hasLength(2));
    },
  );

  test('invalidation during the account gate prevents dispatch', () async {
    final session = AccountSession();
    addTearDown(session.dispose);
    final entered = Completer<void>();
    final decision = Completer<bool>();
    final pipeline = GameApiEventPipeline(
      consumers: [session],
      acceptForAccount: (_) {
        entered.complete();
        return decision.future;
      },
    );
    final port = _event(1);
    pipeline.add(port);
    await entered.future;
    pipeline.invalidatePendingEvents(waitForLoginStart: true);
    decision.complete(true);
    await pipeline.idle;
    expect(session.current.isKnown, isFalse);
    expect(pipeline.wasEventAccepted(port), isFalse);
  });

  test(
    'a draft rejects basic identity and a duplicate port until a new port',
    () async {
      final profiles = await AccountProfilesController.load(
        store: MemoryAccountProfilesStore(),
        runtime: AccountProfileRuntime(
          switchTo: (_) async {},
          clear: (_) async {},
        ),
        available: true,
      );
      addTearDown(profiles.dispose);
      await profiles.confirmPort(
        memberId: 1,
        admiralName: '主号',
        serverName: '服务器',
      );
      await profiles.add();
      final session = AccountSession();
      addTearDown(session.dispose);
      final requirements = _RequirementsRecorder();
      final gate = AccountProfileCaptureGate(
        accounts: profiles,
        surfaceAvailable: () => true,
        captureSessionId: () => 'current',
      );
      final pipeline = GameApiEventPipeline(
        consumers: [session, requirements],
        acceptForAccount: gate.accept,
      );

      pipeline.add(_event(2, path: _basic));
      pipeline.add(_event(1, path: _requirements));
      pipeline.add(_event(2, path: _requirements));
      pipeline.add(_event(1));
      await pipeline.idle;
      expect(profiles.adding, isTrue);
      expect(profiles.accounts.map((profile) => profile.memberId), [1]);
      expect(profiles.issue, AccountProfileIssue.duplicateAccount);
      expect(session.current.isKnown, isFalse);
      expect(requirements.events, hasLength(1));
      expect(
        await gate.accept(_event(1, path: '/kcsapi/api_req_map/start')),
        isFalse,
      );

      pipeline.add(_event(2));
      await pipeline.idle;
      expect(profiles.adding, isFalse);
      expect(profiles.current!.usesNewAccountAlias, isTrue);
      expect(session.current.memberId, 2);
    },
  );
}

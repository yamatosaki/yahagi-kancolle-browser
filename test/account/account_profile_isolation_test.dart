import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profile_capture_gate.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_api_event_pipeline.dart';

const _resourcePath = '/kcsapi/api_get_member/material';
const _port = '/kcsapi/api_port/port';

class _Recorder implements GameApiEventConsumer {
  _Recorder(this.session);
  final AccountSession session;
  final List<int> owners = [];
  @override
  bool supportsPath(String path) => path == _resourcePath;
  @override
  void accept(CapturedApiEvent event) {
    owners.add(session.current.memberId);
  }

  @override
  Future<void> get idle => Future.value();
}

void main() {
  for (final operation in [
    'remove-inactive',
    'store-error',
    'no-change',
    'switch-save-failure',
    'switch-runtime-failure',
    'retry-clear-failure',
  ]) {
    test(
      'mismatch remains blocked after $operation until correct port',
      () async {
        final session = AccountSession();
        final recorder = _Recorder(session);
        final store = _Store();
        final profiles = await AccountProfilesController.load(
          store: store,
          runtime: AccountProfileRuntime(
            switchTo: (name) async {
              if (operation == 'switch-runtime-failure' && name != null) {
                throw StateError('test');
              }
            },
            clear: (_) async {
              if (operation == 'retry-clear-failure') throw StateError('test');
            },
          ),
          available: true,
        );
        addTearDown(profiles.dispose);
        addTearDown(session.dispose);
        final gate = AccountProfileCaptureGate(
          accounts: profiles,
          surfaceAvailable: () => true,
          captureSessionId: () => 'synthetic',
        );
        final pipeline = GameApiEventPipeline(
          consumers: [session, recorder],
          acceptForAccount: gate.accept,
        );
        var seq = 0;
        Future<bool> feed({int? identity}) async {
          final ev = CapturedApiEvent(
            path: identity == null ? _resourcePath : _port,
            source: CaptureSource.xhr,
            captureSessionId: 'synthetic',
            sourceOrigin: 'https://w04.kancolle-server.com',
            captureDocumentId: 'synthetic-doc',
            captureDocumentStartedAtEpochMs: 1,
            sequence: ++seq,
            capturedAt: DateTime.utc(2026),
            responseBody: jsonEncode({
              'api_result': 1,
              'api_data': identity == null
                  ? [
                      {'api_id': 1, 'api_value': 2},
                    ]
                  : {
                      'api_basic': {'api_member_id': identity},
                    },
            }),
          );
          pipeline.add(ev);
          await pipeline.idle;
          return pipeline.wasEventAccepted(ev);
        }

        expect(await feed(identity: 1), isTrue);
        expect(await feed(identity: 3), isFalse);
        expect(profiles.issue, AccountProfileIssue.identityMismatch);
        expect(await feed(), isFalse);
        if (operation.startsWith('switch-')) {
          store.fail = operation == 'switch-save-failure';
          await expectLater(profiles.switchTo(2), throwsStateError);
          store.fail = false;
        } else if (operation == 'retry-clear-failure') {
          await expectLater(profiles.retryCurrent(), throwsStateError);
        } else if (operation == 'remove-inactive') {
          await profiles.remove(2);
          expect(profiles.accounts.length, 1);
        } else if (operation == 'store-error') {
          store.fail = true;
          await expectLater(profiles.rename(2, 'synthetic'), throwsStateError);
          store.fail = false;
        }
        expect(profiles.currentVerified, isFalse);
        expect(
          await feed(),
          isFalse,
          reason:
              'Unresolved mismatch should block resource delivery, observed consumer calls: ${recorder.owners.length}',
        );
        expect(recorder.owners, isEmpty);
        expect(await feed(identity: 1), isTrue);
        expect(await feed(), isTrue);
        expect(recorder.owners, [1]);
      },
    );
  }
}

class _Store implements AccountProfilesStore {
  bool fail = false;
  @override
  Future<AccountProfilesSnapshot> load() async => const AccountProfilesSnapshot(
    accounts: [
      SavedAccountProfile(
        memberId: 1,
        profileName: null,
        admiralName: 'A',
        serverName: 'S',
      ),
      SavedAccountProfile(
        memberId: 2,
        profileName: 'yahagi_account_00000000000000000000000000000000',
        admiralName: 'B',
        serverName: 'S',
      ),
    ],
    activeMemberId: 1,
  );
  @override
  Future<void> save(AccountProfilesSnapshot snapshot) async {
    if (fail) throw StateError('synthetic storage failure');
  }
}

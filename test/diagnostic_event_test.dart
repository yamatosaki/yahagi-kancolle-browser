import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_load_event.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_event.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_privacy_policy.dart';

void main() {
  void checkExport(DiagnosticEvent event) {
    final decoded =
        jsonDecode(jsonEncode(event.toJson())) as Map<String, Object?>;
    expect(
      () => DiagnosticPrivacyPolicy.v1().validateExportRecord(decoded),
      returnsNormally,
    );
  }

  test(
    'game loop diagnostics keep fresh counters and discard unknown fields',
    () {
      final event = DiagnosticEvent.gameLoopSample(
        occurredAt: DateTime.utc(2026, 10, 21),
        snapshot: <Object?, Object?>{
          'fresh': true,
          'sampleAgeMs': 50,
          'sample': <Object?, Object?>{
            'fps': null,
            'renderFps': 0,
            'rafFps': 60,
            'target': 'fps60',
            'visible': true,
            'configuredFps': 60,
            'unexpected': 'https://example.invalid/?api_token=secret',
          },
          'unexpected': 'account-private',
        },
      );
      checkExport(event);
      expect(event.type, 'gameLoopSample');
      expect(event.fields['gameFps'], isNull);
      expect(event.fields['gameRenderFps'], 0);
      expect(event.fields['rafFps'], 60);
      expect(event.fields['visible'], isTrue);
      expect(jsonEncode(event.toJson()), isNot(contains('private')));
      expect(jsonEncode(event.toJson()), isNot(contains('https://')));
    },
  );

  test('stale or malformed game counters cannot masquerade as live frames', () {
    final stale = DiagnosticEvent.gameLoopSample(
      occurredAt: DateTime.utc(2026, 10, 21),
      snapshot: <Object?, Object?>{
        'fresh': false,
        'sample': <Object?, Object?>{'fps': 60, 'renderFps': 60},
      },
    );
    checkExport(stale);
    expect(stale.fields['fresh'], isFalse);
    expect(stale.fields['gameFps'], isNull);
    for (final invalid in [-1, double.nan, double.infinity, '60']) {
      final event = DiagnosticEvent.gameLoopSample(
        occurredAt: DateTime.utc(2026, 10, 21),
        snapshot: <Object?, Object?>{
          'fresh': true,
          'sample': <Object?, Object?>{'fps': invalid},
        },
      );
      expect(event.fields['gameFps'], isNull);
    }
  });

  test('game loading diagnostics keep phases and safe runtime context', () {
    final event = DiagnosticEvent.gameLoad(
      occurredAt: DateTime.utc(2026, 10, 7),
      event: const GameLoadEvent(
        phase: GameLoadPhase.failed,
        navigationEpoch: 8,
        durationMs: 21000,
        pageCategory: GamePageCategory.gameEntry,
        errorCode: -2,
        isMainFrame: false,
      ),
      webViewHost: DiagnosticWebViewHost.activityDirect,
      renderingMode: 'nativeActivityExperimental',
      generationId: 17,
    );
    checkExport(event);
    expect(event.fields, {
      'phase': 'failed',
      'navigationEpoch': 8,
      'durationMs': 21000,
      'pageCategory': 'gameEntry',
      'errorCode': -2,
      'isMainFrame': false,
      'webViewHost': 'activityDirect',
      'renderingMode': 'nativeActivityExperimental',
      'generationId': 17,
    });
    expect(jsonEncode(event.toJson()), isNot(contains('https://')));
    expect(
      () => DiagnosticEvent.gameLoad(
        occurredAt: DateTime.utc(2026, 10, 7),
        event: const GameLoadEvent(
          phase: GameLoadPhase.retry,
          navigationEpoch: 1,
          durationMs: 0,
          pageCategory: GamePageCategory.other,
        ),
        webViewHost: DiagnosticWebViewHost.flutterPlatformView,
        renderingMode: 'https://example.invalid/?account=secret',
      ),
      throwsA(isA<DiagnosticPrivacyViolation>()),
    );
  });

  test('slow api event contains metrics but no request or response body', () {
    final event = DiagnosticEvent.slowApi(
      occurredAt: DateTime.utc(2026, 8, 13),
      path: '/kcsapi/api_port/port',
      responseBytes: 18432,
      queueWaitMicros: 100,
      decodeMicros: 200,
      dispatchMicros: 300,
      outcome: DiagnosticOutcome.success,
      usedSynchronousFallback: true,
    );

    checkExport(event);
    final encoded = jsonEncode(event.toJson());
    expect(encoded, contains('/kcsapi/api_port/port'));
    expect(encoded, contains('18432'));
    expect(encoded, isNot(contains('requestParams')));
    expect(encoded, isNot(contains('responseBody')));
    expect(encoded, isNot(contains('decodedEnvelope')));
    expect(encoded, contains('"usedSynchronousFallback":true'));
  });

  test('fixed error stores only type code and safe stack', () {
    final event = DiagnosticEvent.fixedError(
      occurredAt: DateTime.utc(2026, 8, 13),
      component: DiagnosticComponent.database,
      errorType: 'DatabaseException',
      code: DiagnosticErrorCode.operationFailed,
      stack: StackTrace.fromString(
        '#0 Foo.run (package:yahagi_kancolle_browser/src/foo.dart:4:2)',
      ),
    );

    checkExport(event);
    final encoded = jsonEncode(event.toJson());
    expect(encoded, contains('DatabaseException'));
    expect(encoded, contains('operationFailed'));
    expect(encoded, isNot(contains('message')));
    expect(encoded, isNot(contains('src/foo.dart')));
  });

  test('performance sample keeps host renderer and memory classifications', () {
    final event = DiagnosticEvent.performanceSample(
      occurredAt: DateTime.utc(2026, 8, 13),
      uptimeMs: 60000,
      pssKb: 900000,
      javaHeapKb: 120000,
      nativeHeapKb: 80000,
      graphicsKb: 210000,
      privateOtherKb: 70000,
      systemAvailableKb: 1800000,
      webViewHost: DiagnosticWebViewHost.activityDirect,
      renderer: DiagnosticGameRenderer.webgl,
      generationId: 17,
      totalFrames: 3600,
      over16Ms: 120,
      over33Ms: 40,
      over100Ms: 6,
      maxFrameMicros: 120000,
      pendingApiEvents: 3,
      activeApiPath: '/kcsapi/api_start2/getData',
      backgroundDecodeFallbacks: 2,
      databaseBytes: 8192,
    );

    checkExport(event);
    final encoded = jsonEncode(event.toJson());
    expect(encoded, contains('activityDirect'));
    expect(encoded, contains('webgl'));
    expect(encoded, contains('"generationId":17'));
    expect(encoded, contains('"graphicsKb":210000'));
    expect(encoded, contains('"backgroundDecodeFallbacks":2'));
    expect(encoded, contains('/kcsapi/api_start2/getData'));
    expect(encoded, isNot(contains('responseBody')));
    expect(encoded, isNot(contains('requestParams')));
    expect(encoded, isNot(contains('"previousExitReason"')));
  });

  test('fixed error can carry a sanitized runtime context', () {
    final event = DiagnosticEvent.fixedError(
      occurredAt: DateTime.utc(2026, 8, 19),
      component: DiagnosticComponent.webView,
      errorType: 'PlatformException',
      code: DiagnosticErrorCode.platformUnavailable,
      renderingMode: 'nativeActivityExperimental',
      webViewHost: DiagnosticWebViewHost.activityDirect,
      renderer: DiagnosticGameRenderer.webgl,
      generationId: 17,
      lifecycle: DiagnosticLifecycleState.resumed,
      pssKb: 900000,
      graphicsKb: 210000,
      privateOtherKb: 70000,
      systemAvailableKb: 1200000,
      lowMemory: false,
    );

    checkExport(event);
    final encoded = jsonEncode(event.toJson());
    expect(encoded, contains('nativeActivityExperimental'));
    expect(encoded, contains('activityDirect'));
    expect(encoded, contains('"generationId":17'));
    expect(encoded, contains('"graphicsKb":210000'));
    expect(encoded, isNot(contains('api_token')));
  });

  test('startup snapshot records only the previous exit classification', () {
    final event = DiagnosticEvent.startupSnapshot(
      occurredAt: DateTime.utc(2026, 8, 19),
      uptimeMs: 0,
      previousExitReason: 'lowMemory',
    );

    checkExport(event);
    final encoded = jsonEncode(event.toJson());
    expect(encoded, contains('startupSnapshot'));
    expect(encoded, contains('lowMemory'));
    expect(encoded, isNot(contains('cookie')));
    expect(encoded, isNot(contains('account')));
  });

  test('event fields are immutable', () {
    final event = DiagnosticEvent.lifecycle(
      occurredAt: DateTime.utc(2026, 8, 13),
      state: DiagnosticLifecycleState.started,
      uptimeMs: 0,
    );

    checkExport(event);
    expect(() => event.fields['state'] = 'tampered', throwsUnsupportedError);
  });
}

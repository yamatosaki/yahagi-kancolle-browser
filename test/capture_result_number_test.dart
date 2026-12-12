import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'package:yahagi_kancolle_browser/src/bridge/captured_api_event.dart';
import 'package:yahagi_kancolle_browser/src/capture/game_capture_port.dart';

void main() {
  var checks = 0;
  for (final binary in [true, false]) {
    for (final entry in <String, int?>{
      '1': 1,
      '0': 0,
      '1.0': 1,
      '1.5': null,
      '1e309': null,
      '-1e309': null,
      '"bad"': null,
    }.entries) {
      checks++;
      final input = entry.key;
      final expected = entry.value;
      test('API result $input binary=$binary', () {
        final body = 'svdata={"api_result":$input}';
        final event =
            AndroidCaptureEvent.decode({
                  'kind': 'kcsapi_response',
                  'version': 1,
                  'path': '/kcsapi/api_start2/getData',
                  'method': 'POST',
                  'requestParams': <String, Object?>{},
                  'statusCode': 200,
                  'transport': 'xhr',
                  'sourceOrigin': 'https://example.invalid',
                  'sequence': checks,
                  'capturedAt': '2026-01-01T00:00:00Z',
                  if (binary)
                    'responseBodyBytes': utf8.encode(body)
                  else
                    'responseBody': body,
                })
                as CapturedApiEvent;
        expect(event.apiResult, expected);
      });
    }
  }
}

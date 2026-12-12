import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_event.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_export_service.dart';
import 'package:yahagi_kancolle_browser/src/diagnostics/diagnostic_storage.dart';

import 'diagnostic_export_service_test.dart' show FakeDiagnosticPlatformPort;

void main() {
  late Directory root;
  late DiagnosticStorage storage;
  final now = DateTime.now().toUtc();
  DiagnosticEvent event(int id, DateTime t) => DiagnosticEvent.lifecycle(
    occurredAt: t,
    state: DiagnosticLifecycleState.resumed,
    uptimeMs: id,
  );
  DiagnosticExportService exporter({
    required int limit,
    FakeDiagnosticPlatformPort? platform,
  }) => DiagnosticExportService(
    storage: storage,
    exportDirectory: Directory('${root.path}/exports'),
    platform: platform ?? FakeDiagnosticPlatformPort(),
    appVersion: 'synthetic',
    now: () => now,
    maxExportBytes: limit,
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('b-isolated-diag');
    storage = DiagnosticStorage(directory: root, now: () => now);
  });
  tearDown(() async {
    if (root.absolute.path.startsWith(
      '${Directory.systemTemp.absolute.path}${Platform.pathSeparator}b-isolated-diag',
    )) {
      await root.delete(recursive: true);
    }
  });
  test(
    'appending after eight days must not renew an expired log segment',
    () async {
      final old = now.subtract(const Duration(days: 8));
      final earlier = DiagnosticStorage(directory: root, now: () => old);
      await earlier.appendAll([event(1, old)]);
      final file = root.listSync().whereType<File>().single;
      await file.setLastModified(old);
      await storage.appendAll([event(2, now)]);
      expect(await storage.readRecords().toList(), [event(2, now).toJson()]);
      expect(await file.exists(), isFalse);
    },
  );
  test('export before the first append ignores expired segments', () async {
    final old = now.subtract(const Duration(days: 8));
    await storage.appendAll([event(1, old)]);
    await root.listSync().whereType<File>().single.setLastModified(old);
    final file = await exporter(limit: 4096).exportAndShare();
    final output = jsonDecode(await file.readAsString()) as Map;
    expect(output['records'], isEmpty);
    expect(output['retention']['truncated'], isFalse);
  });
  test(
    'a later good diagnostic batch remains readable after a truncated tail',
    () async {
      await storage.appendAll([event(1, now)]);
      final file = root.listSync().whereType<File>().single;
      await file.writeAsString('{partial', mode: FileMode.append, flush: true);
      await storage.appendAll([event(2, now), event(3, now)]);
      final seen = await storage.readRecords().toList();
      expect(seen, contains(equals(event(3, now).toJson())));
      expect(seen, [
        for (final i in [1, 2, 3]) event(i, now).toJson(),
      ]);
    },
  );
  test(
    'old files with bad lines and a split UTF-8 tail survive restart',
    () async {
      final legacy = File('${root.path}/diagnostic-1-0.jsonl');
      await legacy.writeAsBytes([
        ...utf8.encode('${jsonEncode(event(1, now).toJson())}\r\n{bad}\n'),
        ...utf8.encode('${jsonEncode(event(2, now).toJson())}\n{"state":"'),
        0xe6,
        0x97,
      ]);
      await storage.appendAll([event(3, now)]);
      expect(await storage.readRecords().toList(), [
        for (final i in [1, 2, 3]) event(i, now).toJson(),
      ]);
      expect(await storage.readRecords(newestFirst: true).toList(), [
        for (final i in [3, 2, 1]) event(i, now).toJson(),
      ]);
    },
  );
  test('a damaged line never hides a later privacy violation', () async {
    final legacy = File('${root.path}/diagnostic-1-0.jsonl');
    await legacy.writeAsString('{bad}\n{"fields":{"password":"TEST_ONLY"}}\n');
    final platform = FakeDiagnosticPlatformPort();
    await expectLater(
      exporter(limit: 4096, platform: platform).exportAndShare(),
      throwsA(isA<DiagnosticExportPrivacyException>()),
    );
    expect(platform.sharedPaths, isEmpty);
    expect(await Directory('${root.path}/exports').list().toList(), isEmpty);
  });
  test(
    'truncated diagnostic export prioritizes newest samples and marks truncation',
    () async {
      final records = List.generate(
        24,
        (i) => event(i, now.subtract(Duration(seconds: 24 - i))),
      );
      await storage.appendAll(records);
      final file = await DiagnosticExportService(
        storage: storage,
        exportDirectory: Directory('${root.path}/exports'),
        platform: FakeDiagnosticPlatformPort(),
        appVersion: 'synthetic',
        maxExportBytes: 4096,
      ).exportAndShare();
      final output = jsonDecode(await file.readAsString()) as Map;
      final actual = output['records'] as List;
      expect(actual, isNotEmpty);
      expect(await file.length(), lessThanOrEqualTo(4096));
      expect(
        [output['retention']['truncated'], actual.last['fields']['uptimeMs']],
        [actual.length < records.length, 23],
      );
    },
  );
  test('exact UTF-8 fit and one byte over select by event time', () async {
    final t = DateTime.utc(2026, 11, 10);
    final newest = DiagnosticEvent.webViewState(
      occurredAt: t.add(const Duration(microseconds: 1)),
      state: '描画完了',
      durationMs: 7,
    );
    final oldest = event(1, t);
    await storage.appendAll([newest, oldest]);
    final full = await exporter(limit: 4096).exportAndShare();
    final length = await full.length();
    final exact = await exporter(limit: length).exportAndShare();
    final complete = jsonDecode(await exact.readAsString()) as Map;
    expect(await exact.length(), length);
    expect(complete['retention']['truncated'], isFalse);
    expect(complete['records'], [oldest.toJson(), newest.toJson()]);
    final smaller = await exporter(limit: length - 1).exportAndShare();
    final shortened = jsonDecode(await smaller.readAsString()) as Map;
    expect(await smaller.length(), lessThan(length));
    expect(shortened['retention']['truncated'], isTrue);
    expect(shortened['records'], [newest.toJson()]);
  });
  test(
    'numeric rotations and restart preserve same-time append order',
    () async {
      DiagnosticStorage reopen() => DiagnosticStorage(
        directory: root,
        now: () => now,
        maxSegmentBytes: 1,
      );
      final samples = List.generate(14, (i) => event(i, now));
      await reopen().appendAll(samples.take(12).toList());
      storage = reopen();
      await storage.appendAll(samples.skip(12).toList());
      expect((await storage.inspect()).segmentCount, samples.length);
      expect(await storage.readRecords(newestFirst: true).toList(), [
        for (final sample in samples.reversed) sample.toJson(),
      ]);
      final file = await exporter(limit: 1500).exportAndShare();
      final output = jsonDecode(await file.readAsString()) as Map;
      final records = output['records'] as List;
      expect(records, isNotEmpty);
      expect(records.length, lessThan(samples.length));
      expect(output['retention']['truncated'], isTrue);
      expect(await file.length(), lessThanOrEqualTo(1500));
      expect(records, [
        for (final sample in samples.skip(samples.length - records.length))
          sample.toJson(),
      ]);
    },
  );
  test('expired active files are not renewed within one session', () async {
    await storage.appendAll([event(1, now)]);
    final old = root.listSync().whereType<File>().single;
    await old.setLastModified(now.subtract(const Duration(days: 8)));
    await storage.appendAll([event(2, now)]);
    expect(await old.exists(), isFalse);
    expect(await storage.readRecords().toList(), [event(2, now).toJson()]);
  });
  test('rejects raw payloads before trimming and before saving', () async {
    final damaged = File('${root.path}/diagnostic-1-0.jsonl');
    await damaged.writeAsString(
      jsonEncode({
        'occurredAt': now
            .subtract(const Duration(seconds: 1))
            .toIso8601String(),
        'type': 'fixedError',
        'fields': {'responseBody': 'svdata={"api_result":1,"api_data":[42]}'},
      }),
    );
    await storage.appendAll(List.generate(40, (i) => event(i, now)));
    final platform = FakeDiagnosticPlatformPort();
    for (final limit in [1500, 100000]) {
      await expectLater(
        exporter(limit: limit, platform: platform).save(),
        throwsA(isA<DiagnosticExportPrivacyException>()),
      );
      expect(platform.savedPaths, isEmpty);
      expect(await Directory('${root.path}/exports').list().toList(), isEmpty);
      expect(await damaged.exists(), isTrue);
    }
  });
  test('even omitted native events must pass the status allowlist', () async {
    final legacy = File('${root.path}/diagnostic-1-0.jsonl');
    await legacy.writeAsString(
      jsonEncode({
        'occurredAt': now
            .subtract(const Duration(seconds: 1))
            .toIso8601String(),
        'type': 'kanxy',
        'fields': {'status': 'INVALID_TEST_STATUS'},
      }),
    );
    await storage.appendAll(List.generate(40, (i) => event(i, now)));
    final platform = FakeDiagnosticPlatformPort();
    await expectLater(
      exporter(limit: 1500, platform: platform).save(),
      throwsA(isA<DiagnosticExportPrivacyException>()),
    );
    expect(platform.savedPaths, isEmpty);
    expect(await Directory('${root.path}/exports').list().toList(), isEmpty);
  });
}

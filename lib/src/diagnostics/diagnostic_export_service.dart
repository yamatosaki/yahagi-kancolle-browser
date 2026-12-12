import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'diagnostic_platform_port.dart';
import 'diagnostic_privacy_policy.dart';
import 'diagnostic_storage.dart';

final class DiagnosticExportPrivacyException implements Exception {
  const DiagnosticExportPrivacyException();
}

final class DiagnosticExportService {
  DiagnosticExportService({
    required this.storage,
    required this.exportDirectory,
    required this.platform,
    required this.appVersion,
    DateTime Function()? now,
    this.maxExportBytes = 10 * 1024 * 1024,
  }) : _now = now ?? DateTime.now;

  final DiagnosticStorage storage;
  final Directory exportDirectory;
  final DiagnosticPlatformPort platform;
  final String appVersion;
  final int maxExportBytes;
  final DateTime Function() _now;
  final DiagnosticPrivacyPolicy _policy = DiagnosticPrivacyPolicy.v1();

  Future<String?> save() async {
    final file = await _createAuditedExport();
    try {
      return await platform.saveJson(file.path);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  Future<File> exportAndShare() async {
    final file = await _createAuditedExport();
    try {
      await platform.shareJson(file.path);
      return file;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  static final _generatedName = RegExp(
    r'^Yahagi-Diagnostics-\d{8}-\d{6}\.json$',
  );

  Stream<File> _generatedExports() async* {
    if (!await exportDirectory.exists()) return;
    await for (final entity in exportDirectory.list(followLinks: false)) {
      if (entity is File &&
          _generatedName.hasMatch(entity.uri.pathSegments.last)) {
        yield entity;
      }
    }
  }

  Future<void> clearGeneratedExports() async {
    await for (final file in _generatedExports()) {
      await file.delete();
    }
  }

  Future<File> _createAuditedExport() async {
    await exportDirectory.create(recursive: true);
    await _removeOldExports();
    final now = _now();
    final name = _fileName(now);
    final file = File('${exportDirectory.path}${Platform.pathSeparator}$name');
    try {
      final device = await platform.deviceSnapshot();
      await _writeExport(file, <String, Object?>{
        'formatVersion': 1,
        'exportedAt': now.toUtc().toIso8601String(),
        'application': <String, Object?>{'version': appVersion},
        'device': device.toJson(),
        'privacy': <String, Object?>{
          'loginSecretsIncluded': false,
          'sessionDataIncluded': false,
          'fullApiBodiesIncluded': false,
          'screenshotsIncluded': false,
          'automaticUpload': false,
        },
      });
      if (await file.length() > maxExportBytes) {
        throw const DiagnosticExportPrivacyException();
      }
      await _audit(file);
      return file;
    } on DiagnosticPrivacyViolation {
      if (await file.exists()) await file.delete();
      throw const DiagnosticExportPrivacyException();
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  Future<void> _writeExport(File file, Map<String, Object?> metadata) async {
    _policy.validateRecord(metadata);
    Uint8List prefix(bool truncated) {
      final json = jsonEncode({
        ...metadata,
        'retention': {
          'maxDays': storage.retention.inDays,
          'maxBytes': storage.maxTotalBytes,
          'truncated': truncated,
        },
      });
      return utf8.encode('${json.substring(0, json.length - 1)},"records":[');
    }

    // Store only the encoded samples that fit. Events may arrive out of
    // timestamp order, and equal timestamps must keep their original order.
    final samples = SplayTreeSet<({int at, int order, Uint8List bytes})>((
      a,
      b,
    ) {
      final byTime = a.at.compareTo(b.at);
      return byTime != 0 ? byTime : a.order.compareTo(b.order);
    });
    var header = prefix(false);
    final footer = utf8.encode(']}');
    var size = header.length + footer.length;
    var truncated = false;
    var order = 0;
    await for (final record in storage.readRecords()) {
      if (record['type'] == 'kanxy') {
        // Keep the native status allowlist in force even if this sample
        // will not fit into the final document.
        _policy.validateExportDocument({
          'records': [record],
        });
      }
      final timestamp = record['occurredAt'];
      final at = timestamp is String ? DateTime.tryParse(timestamp) : null;
      if (at == null) throw const DiagnosticExportPrivacyException();
      final bytes = utf8.encode(jsonEncode(record));
      size += bytes.length + (samples.isEmpty ? 0 : 1);
      samples.add((
        at: at.microsecondsSinceEpoch,
        order: order++,
        bytes: bytes,
      ));
      while (size > maxExportBytes && samples.isNotEmpty) {
        final oldest = samples.first;
        samples.remove(oldest);
        size -= oldest.bytes.length + (samples.isEmpty ? 0 : 1);
        if (!truncated) {
          truncated = true;
          size -= header.length;
          header = prefix(true);
          size += header.length;
        }
      }
    }
    if (size > maxExportBytes) throw const DiagnosticExportPrivacyException();
    final document = BytesBuilder(copy: false)..add(header);
    final comma = utf8.encode(',');
    for (final sample in samples) {
      if (document.length > header.length) document.add(comma);
      document.add(sample.bytes);
    }
    document.add(footer);
    await file.writeAsBytes(document.takeBytes(), flush: true);
  }

  Future<void> _audit(File file) async {
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, Object?> ||
          decoded.keys.toSet().difference(<String>{
            'formatVersion',
            'exportedAt',
            'application',
            'device',
            'retention',
            'records',
            'privacy',
          }).isNotEmpty) {
        throw const DiagnosticExportPrivacyException();
      }
      _policy.validateExportDocument(decoded);
    } on DiagnosticPrivacyViolation {
      throw const DiagnosticExportPrivacyException();
    } on FormatException {
      throw const DiagnosticExportPrivacyException();
    }
  }

  Future<void> _removeOldExports() async {
    final cutoff = _now().subtract(const Duration(hours: 24));
    await for (final entity in _generatedExports()) {
      if ((await entity.lastModified()).isBefore(cutoff)) {
        await entity.delete();
      }
    }
  }

  static String _fileName(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return 'Yahagi-Diagnostics-${value.year}${two(value.month)}${two(value.day)}-'
        '${two(value.hour)}${two(value.minute)}${two(value.second)}.json';
  }
}

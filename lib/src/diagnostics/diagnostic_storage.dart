import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'diagnostic_event.dart';
import 'diagnostic_privacy_policy.dart';

abstract interface class DiagnosticSink {
  Future<void> appendAll(List<DiagnosticEvent> events);
}

final class DiagnosticStorageState {
  const DiagnosticStorageState({
    required this.totalBytes,
    required this.segmentCount,
    this.oldestRecordAt,
  });

  final int totalBytes;
  final int segmentCount;
  final DateTime? oldestRecordAt;
}

final class DiagnosticStorage implements DiagnosticSink {
  DiagnosticStorage({
    required this.directory,
    this.maxTotalBytes = 10 * 1024 * 1024,
    this.maxSegmentBytes = 2 * 1024 * 1024,
    this.retention = const Duration(days: 7),
    DateTime Function()? now,
  }) : assert(maxTotalBytes > 0),
       assert(maxSegmentBytes > 0),
       _now = now ?? DateTime.now;

  final Directory directory;
  final int maxTotalBytes;
  final int maxSegmentBytes;
  final Duration retention;
  final DateTime Function() _now;
  final DiagnosticPrivacyPolicy _policy = DiagnosticPrivacyPolicy.v1();
  int _sequence = 0;
  ({String path, int bytes, int day})? _lastWrite;

  @override
  Future<void> appendAll(List<DiagnosticEvent> events) async {
    if (events.isEmpty) return;
    await directory.create(recursive: true);
    final now = _now().toUtc();
    final day = now.microsecondsSinceEpoch ~/ Duration.microsecondsPerDay;
    File? file;
    var segmentBytes = 0;
    final pending = BytesBuilder(copy: false);

    Future<void> writePending() async {
      if (pending.isEmpty) return;
      final destination = file!;
      _lastWrite = null;
      await destination.writeAsBytes(
        pending.takeBytes(),
        mode: FileMode.append,
        flush: false,
      );
      _lastWrite = (path: destination.path, bytes: segmentBytes, day: day);
    }

    try {
      for (final event in events) {
        final json = event.toJson();
        _policy.validateRecord(json);
        final bytes = utf8.encode('${jsonEncode(json)}\n');
        if (file == null) {
          final files = await _segments();
          final last = files.lastOrNull;
          final previous = _lastWrite;
          // Only extend a known, complete batch. After a restart, failed
          // write, day change or unexpected tail, leave old bytes intact.
          if (last != null &&
              previous != null &&
              previous.path == last.path &&
              previous.day == day &&
              !(await last.lastModified()).isBefore(now.subtract(retention)) &&
              await last.length() == previous.bytes) {
            file = last;
            segmentBytes = previous.bytes;
          } else {
            file = _newSegment(now);
          }
        }
        if (segmentBytes > 0 && segmentBytes + bytes.length > maxSegmentBytes) {
          await writePending();
          file = _newSegment(now);
          segmentBytes = 0;
        }
        pending.add(bytes);
        segmentBytes += bytes.length;
      }
    } finally {
      // Preserve the valid prefix if validation of a later event fails.
      await writePending();
    }
    await prune();
  }

  Future<DiagnosticStorageState> inspect() async {
    if (!await directory.exists()) {
      return const DiagnosticStorageState(totalBytes: 0, segmentCount: 0);
    }
    final files = await _segments();
    var total = 0;
    DateTime? oldest;
    for (final file in files) {
      total += await file.length();
      final modified = await file.lastModified();
      if (oldest == null || modified.isBefore(oldest)) oldest = modified;
    }
    return DiagnosticStorageState(
      totalBytes: total,
      segmentCount: files.length,
      oldestRecordAt: oldest,
    );
  }

  Future<void> prune() async {
    if (!await directory.exists()) return;
    final cutoff = _now().toUtc().subtract(retention);
    final sizes = <File, int>{};
    var total = 0;
    for (final file in await _segments()) {
      if ((await file.lastModified()).toUtc().isBefore(cutoff)) {
        await file.delete();
        continue;
      }
      final size = await file.length();
      sizes[file] = size;
      total += size;
    }
    for (final entry in sizes.entries) {
      if (total <= maxTotalBytes) break;
      await entry.key.delete();
      total -= entry.value;
    }
  }

  Stream<Map<String, Object?>> readRecords({bool newestFirst = false}) async* {
    final cutoff = _now().toUtc().subtract(retention);
    final files = await _segments();
    final ordered = newestFirst ? files.reversed : files;
    for (final file in ordered) {
      if ((await file.lastModified()).isBefore(cutoff)) continue;
      // Split by byte boundaries before strict UTF-8 decoding. A torn
      // multi-byte character must affect only its own JSONL record.
      final lines = file
          .openRead()
          .transform(latin1.decoder)
          .transform(const LineSplitter());
      final orderedLines = newestFirst
          ? Stream.fromIterable((await lines.toList()).reversed)
          : lines;
      await for (final line in orderedLines) {
        if (line.isEmpty) continue;
        try {
          final record = jsonDecode(utf8.decode(line.codeUnits));
          if (record is! Map<String, Object?>) continue;
          _policy.validateRecord(record);
          yield record;
        } on FormatException {
          // A malformed line does not exempt later lines from validation.
          continue;
        }
      }
    }
  }

  Future<void> clear() async {
    _lastWrite = null;
    if (!await directory.exists()) return;
    for (final file in await _segments()) {
      await file.delete();
    }
  }

  File _newSegment(DateTime now) {
    final timestamp = now.microsecondsSinceEpoch;
    return File(
      '${directory.path}${Platform.pathSeparator}diagnostic-$timestamp-${_sequence++}.jsonl',
    );
  }

  static final _segmentName = RegExp(r'^diagnostic-(-?\d+)-(\d+)\.jsonl$');

  Future<List<File>> _segments() async {
    if (!await directory.exists()) return <File>[];
    final files = <({File file, int timestamp, int sequence})>[];
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.jsonl')) continue;
      final name = _segmentName.firstMatch(p.basename(entity.path));
      if (name == null) continue;
      final timestamp = int.tryParse(name[1]!);
      final sequence = int.tryParse(name[2]!);
      if (timestamp == null || sequence == null) continue;
      if (_sequence <= sequence) _sequence = sequence + 1;
      files.add((file: entity, timestamp: timestamp, sequence: sequence));
    }
    files.sort((a, b) {
      final byTime = a.timestamp.compareTo(b.timestamp);
      if (byTime != 0) return byTime;
      final bySequence = a.sequence.compareTo(b.sequence);
      return bySequence != 0 ? bySequence : a.file.path.compareTo(b.file.path);
    });
    return [for (final segment in files) segment.file];
  }
}

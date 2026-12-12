import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/backup/record_backup.dart';
import 'package:yahagi_kancolle_browser/src/toolbox/composition_record_store.dart';

const _key = SharedPreferencesRecordBackupEnabledStore.key;
const _channel = MethodChannel('audit.offline/startup-backup');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (label, value, enabled) in <(String, Object?, bool)>[
    ('missing', null, false),
    ('explicit false', false, false),
    ('explicit true', true, true),
    ('string true', 'true', false),
    ('integer one', 1, false),
  ]) {
    test(
      'Backup startup with $label checks recovery without rewriting settings',
      () async {
        final input = <String, Object>{_key: ?value, 'unrelated': 'retain'};
        final fixture = await _create(input);

        await fixture.service.start();
        await fixture.service.start();

        expect(fixture.service.enabled, enabled);
        expect(fixture.service.hasDirectory, isTrue);
        expect(fixture.service.maintenanceActive, isFalse);
        expect(fixture.service.pending, isFalse);
        expect(fixture.calls, ['hasDirectory']);
        expect(fixture.roots, 1);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), unorderedEquals(input.keys));
        for (final entry in input.entries) {
          expect(prefs.get(entry.key), entry.value, reason: entry.key);
        }
      },
    );
  }

  test(
    'A malformed backup toggle never bypasses a damaged recovery journal',
    () async {
      final fixture = await _create({_key: 'true'});
      final directory = await Directory(
        '${fixture.root.path}${Platform.pathSeparator}record_backup_restore',
      ).create();
      addTearDown(() async {
        if (await directory.exists()) await directory.delete();
      });
      final journal = await File(
        '${directory.path}${Platform.pathSeparator}invalid.yhb',
      ).writeAsString('synthetic only');
      addTearDown(() async {
        if (await journal.exists()) await journal.delete();
      });

      for (var i = 0; i < 2; i++) {
        await expectLater(fixture.service.start(), throwsFormatException);
        expect(await journal.readAsString(), 'synthetic only');
        expect(fixture.service.enabled, isFalse);
      }

      // Remove only this test's invalid file to simulate resolved maintenance.
      await journal.delete();
      await fixture.service.start();
      expect(fixture.service.enabled, isFalse);
      expect(fixture.calls, ['hasDirectory', 'hasDirectory', 'hasDirectory']);
      expect((await SharedPreferences.getInstance()).get(_key), 'true');
    },
  );
}

Future<_Fixture> _create(Map<String, Object> input) async {
  SharedPreferences.setMockInitialValues(Map.of(input));
  final root = await Directory.systemTemp.createTemp('audit-start-backup-');
  addTearDown(() async {
    await root.delete();
  });
  final fixture = _Fixture(root);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, (call) async {
    fixture.calls.add(call.method);
    if (call.method != 'hasDirectory') {
      throw StateError('Unexpected backup document operation');
    }
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  addTearDown(fixture.session.dispose);
  addTearDown(fixture.service.close);
  return fixture;
}

class _Fixture {
  _Fixture(this.root);

  final Directory root;
  final session = AccountSession();
  final calls = <String>[];
  int roots = 0;
  late final service = RecordBackupService(
    session: session,
    port: const AndroidBackupDocumentPort(channel: _channel),
    installationId: 'synthetic',
    databaseFor: (_) => throw StateError('No signed-in account'),
    compositionStore: FileCompositionRecordStore(
      rootDirectory: () async {
        roots++;
        return root;
      },
    ),
  );
}

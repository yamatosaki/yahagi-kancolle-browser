import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/development/development_repository.dart';
import 'package:yahagi_kancolle_browser/src/development/development_workbench_state_store.dart';
import 'package:yahagi_kancolle_browser/src/development/equipment_development_page.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';

void main() {
  const formula = DevelopmentWorkbenchMode.formula;
  const calculator = DevelopmentWorkbenchMode.calculator;
  const targetButton = Key('development-open-target-picker');
  const targetDialog = Key('development-target-dialog');
  const target = Key('development-equipment-7');
  const secretary = Key('development-secretary-picker');
  const option = Key('development-secretary-option-first#1');

  for (final switchBack in [false, true]) {
    testWidgets(
      'old equipment tap before the next frame is ignored, return=$switchBack',
      (tester) async {
        final f = await _mount(tester, formula);
        await _open(tester, targetButton);
        final tap = tester.widget<InkWell>(find.byKey(target)).onTap!;
        f.session.selectMember(202);
        if (switchBack) f.session.selectMember(101);
        tap();
        await tester.pumpAndSettle();
        expect(f.writes, isEmpty);
        expect(find.byKey(targetDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('secretary result in flight cannot save to another member', (
    tester,
  ) async {
    final f = await _mount(tester, calculator);
    await _open(tester, secretary);
    // Pop synchronously and change accounts before the await continuation.
    tester.widget<InkWell>(find.byKey(option)).onTap!();
    f.session.selectMember(202);
    await tester.pumpAndSettle();
    expect(f.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('account change dismisses search and its underlying picker', (
    tester,
  ) async {
    final f = await _mount(tester, formula);
    await _open(tester, targetButton);
    await _open(tester, const Key('development-search-button'));
    final search = find.byKey(const Key('development-search-dialog'));
    expect(search, findsOneWidget);
    f.session.selectMember(202);
    await tester.pumpAndSettle();
    expect(search, findsNothing);
    expect(find.byKey(targetDialog), findsNothing);
    expect(f.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing the page retires its picker and captured callback', (
    tester,
  ) async {
    final f = await _mount(tester, formula);
    await _open(tester, targetButton);
    final tap = tester.widget<InkWell>(find.byKey(target)).onTap!;
    f.visible.value = false;
    await tester.pumpAndSettle();
    tap();
    expect(f.writes, isEmpty);
    expect(find.byKey(targetDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('same account can use the target and secretary pickers', (
    tester,
  ) async {
    final f = await _mount(tester, formula);
    await _open(tester, targetButton);
    await tester.tap(find.byKey(target));
    await tester.pumpAndSettle();
    expect(f.writes.last.$1, 101);
    expect(f.writes.last.$2.targetIds, [7]);
    await tester.tap(find.byKey(const Key('development-target-close')));
    await tester.pumpAndSettle();
    f.mode.value = calculator;
    await tester.pumpAndSettle();
    await _open(tester, secretary);
    await tester.tap(find.byKey(option));
    await tester.pumpAndSettle();
    expect(f.writes.last.$1, 101);
    expect(f.writes.last.$2.followsCurrentFlagship, isFalse);
    expect(f.writes.last.$2.selectedPoolKey, 'first#1');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _open(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<_Fixture> _mount(
  WidgetTester tester,
  DevelopmentWorkbenchMode mode,
) async {
  final f = _Fixture(mode);
  addTearDown(f.dispose);
  final repository = DevelopmentRepository(
    loadString: (_) async => jsonEncode(_snapshot),
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ListenableBuilder(
          listenable: Listenable.merge([f.session, f.visible, f.mode]),
          builder: (context, _) => f.visible.value
              ? EquipmentDevelopmentPage(
                  key: ObjectKey(f.session.current),
                  state: const GameState(
                    hasPortData: true,
                    masterSlotItemTypes: {1: '测试类别'},
                  ),
                  accountSession: f.session,
                  stateStore: f,
                  mode: f.mode.value,
                  repository: repository,
                )
              : const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(f.writes, isEmpty);
  return f;
}

class _Fixture implements DevelopmentWorkbenchStateStore {
  _Fixture(DevelopmentWorkbenchMode mode) : mode = ValueNotifier(mode);

  final session = AccountSession(initialMemberId: 101);
  final visible = ValueNotifier(true);
  final ValueNotifier<DevelopmentWorkbenchMode> mode;
  final writes = <(int, DevelopmentWorkbenchState)>[];

  @override
  Future<DevelopmentWorkbenchState?> load() async => null;

  @override
  Future<void> save(DevelopmentWorkbenchState state) async {
    writes.add((session.current.memberId, state));
  }

  void dispose() {
    session.dispose();
    visible.dispose();
    mode.dispose();
  }
}

const _snapshot = {
  'schema_version': 1,
  'generated_at': '2026-01-01T00:00:00Z',
  'source': {
    'repository': 'https://example.invalid',
    'commit': 'synthetic',
    'hashes': {'pool': 'synthetic'},
  },
  'equipment': [
    {
      'id': 7,
      'name': '测试装备',
      'type_id': 1,
      'minimum_resources': [10, 10, 10, 10],
    },
  ],
  'pools': [
    {
      'pool_key': 'first#1',
      'name': 'first',
      'labels': {'zh': '测试-甲', 'zh_Hant': '測試-甲', 'ja': 'テスト-甲'},
      'descriptions': {'zh': '甲', 'zh_Hant': '甲', 'ja': '甲'},
      'pool_id': 1,
      'ship_ids': [101],
      'drop_rates': {'7': 2},
      'criteria': {
        'ship_types': [],
        'class_types': [],
        'ship_names': [],
        'ship_ids': [],
        'excluded_ship_ids': [],
      },
    },
  ],
  'secretaries': [],
};

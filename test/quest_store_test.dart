import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_controller.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state_serializer.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_catalog.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_center_page.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_progress_engine.dart';
import 'package:yahagi_kancolle_browser/src/quest/shared_preferences_quest_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  const row = {
    'id': 101,
    'title': 'legacy',
    'detail': '',
    'category': 1,
    'type': 4,
    'state': 2,
    'progressFlag': 0,
  };

  testWidgets('legacy ledger without materials opens its rewards', (
    tester,
  ) async {
    final storage = PreferencesQuestProgressStorage();
    await storage.write(
      1001,
      jsonEncode({
        'account': 1001,
        'active': [row],
      }),
    );
    final controller = GameStateController(
      initialState: const GameState(memberId: 1001),
      questProgress: QuestProgressEngine(goals: {}, storage: storage),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(
      MaterialApp(
        home: QuestCenterPage(
          controller: controller,
          catalog: QuestCatalog([]),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('quest-detail-tab-rewards')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(controller.state.quests[101]!.materials, [0, 0, 0, 0]);
  });

  test(
    'account cache eagerly reads four reward cells without shifting',
    () async {
      SharedPreferences.setMockInitialValues({
        'account.1001.quests.v1': jsonEncode([
          {
            ...row,
            'materials': [10, null, '20', 30.0, 40],
          },
          {
            ...row,
            'id': 102,
            'materials': [9],
          },
          {...row, 'id': 103, 'materials': false},
        ]),
      });
      final loaded = await SharedPreferencesQuestStore(
        memberId: 1001,
      ).loadQuests();
      expect(loaded[101]?.materials, [10, 0, 20, 30]);
      expect(loaded[102]?.materials, [9, 0, 0, 0]);
      expect(loaded[103]?.materials, [0, 0, 0, 0]);
    },
  );

  test('legacy game state pads missing reward cells in place', () {
    final restored = GameStateSerializer.deserialize(
      jsonEncode({
        'quests': {
          '101': {
            ...row,
            'materials': [10, '20'],
          },
          '102': row,
        },
      }),
    );
    expect(restored.quests[101]?.materials, [10, 20, 0, 0]);
    expect(restored.quests[102]?.materials, [0, 0, 0, 0]);
  });

  test(
    'SharedPreferencesQuestStore saves and loads quests successfully',
    () async {
      final store = SharedPreferencesQuestStore(memberId: 1001);
      final quests = <int, GameQuest>{
        101: GameQuest(
          id: 101,
          title: 'Test Quest',
          detail: 'Do something',
          category: 1,
          type: 2,
          state: 2,
          progressFlag: 1,
          materials: const [100, 200, 300, 400],
          updatedAt: DateTime.utc(2023, 1, 1),
        ),
      };

      await store.saveQuests(quests);

      final loadedQuests = await store.loadQuests();
      expect(loadedQuests.length, 1);
      expect(loadedQuests[101]?.title, 'Test Quest');
      expect(loadedQuests[101]?.materials, [100, 200, 300, 400]);
      expect(loadedQuests[101]?.updatedAt, DateTime.utc(2023, 1, 1));
    },
  );

  test('SharedPreferencesQuestStore clearQuests removes quests', () async {
    final store = SharedPreferencesQuestStore(memberId: 1001);
    final quests = <int, GameQuest>{
      101: GameQuest(
        id: 101,
        title: 'Test Quest',
        detail: 'Do something',
        category: 1,
        type: 2,
        state: 2,
        progressFlag: 1,
      ),
    };

    await store.saveQuests(quests);
    await store.clearQuests();

    final loadedQuests = await store.loadQuests();
    expect(loadedQuests.isEmpty, isTrue);
  });

  test(
    'SharedPreferencesQuestStore restores F96 without false completion',
    () async {
      final store = SharedPreferencesQuestStore(memberId: 1001);
      const quests = <int, GameQuest>{
        1101: GameQuest(
          id: 1101,
          title: 'F96',
          detail: '',
          category: 6,
          type: 4,
          state: 2,
          progressFlag: 2,
          progressCurrent: 8,
          progressRequired: 8,
          localCompletionVerified: false,
        ),
      };

      await store.saveQuests(quests);
      final restored = await store.loadQuests();

      expect(restored[1101]?.progressCurrent, 8);
      expect(restored[1101]?.progressRequired, 8);
      expect(restored[1101]?.localCompletionVerified, isFalse);
      expect(restored[1101]?.isCompleted, isFalse);
    },
  );

  test(
    'account quest cache migrates completion verification by quest',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'account.1001.quests.v1':
            '[{"id":1101,"title":"F96","detail":"","category":6,'
            '"type":4,"state":2,"progressFlag":2,"progressCurrent":8,'
            '"progressRequired":8},{"id":503,"title":"repair quest",'
            '"detail":"","category":5,"type":1,"state":2,'
            '"progressFlag":2,"progressCurrent":5,"progressRequired":5}]',
      });

      final restored = await SharedPreferencesQuestStore(
        memberId: 1001,
      ).loadQuests();

      expect(restored[1101]?.progressCurrent, 8);
      expect(restored[1101]?.localCompletionVerified, isFalse);
      expect(restored[1101]?.isCompleted, isFalse);
      expect(restored[503]?.progressCurrent, 5);
      expect(restored[503]?.localCompletionVerified, isNull);
      expect(restored[503]?.isCompleted, isTrue);
    },
  );

  test('account quest cache removes hard line breaks from details', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'account.1001.quests.v1':
          '[{"id":439,"title":"兵站強化遠征任務",'
          '"detail":"ボーキサイト輸送任務」及び\\r\\n「南西方面航空偵察作戦」",'
          '"category":4,"type":1,"state":2,"progressFlag":0}]',
    });

    final restored = await SharedPreferencesQuestStore(
      memberId: 1001,
    ).loadQuests();

    expect(restored[439]?.detail, 'ボーキサイト輸送任務」及び「南西方面航空偵察作戦」');
  });

  for (final entry in <String, String>{
    'null': 'null',
    'wrong type': '"not-a-bool"',
  }.entries) {
    test(
      'corrupt F96 quest-store verification (${entry.key}) is safe',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'account.1001.quests.v1':
              '[{"id":1101,"title":"F96","detail":"","category":6,'
              '"type":4,"state":2,"progressFlag":2,"progressCurrent":8,'
              '"progressRequired":8,"localCompletionVerified":${entry.value}}]',
        });

        final restored = await SharedPreferencesQuestStore(
          memberId: 1001,
        ).loadQuests();

        expect(restored[1101]?.localCompletionVerified, isFalse);
        expect(restored[1101]?.isCompleted, isFalse);
      },
    );

    test(
      'corrupt ordinary quest-store verification (${entry.key}) keeps semantics',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'account.1001.quests.v1':
              '[{"id":503,"title":"repair quest","detail":"",'
              '"category":5,"type":1,"state":2,"progressFlag":2,'
              '"progressCurrent":5,"progressRequired":5,'
              '"localCompletionVerified":${entry.value}}]',
        });

        final restored = await SharedPreferencesQuestStore(
          memberId: 1001,
        ).loadQuests();

        expect(restored[503]?.localCompletionVerified, isNull);
        expect(restored[503]?.isCompleted, isTrue);
      },
    );
  }
}

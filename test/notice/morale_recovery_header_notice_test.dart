import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/game_state/game_state.dart';
import 'package:yahagi_kancolle_browser/src/notice/game_info_notice_controller.dart';
import 'package:yahagi_kancolle_browser/src/quest/quest_completion_drawer.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/top_notice_kind.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

void main() {
  late LayoutSettingsController settings;
  late TopNoticeController notices;
  late AccountSession session;
  late GameInfoNoticeController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await LayoutSettingsController.load(
      SharedPreferencesLayoutSettingsStore(),
    );
    await settings.setLocaleCode('zh');
    notices = TopNoticeController();
    session = AccountSession()..selectMember(1);
    controller = GameInfoNoticeController(
      stateProvider: () => GameState.empty,
      accountSession: session,
      layoutSettingsController: settings,
      topNoticeController: notices,
    );
  });

  tearDown(() {
    controller.dispose();
    notices.dispose();
    settings.dispose();
    session.dispose();
  });

  void postMorale({bool estimated = true}) => controller.postMoraleRecovery(
    fleetName: '3图打捞队',
    minimumCondition: 46,
    estimated: estimated,
  );

  testWidgets('morale uses the shared toolbar slot and its own deadline', (
    tester,
  ) async {
    await settings.setTopNoticeDurationSeconds(10);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestCompletionDrawerHost(
            controller: notices,
            child: const QuestCompletionHeaderSlot(
              toolbarVisible: true,
              child: Text('toolbar'),
            ),
          ),
        ),
      ),
    );
    postMorale();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('3图打捞队 · 最低士气预计已达 46'), findsOneWidget);
    notices.show(
      message: '任务达成',
      tone: TopNoticeTone.quest,
      duration: const Duration(seconds: 2),
    );
    await tester.pump();
    expect(find.text('任务达成'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('任务达成'), findsNothing);
    expect(notices.current?.tone, TopNoticeTone.moraleRecovery);
    await tester.pump(const Duration(milliseconds: 7750));
    expect(notices.notices, isEmpty);
  });

  testWidgets('morale preserves an ordinary notice deadline', (tester) async {
    notices.show(message: '装备开发', duration: const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    postMorale();
    expect(notices.notices.map((notice) => notice.tone), [
      TopNoticeTone.neutral,
      TopNoticeTone.moraleRecovery,
    ]);
    await tester.pump(const Duration(seconds: 1));
    expect(notices.current?.tone, TopNoticeTone.moraleRecovery);
    expect(notices.notices, hasLength(1));
    await tester.pump(const Duration(seconds: 4));
    expect(notices.notices, isEmpty);
  });

  testWidgets('long routine notice cannot hide morale in a narrow header', (
    tester,
  ) async {
    const slot = Key('narrow-notice-slot');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestCompletionDrawerHost(
            controller: notices,
            child: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 220,
                key: slot,
                child: QuestCompletionHeaderSlot(child: Text('toolbar')),
              ),
            ),
          ),
        ),
      ),
    );
    final routineMessage = '装备改修结果' * 30;
    notices.show(message: routineMessage);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    postMorale();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final morale = find.text('3图打捞队 · 最低士气预计已达 46');
    expect(
      tester.getTopLeft(morale).dx,
      lessThan(tester.getTopRight(find.byKey(slot)).dx),
    );
    expect(
      notices.notices.map((notice) => notice.message),
      contains(routineMessage),
    );
    await tester.pump(const Duration(seconds: 5));
  });

  for (final questFirst in [true, false]) {
    testWidgets(
      'narrow header shows both quest and morale when quest comes ${questFirst ? 'first' : 'last'}',
      (tester) async {
        const slot = Key('mixed-narrow-notice-slot');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: QuestCompletionDrawerHost(
                controller: notices,
                child: const Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    key: slot,
                    width: 246,
                    height: 40,
                    child: QuestCompletionHeaderSlot(
                      toolbarVisible: true,
                      child: Text('toolbar'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final questMessage = questFirst ? '任务达成 ${'远征' * 44}' : '任务达成';
        final fleet = questFirst ? '3图打捞队' : '3图打捞队${'演习' * 44}';
        final moraleMessage = '$fleet · 最低士气预计已达 49';
        void showQuest() {
          notices.show(
            message: questMessage,
            tone: TopNoticeTone.quest,
            duration: const Duration(seconds: 10),
          );
          notices.show(
            message: '第二条任务',
            tone: TopNoticeTone.quest,
            appendToCurrentBatch: true,
            duration: const Duration(seconds: 10),
          );
        }

        void showMorale() => controller.postMoraleRecovery(
          fleetName: fleet,
          minimumCondition: 49,
          estimated: true,
          watchId: 'preset:3',
        );

        if (questFirst) {
          showQuest();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          await tester.drag(
            find.byKey(const Key('header-notice-scroll')),
            const Offset(-300, 0),
          );
          await tester.pumpAndSettle();
          showMorale();
        } else {
          showMorale();
          showQuest();
        }
        notices.show(message: '削甲达成', tone: TopNoticeTone.debuff);
        notices.show(message: '装备开发', appendToCurrentBatch: true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        final quest = find.text(questMessage);
        final morale = find.text(moraleMessage);
        final viewport = tester.getRect(find.byKey(slot));
        for (final text in [quest, morale]) {
          expect(text.hitTestable(), findsOneWidget);
          final bounds = tester.getRect(text);
          expect(bounds.left, greaterThanOrEqualTo(viewport.left));
          expect(bounds.right, lessThanOrEqualTo(viewport.right));
        }
        if (!questFirst) {
          expect(
            tester.getSize(find.byTooltip(moraleMessage)).width,
            greaterThan(viewport.width / 2),
          );
        }
        await tester.tap(quest);
        await tester.pump();
        expect(quest, findsNothing);
        expect(
          notices.notices.map((notice) => notice.message),
          containsAll(['第二条任务', '削甲达成', moraleMessage]),
        );
        expect(notices.notices, hasLength(4));
        expect(morale.hitTestable(), findsOneWidget);
        final routine = find.text('装备开发');
        await tester.ensureVisible(routine);
        await tester.tap(routine);
        await tester.pump();
        expect(routine, findsNothing);
        expect(notices.notices, hasLength(3));
        expect(
          notices.notices.map((notice) => notice.message),
          contains(moraleMessage),
        );
        await tester.pump(const Duration(seconds: 10));
        expect(notices.notices, isEmpty);
      },
    );
  }

  testWidgets('morale respects shared settings and clears on account switch', (
    tester,
  ) async {
    await settings.setTopNoticeKindEnabled(
      TopNoticeKind.questCompletion,
      false,
    );
    postMorale(estimated: false);
    expect(notices.current?.message, '3图打捞队 · 最低士气已达 46');

    await settings.setTopNoticeKindEnabled(TopNoticeKind.moraleRecovery, false);
    expect(notices.notices, isEmpty);
    postMorale();
    expect(notices.notices, isEmpty);

    await settings.setTopNoticeKindEnabled(TopNoticeKind.moraleRecovery, true);
    await settings.setTopNoticeEnabled(false);
    postMorale();
    expect(notices.notices, isEmpty);
    await settings.setTopNoticeEnabled(true);
    postMorale();
    expect(notices.current?.tone, TopNoticeTone.moraleRecovery);
    session.selectMember(2);
    expect(notices.notices, isEmpty);
  });

  testWidgets(
    'disabling morale clears the whole batch and keeps the task notice',
    (tester) async {
      notices.show(message: '任务达成', tone: TopNoticeTone.quest);
      final quest = notices.current;
      postMorale();
      controller.postMoraleRecovery(
        fleetName: '6图打捞队',
        minimumCondition: 49,
        estimated: false,
        watchId: 'preset:6',
      );
      expect(notices.notices, hasLength(3));

      await settings.setTopNoticeKindEnabled(
        TopNoticeKind.moraleRecovery,
        false,
      );
      postMorale();
      expect(notices.notices, [quest]);
      await settings.setTopNoticeKindEnabled(
        TopNoticeKind.moraleRecovery,
        true,
      );
      expect(notices.notices, [quest]);
      await tester.pump(const Duration(seconds: 4));
      expect(notices.notices, isEmpty);
    },
  );

  testWidgets('morale resolves individual tracked fleets independently', (
    tester,
  ) async {
    postMorale();
    controller.postMoraleRecovery(
      fleetName: '6图打捞队',
      minimumCondition: 47,
      estimated: true,
      watchId: 'preset:6',
    );
    controller.postMoraleRecovery(
      fleetName: '6图打捞队',
      minimumCondition: 48,
      estimated: false,
      watchId: 'preset:6',
    );
    expect(notices.notices.map((notice) => notice.message), [
      '3图打捞队 · 最低士气预计已达 46',
      '6图打捞队 · 最低士气已达 48',
    ]);
    controller.clearMoraleRecoveryFor('preset:6');
    expect(notices.current?.message, '3图打捞队 · 最低士气预计已达 46');
    await tester.pump(const Duration(seconds: 5));
    expect(notices.notices, isEmpty);
  });

  testWidgets('fullscreen keeps both quest messages with debuff and morale', (
    tester,
  ) async {
    const channel = MethodChannel('app.yahagi.kancollebrowser/game_fullscreen');
    final payloads = <Map<Object?, Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'questNotice') {
        payloads.add(call.arguments as Map<Object?, Object?>);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: QuestCompletionDrawerHost(
          fullscreen: true,
          nativeQuestOverlay: true,
          controller: notices,
          child: const SizedBox.expand(),
        ),
      ),
    );
    notices.show(message: '任务达成', tone: TopNoticeTone.quest);
    notices.show(
      message: '待服务器确认',
      tone: TopNoticeTone.quest,
      appendToCurrentBatch: true,
    );
    notices.show(message: '削甲达成', tone: TopNoticeTone.debuff);
    postMorale();
    controller.postMoraleRecovery(
      fleetName: '6图打捞队',
      minimumCondition: 47,
      estimated: false,
      watchId: 'preset:6',
    );
    await tester.pump();
    expect(payloads.last['rows'], [
      '削甲达成',
      '任务达成',
      '待服务器确认',
      '士气提醒（2队） · 6图打捞队 · 最低士气已达 47',
    ]);
    controller.clearMoraleRecoveryFor('preset:6');
    await tester.pump();
    expect(payloads.last['rows'], [
      '削甲达成',
      '任务达成',
      '待服务器确认',
      '3图打捞队 · 最低士气预计已达 46',
    ]);
    controller.clearMoraleRecovery();
    await tester.pump();
    expect(payloads.last['rows'], ['削甲达成', '任务达成', '待服务器确认']);
    await tester.pump(const Duration(seconds: 4));
    expect(payloads.last, {'message': ''});
  });

  testWidgets('fullscreen drops queued morale after its switch turns off', (
    tester,
  ) async {
    const channel = MethodChannel('app.yahagi.kancollebrowser/game_fullscreen');
    final payloads = <Map<Object?, Object?>>[];
    final initialSend = Completer<void>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'questNotice') {
        payloads.add(call.arguments as Map<Object?, Object?>);
        if (payloads.length == 1) await initialSend.future;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        home: QuestCompletionDrawerHost(
          fullscreen: true,
          nativeQuestOverlay: true,
          controller: notices,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    expect(payloads, [
      {'message': ''},
    ]);
    notices.show(message: '任务达成', tone: TopNoticeTone.quest);
    notices.show(message: '削甲达成', tone: TopNoticeTone.debuff);
    postMorale();
    await settings.setTopNoticeKindEnabled(TopNoticeKind.moraleRecovery, false);
    expect(payloads, [
      {'message': ''},
    ]);
    initialSend.complete();
    await tester.pump();

    expect(payloads.every((payload) => !payload.containsKey('rows')), isTrue);
    expect(payloads.last, {'message': '削甲达成\n任务达成'});
    await tester.pump(const Duration(seconds: 4));
    expect(payloads.last, {'message': ''});
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

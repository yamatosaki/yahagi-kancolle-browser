import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'package:yahagi_kancolle_browser/src/account/account_profiles.dart';
import 'package:yahagi_kancolle_browser/src/account/account_session.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_channel.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_controller.dart';
import 'package:yahagi_kancolle_browser/src/browser/gadget_bypass_store.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_browser_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_connector.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_connector_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_page_new.dart';
import 'package:yahagi_kancolle_browser/src/settings/network_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

void main() {
  testWidgets('network account action keeps logout confirmation and success', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    expect(find.text('账号操作'), findsOneWidget);
    final logout = find.byKey(const Key('settings-logout-label'));
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(fixture.port.clearSessionCalls, 0);
    final l10n = lookupAppLocalizations(const Locale('zh'));
    await tester.tap(find.text(l10n.confirmClear));
    await tester.pumpAndSettle();
    expect(fixture.port.clearSessionCalls, 1);
    expect(fixture.port.loads, 1);
    expect(find.text(l10n.logoutSucceeded), findsOneWidget);
  });

  testWidgets('account switch cancels pending network logout', (tester) async {
    final fixture = _Fixture();
    addTearDown(fixture.dispose);
    await tester.pumpWidget(fixture.app());
    final logout = find.byKey(const Key('settings-logout-label'));
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    fixture.session.selectMember(2002);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(fixture.port.clearSessionCalls, 0);
    expect(fixture.port.loads, 0);
  });

  testWidgets(
    'account management has a compact entry and shows saved profiles on its own route',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());

      expect(find.text('当前为主号 · 已保存 2 个账号'), findsOneWidget);
      expect(find.text('副号'), findsNothing);
      expect(find.byKey(const Key('account-add')), findsNothing);

      await _openManagement(tester);
      expect(find.text('当前账号'), findsOneWidget);
      expect(find.text('其他账号'), findsOneWidget);
      expect(find.text('副号'), findsOneWidget);
      expect(find.text('夕凪 · 呉鎮守府'), findsOneWidget);
      expect(find.text('需要重新登录'), findsOneWidget);
      // Restoring a selected profile from disk does not establish a login.
      expect(find.text('已登录'), findsNothing);

      await tester.tap(find.byKey(const Key('account-row-1002')));
      await tester.pumpAndSettle();
      expect(fixture.switchedProfiles, [_Fixture.secondaryProfile]);
      expect(fixture.returnedToGame, 1);
      expect(find.text('当前为副号 · 已保存 2 个账号'), findsOneWidget);
    },
  );

  testWidgets(
    'adding waits for port data, then the default label can be edited',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      final profiles = fixture.profiles!;
      await tester.pumpWidget(fixture.app());
      await _openManagement(tester);

      final add = find.byKey(const Key('account-add'));
      final button = tester.widget<FilledButton>(add);
      expect(button.style!.shape!.resolve({}), isA<StadiumBorder>());
      expect(
        button.style!.backgroundColor!.resolve({}),
        const Color(0xffd4a85f),
      );
      expect(
        button.style!.foregroundColor!.resolve({}),
        const Color(0xff332914),
      );
      expect(tester.getSize(add).height, greaterThanOrEqualTo(48));
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(fixture.returnedToGame, 1);
      expect(profiles.adding, isTrue);
      expect(profiles.accounts, hasLength(2));
      expect(find.text('新账号'), findsNothing);
      expect(fixture.switchedProfiles.single, isNotNull);

      await profiles.confirmPort(
        memberId: 1003,
        admiralName: '汐羽',
        serverName: 'w04.kancolle-server.com',
      );
      await tester.pump();
      await _openManagement(tester);
      expect(find.text('新账号'), findsOneWidget);
      expect(find.text('汐羽 · 舞鶴鎮守府'), findsOneWidget);
      expect(find.text('已登录'), findsOneWidget);

      await tester.tap(find.byKey(const Key('account-menu-1003')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('修改备注'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('account-alias-field')),
        '活动号',
      );
      await tester.tap(find.byKey(const Key('account-alias-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('活动号'), findsOneWidget);
      expect(profiles.current?.alias, '活动号');
    },
  );

  testWidgets('a pending add can be canceled after availability is lost', (
    tester,
  ) async {
    final fixture = await _Fixture.withProfiles();
    addTearDown(fixture.dispose);
    final profiles = fixture.profiles!;
    await profiles.add();
    final draft = profiles.profileName;
    profiles.setAvailable(false);
    await tester.pumpWidget(fixture.app());
    expect(find.byKey(const Key('settings-logout-label')), findsNothing);
    await _openManagement(tester);

    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('account-add')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('account-cancel-add')));
    await tester.pumpAndSettle();
    expect(profiles.adding, isFalse);
    expect(profiles.current?.memberId, 1001);
    expect(fixture.switchedProfiles, [draft, null]);
    expect(fixture.clearedProfiles, [draft]);
    expect(fixture.returnedToGame, 1);
  });

  testWidgets(
    'duplicate add routes to existing slot without adding a new entry',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      final profiles = fixture.profiles!;
      await profiles.add();
      final draft = profiles.profileName;
      await profiles.confirmPort(
        memberId: 1002,
        admiralName: '夕凪',
        serverName: '',
      );

      await tester.pumpWidget(fixture.app());
      await _openManagement(tester);
      expect(find.text('此账号已添加。'), findsOneWidget);
      expect(profiles.accounts, hasLength(2));
      await tester.tap(find.text('切换到已有账号'));
      await tester.pumpAndSettle();
      expect(profiles.accounts, hasLength(2));
      expect(profiles.current?.memberId, 1002);
      expect(fixture.switchedProfiles, [draft, _Fixture.secondaryProfile]);
      expect(fixture.clearedProfiles, [draft]);
    },
  );

  testWidgets(
    'remove confirms the particular profile without clearing another account',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await _openManagement(tester);

      await tester.tap(find.byKey(const Key('account-menu-1002')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('从本机移除'));
      await tester.pumpAndSettle();
      expect(fixture.clearedProfiles, isEmpty);
      await tester.tap(find.text('从本机移除'));
      await tester.pumpAndSettle();
      expect(fixture.clearedProfiles, [_Fixture.secondaryProfile]);
      expect(fixture.profiles!.current?.memberId, 1001);
      expect(find.text('副号'), findsNothing);
      expect(fixture.port.clearSessionCalls, 0);
    },
  );

  testWidgets('unavailable named profile cannot trigger legacy global logout', (
    tester,
  ) async {
    final fixture = await _Fixture.withProfiles();
    addTearDown(fixture.dispose);
    final profiles = fixture.profiles!;
    await profiles.switchTo(1002);
    profiles.setAvailable(false);

    await tester.pumpWidget(fixture.app());
    expect(find.byKey(const Key('settings-logout-label')), findsNothing);
    expect(find.byKey(const Key('settings-account-management')), findsNothing);
    final l10n = lookupAppLocalizations(const Locale('zh'));
    expect(find.text(l10n.accountManagementUnavailable), findsOneWidget);
  });

  testWidgets('changing game connector cannot leave a pending add', (
    tester,
  ) async {
    final fixture = await _Fixture.withProfiles();
    addTearDown(fixture.dispose);
    await fixture.profiles!.add();
    fixture.connector = await GameConnectorController.load(
      MemoryGameConnectorStore(),
    );
    await tester.pumpWidget(fixture.app());

    final ooi = find.byKey(const Key('game-connector-ooi'));
    await tester.ensureVisible(ooi);
    await tester.tap(ooi);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('game-connector-confirm-dialog')),
      findsNothing,
    );
    expect(fixture.port.loads, 0);
  });

  testWidgets(
    'native connector navigation restores the previous selection on failure',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      final store = MemoryGameConnectorStore();
      fixture.connector = await GameConnectorController.load(store);
      fixture.browser.replaceHomeSurface = (_) async {
        throw StateError('Native rebind did not complete');
      };
      await tester.pumpWidget(fixture.app());

      final ooi = find.byKey(const Key('game-connector-ooi'));
      await tester.ensureVisible(ooi);
      await tester.tap(ooi);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-game-connector-change')));
      await tester.pumpAndSettle();
      expect(fixture.connector!.connector, GameConnector.yahagi);
      expect(store.value, GameConnector.yahagi);
      expect(fixture.browser.homeUri, GameConnector.yahagi.entryUri);
      expect(find.text('无法打开所选连接。已恢复原来的连接设置。'), findsOneWidget);
    },
  );

  testWidgets(
    'an account change during battle asks before replacing the view',
    (tester) async {
      final fixture = await _Fixture.withProfiles();
      addTearDown(fixture.dispose);
      fixture.battleActive = true;
      await tester.pumpWidget(fixture.app());
      await _openManagement(tester);

      await tester.tap(find.byKey(const Key('account-add')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          lookupAppLocalizations(
            const Locale('zh'),
          ).gameRenderingModeBattleWarning,
        ),
        findsOneWidget,
      );
      expect(fixture.switchedProfiles, isEmpty);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(fixture.profiles!.adding, isFalse);
      expect(fixture.returnedToGame, 0);
    },
  );
}

Future<void> _openManagement(WidgetTester tester) async {
  final entry = find.byKey(const Key('settings-account-management'));
  await tester.ensureVisible(entry);
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

final class _Fixture {
  _Fixture() {
    browser = GameBrowserController(port: port);
  }

  static const secondaryProfile =
      'yahagi_account_12345678901234567890123456789012';

  static Future<_Fixture> withProfiles() async {
    final fixture = _Fixture();
    fixture.profiles = await AccountProfilesController.load(
      available: true,
      store: MemoryAccountProfilesStore(
        const AccountProfilesSnapshot(
          activeMemberId: 1001,
          accounts: [
            SavedAccountProfile(
              memberId: 1001,
              profileName: null,
              alias: '主号',
              admiralName: '潮岬',
              serverName: 'w01.kancolle-server.com',
            ),
            SavedAccountProfile(
              memberId: 1002,
              profileName: secondaryProfile,
              alias: '副号',
              admiralName: '夕凪',
              serverName: 'w02.kancolle-server.com',
              needsLogin: true,
            ),
          ],
        ),
      ),
      runtime: AccountProfileRuntime(
        switchTo: (name) async => fixture.switchedProfiles.add(name),
        clear: (name) async => fixture.clearedProfiles.add(name),
      ),
    );
    return fixture;
  }

  AccountProfilesController? profiles;
  GameConnectorController? connector;
  final switchedProfiles = <String?>[];
  final clearedProfiles = <String?>[];
  int returnedToGame = 0;
  bool battleActive = false;
  final session = AccountSession(initialMemberId: 1001);
  final port = _BrowserPort();
  late final GameBrowserController browser;
  final network = NetworkSettingsController(store: _NetworkStore());
  final bypass = GadgetBypassController(
    store: _BypassStore(),
    port: MethodChannelGadgetBypassPort(),
  );
  Widget app() => MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: TopNoticeHost(
      child: Scaffold(
        body: NetworkSettingsPageNew(
          networkSettingsController: network,
          gadgetBypassController: bypass,
          browserController: browser,
          accountSession: session,
          accountProfilesController: profiles,
          gameConnectorController: connector,
          isAccountProfileBound: () => profiles?.profileName != null,
          isAccountBattleActive: () => battleActive,
          onOpenAccountGame: () => returnedToGame++,
        ),
      ),
    ),
  );
  void dispose() {
    session.dispose();
    browser.dispose();
    profiles?.dispose();
    connector?.dispose();
    network.dispose();
    bypass.dispose();
  }
}

final class _NetworkStore implements NetworkSettingsStore {
  @override
  Future<NetworkSettings> loadSettings() async => const NetworkSettings();
  @override
  Future<void> saveSettings(NetworkSettings settings) async {}
}

final class _BypassStore implements GadgetBypassStore {
  @override
  Future<GadgetBypassSettings> load() async => const GadgetBypassSettings();
  @override
  Future<void> save(GadgetBypassSettings settings) async {}
}

final class _BrowserPort implements GameBrowserPort {
  int clearSessionCalls = 0;
  int loads = 0;
  @override
  Future<void> clearSession() async => clearSessionCalls++;
  @override
  Future<void> loadUri(Uri uri) async => loads++;
  @override
  Future<void> clearCache() async {}
  @override
  Future<bool> canGoBack() async => false;
  @override
  Future<void> goBack() async {}
  @override
  Future<void> showLocalHome() async {}
  @override
  Future<void> reload() async {}
  @override
  Future<GameFrameReloadResult> reloadGameFrame() async =>
      GameFrameReloadResult.reloaded;
  @override
  Future<void> runJavaScript(String javascript) async {}
  @override
  Future<void> fitGameScreen() async {}
}

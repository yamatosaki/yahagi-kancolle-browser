import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/audio/game_audio_store.dart';
import 'package:yahagi_kancolle_browser/src/browser/game_toolbar_display_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/app_exit_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/background_game_retention_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/battle_prediction_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/display_mode_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_connector.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_connector_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_frame_rate_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_frame_refresh_shortcut_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_mouse_wheel_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_rendering_mode.dart';
import 'package:yahagi_kancolle_browser/src/settings/game_rendering_mode_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/layout_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/screen_awake_controller.dart';

void main() {
  test(
    'malformed display values keep independent preferences on startup',
    () async {
      SharedPreferences.setMockInitialValues({
        'layout_game_area_ratio': '0.4',
        'layout_information_panel_width': 412.0,
        'layout_auto_zoom': 0,
        'layout_locale_code': 'ja',
        'layout_header_resource_order': true,
        'top_notice_duration_sec': false,
      });
      final layout = SharedPreferencesLayoutSettingsStore();
      expect(await layout.loadGameAreaRatio(), 0.65);
      expect(await layout.loadInformationPanelWidth(), 412);
      expect(await layout.loadAutoZoom(), isTrue);
      expect(await layout.loadLocaleCode(), 'ja');
      expect(await layout.loadHeaderResourceOrder(), isEmpty);
      expect(await layout.loadTopNoticeDurationSeconds(), 5);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get('layout_game_area_ratio'), '0.4');
    },
  );

  test('nonfinite panel dimensions do not enter layout', () async {
    SharedPreferences.setMockInitialValues({
      'layout_game_area_ratio': double.nan,
      'layout_information_panel_width': double.infinity,
    });
    final layout = SharedPreferencesLayoutSettingsStore();
    expect(await layout.loadGameAreaRatio(), 0.65);
    expect(await layout.loadInformationPanelWidth(), 390);
  });

  test(
    'resource list reads a valid independent copy and rejects mixed elements',
    () async {
      SharedPreferences.setMockInitialValues({
        'layout_header_resource_order': <Object>['a', 'b'],
      });
      final layout = SharedPreferencesLayoutSettingsStore();
      final first = await layout.loadHeaderResourceOrder();
      first.clear();
      expect(await layout.loadHeaderResourceOrder(), ['a', 'b']);
      SharedPreferences.setMockInitialValues({
        'layout_header_resource_order': <Object>['a', 2],
      });
      expect(await layout.loadHeaderResourceOrder(), isEmpty);
    },
  );

  test(
    'one wrong prediction flag leaves the other user choice intact',
    () async {
      SharedPreferences.setMockInitialValues({
        'battle.enemyPreviewPortraitsEnabled': 'false',
        'battle.lastFormationHintEnabled': false,
      });
      final store = SharedPreferencesBattlePredictionSettingsStore();
      expect(await store.loadEnemyPortraitsEnabled(), isTrue);
      expect(await store.loadLastFormationHintEnabled(), isFalse);
    },
  );

  test('bad legacy frame rate flag cannot mask valid older mode', () async {
    SharedPreferences.setMockInitialValues({
      'game.unlockFrameRate': 0,
      'game.frameRateMode': 'off',
    });
    expect(
      await SharedPreferencesGameFrameRateSettingsStore().loadMode(),
      GameFrameRateMode.stable30,
    );
    expect(
      (await SharedPreferences.getInstance()).get('game.frameRateMode.v2'),
      'stable30',
    );
  });

  test(
    'invalid frame rate v2 does not resurrect a superseded choice',
    () async {
      SharedPreferences.setMockInitialValues({
        'game.frameRateMode.v2': 10,
        'game.unlockFrameRate': false,
      });
      expect(
        await SharedPreferencesGameFrameRateSettingsStore().loadMode(),
        GameFrameRateMode.automatic,
      );
    },
  );

  test('wrong storage type in app.confirmBeforeExit keeps default', () async {
    const key = 'app.confirmBeforeExit';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await AppExitSettingsController.load();
    addTearDown(value.dispose);
    expect(value.enabled, isTrue);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test(
    'wrong storage type in GameFrameRefreshShortcutSettings.skipHeaderConfirmationPreferenceKey keeps default',
    () async {
      const key =
          GameFrameRefreshShortcutSettings.skipHeaderConfirmationPreferenceKey;
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await GameFrameRefreshShortcutSettings.load();
      addTearDown(value.dispose);
      expect(value.skipHeaderConfirmation, isFalse);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );

  test(
    'wrong storage type in game.mouseWheelCompatibility keeps default',
    () async {
      const key = 'game.mouseWheelCompatibility';
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await GameMouseWheelSettingsController.load();
      addTearDown(value.dispose);
      expect(value.enabled, isFalse);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );

  test(
    'wrong storage type in background_game_retention_enabled keeps default',
    () async {
      const key = 'background_game_retention_enabled';
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await SharedPreferencesBackgroundGameRetentionStore()
          .readEnabled();

      expect(value, isNull);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );

  test('wrong storage type in screen_awake_enabled keeps default', () async {
    const key = 'screen_awake_enabled';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await SharedPreferencesScreenAwakeStore().readEnabled();

    expect(value, isNull);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test('wrong storage type in game_audio_muted keeps default', () async {
    const key = 'game_audio_muted';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await SharedPreferencesGameAudioStore().readMuted();

    expect(value, isNull);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test(
    'wrong storage type in game_audio_background_playback keeps default',
    () async {
      const key = 'game_audio_background_playback';
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await SharedPreferencesGameAudioStore()
          .readBackgroundPlaybackEnabled();

      expect(value, isNull);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );

  test(
    'wrong storage type in game_toolbar_display_mode keeps default',
    () async {
      const key = 'game_toolbar_display_mode';
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await SharedPreferencesGameToolbarDisplayStore().read();

      expect(value, isNull);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );

  test('wrong storage type in settings.displayMode keeps default', () async {
    const key = 'settings.displayMode';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await SharedPreferencesDisplayModeStore().loadDisplayMode();

    expect(value, DisplayMode.auto);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test('wrong storage type in game.renderingMode keeps default', () async {
    const key = 'game.renderingMode';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await SharedPreferencesGameRenderingModeStore().load();

    expect(value, GameRenderingMode.nativeActivityExperimental);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test('wrong storage type in game.connector keeps default', () async {
    const key = 'game.connector';
    SharedPreferences.setMockInitialValues({key: 1});
    final value = await SharedPreferencesGameConnectorStore().load();

    expect(value, GameConnector.yahagi);
    expect((await SharedPreferences.getInstance()).get(key), 1);
  });

  test(
    'wrong storage type in battle.lastFormationHintEnabled keeps default',
    () async {
      const key = 'battle.lastFormationHintEnabled';
      SharedPreferences.setMockInitialValues({key: 1});
      final value = await SharedPreferencesBattlePredictionSettingsStore()
          .loadLastFormationHintEnabled();

      expect(value, isTrue);
      expect((await SharedPreferences.getInstance()).get(key), 1);
    },
  );
}

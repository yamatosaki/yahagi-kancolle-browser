import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yahagi_kancolle_browser/src/settings/battle_status_effect_settings.dart';
import 'package:yahagi_kancolle_browser/src/settings/notification_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/notification_settings_store.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_controller.dart';
import 'package:yahagi_kancolle_browser/src/settings/safety_settings_store.dart';

void main() {
  test('malformed warning mode keeps confirmation and valid timings', () async {
    SharedPreferences.setMockInitialValues({
      'safety.battleWarningMode': false,
      'safety.advanceWarningTimings': '{"postBattle":true,"afterAdvance":true}',
    });
    final controller = await SafetySettingsController.load(
      SharedPreferencesSafetySettingsStore(),
    );
    addTearDown(controller.dispose);

    expect(controller.battleWarningMode, BattleWarningMode.confirm);
    expect(
      controller.advanceWarningTimings,
      AdvanceWarningTimingSettings.battleAndAdvance,
    );
  });

  test('invalid effects keep valid legacy and modern choices', () async {
    SharedPreferences.setMockInitialValues({
      'safety.battleWarningMode': 'off',
      'battle.damageVibrationEnabled': false,
      'battle.statusEffects.enabled': 1,
      'battle.statusEffects.displayScope': 'fleetOnly',
      'battle.statusEffects.damageVibrationFilter': 1,
      'battle.statusEffects.moraleSparkleEnabled': 'false',
      'battle.statusEffects.moraleSparkleMode': 'steady',
    });
    final controller = await SafetySettingsController.load(
      SharedPreferencesSafetySettingsStore(),
    );
    addTearDown(controller.dispose);

    expect(controller.battleWarningMode, BattleWarningMode.off);
    expect(
      controller.battleStatusEffects,
      const BattleStatusEffectSettings(
        displayScope: BattleEffectDisplayScope.fleetOnly,
        damageVibrationFilter: DamageVibrationFilter.off,
        moraleSparkleMode: MoraleSparkleMode.steady,
      ),
    );
  });

  for (final invalid in <String, Object>{
    'master': 'false',
    'exp_preempt': '30',
    'repair_preempt': 30.0,
    'anchorage_mode': 42,
  }.entries) {
    test('notification startup defaults only invalid ${invalid.key}', () async {
      final key = 'yahagi_notification_${invalid.key}';
      SharedPreferences.setMockInitialValues({
        key: invalid.value,
        'yahagi_notification_sound': false,
        'yahagi_notification_morale_preempt': 30,
        'yahagi_notification_debuff_reminder_style': 'topNotice',
      });
      final controller = NotificationSettingsController();
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(
        controller.settings,
        const NotificationSettings(
          sound: false,
          moralePreemptSeconds: 30,
          debuffReminderStyle: DebuffReminderStyle.topNotice,
        ),
      );
      expect((await SharedPreferences.getInstance()).get(key), invalid.value);
    });
  }
}

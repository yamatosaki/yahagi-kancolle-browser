import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_detail_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_models.dart';
import 'package:yahagi_kancolle_browser/src/battle/battle_ship_details.dart';

import 'battle_detail_replay_builder_test.dart' show replayPacket, ship;

const _day = '/kcsapi/api_req_sortie/battle';

void main() {
  final enemy = ship('enemy', BattleSide.enemy, BattleFleetRole.main, hp: 30);
  for (final (previous, current, expected) in [
    ([42], <int>[], [0, 0, 0]),
    ([42], [43], [30, 0, 0]),
    (<int>[], [42, 43], [6, 30, 0]),
    ([42], [42, 42], [6, 6, 0]),
  ]) {
    test('replay omits prior repairs $previous and uses $current in order', () {
      final friend = BattleShipSnapshot(
        masterId: 10,
        ownedShipId: 1,
        name: 'friend',
        side: BattleSide.friend,
        fleetRole: BattleFleetRole.main,
        position: 0,
        initialHp: 10,
        maxHp: 30,
        currentHp: 0,
        equipmentMasterIds: [...previous, ...current],
        usedDamageControlItemIds: [...previous, ...current],
        damageControlUsedThisBattle: List.unmodifiable(current),
      );
      final detail = replayPacket(
        _day,
        {
          'api_hougeki1': {
            'api_at_eflag': [1, 1, 1],
            'api_at_list': [0, 0, 0],
            'api_df_list': [
              [0],
              [0],
              [0],
            ],
            'api_damage': [
              [30],
              [30],
              [30],
            ],
          },
        },
        friendMain: [friend],
        enemyMain: [enemy],
      );
      final attacks = detail.stages.single.attacks;
      expect(attacks.map((a) => a.defenderHpAfter), expected);
      expect(attacks.map((a) => a.damageControlName), [
        for (final hp in expected) const {6: '应急修理要员', 30: '应急修理女神'}[hp],
      ]);
      expect(detail.fleets.first.ships.single.finalHp, 0);
      expect(friend.damageControlUsedThisBattle, current);
    });
  }

  test('enemy escort keeps captured level and ordered gear across storage', () {
    final escort =
        ship(
          'escort',
          BattleSide.enemy,
          BattleFleetRole.escort,
          hp: 10,
        ).copyWith(
          details: BattleShipDetails(
            level: 75,
            equipment: const [
              BattleEquipmentDetails(masterId: 81, name: 'gear'),
              BattleEquipmentDetails(),
              BattleEquipmentDetails(masterId: 82),
              BattleEquipmentDetails(masterId: 81, name: 'gear'),
            ],
          ),
        );
    final detail = replayPacket(
      _day,
      {},
      friendMain: [],
      enemyMain: [enemy],
      enemyEscort: [escort],
    );
    final stored = BattleDetailSnapshot.fromJson(detail.toJson());
    final saved = stored.fleets.last.ships.single;
    expect(saved.level, 75);
    expect(saved.equipment.map((e) => (e.masterId, e.name)), [
      (81, 'gear'),
      (82, '装备 82'),
      (81, 'gear'),
    ]);
    expect(stored.fleets[2].ships.single.equipment, isEmpty);
  });

  test(
    'aerial and support damage with a leading sentinel retain hit flags',
    () {
      final detail = replayPacket(
        '/kcsapi/api_req_combined_battle/ec_battle',
        {
          'api_air_base_attack': [
            {
              'api_stage3': {
                'api_edam': [-1, 6.9],
                'api_ebak_flag': [1],
                'api_ecl_flag': [1],
              },
              'api_stage3_combined': {
                'api_edam': [-1, 3.9],
                'api_erai_flag': [1],
                'api_ecl_flag': [0],
              },
            },
          ],
          'api_support_flag': 2,
          'api_support_info': {
            'api_support_hourai': {
              'api_damage': [-1, 4],
              'api_cl_list': [2],
            },
          },
        },
        friendMain: [],
        enemyMain: [enemy],
        enemyEscort: [
          ship('escort', BattleSide.enemy, BattleFleetRole.escort, hp: 30),
        ],
      );
      final hits = detail.stages.expand((s) => s.attacks);
      expect(
        hits.map(
          (a) => (a.defenderName, a.defenderHpAfter, a.hits.single.kind),
        ),
        [
          ('enemy', 24, BattleDetailHitKind.critical),
          ('escort', 27, BattleDetailHitKind.hit),
          ('enemy', 20, BattleDetailHitKind.critical),
        ],
      );
    },
  );
}

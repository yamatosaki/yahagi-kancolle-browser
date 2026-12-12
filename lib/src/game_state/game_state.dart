import 'package:flutter/material.dart';
import 'package:yahagi_kancolle_browser/l10n/app_localizations.dart';
import 'combat_state.dart';

enum GameResourceType {
  fuel(1, '燃料'),
  ammunition(2, '弹药'),
  steel(3, '钢材'),
  bauxite(4, '铝土'),
  instantBuild(5, '高建造材'),
  instantRepair(6, '高修复材'),
  developmentMaterial(7, '开发资材'),
  improvementMaterial(8, '改修资材');

  const GameResourceType(this.apiId, this.label);

  final int apiId;
  final String label;

  static GameResourceType? fromApiId(int id) {
    for (final type in values) {
      if (type.apiId == id) {
        return type;
      }
    }
    return null;
  }
}

class MasterShipType {
  const MasterShipType({
    required this.id,
    required this.name,
    this.equipTypeIds = const <int>{},
  });

  final int id;
  final String name;
  final Set<int> equipTypeIds;
}

class ExpansionSlotSpecialRule {
  const ExpansionSlotSpecialRule({
    required this.equipmentMasterId,
    this.shipMasterIds = const <int>{},
    this.classTypeIds = const <int>{},
    this.shipTypeIds = const <int>{},
    this.minimumImprovement = 0,
  });

  final int equipmentMasterId;
  final Set<int> shipMasterIds;
  final Set<int> classTypeIds;
  final Set<int> shipTypeIds;
  final int minimumImprovement;
}

class MasterShip {
  const MasterShip({
    required this.id,
    required this.name,
    required this.shipTypeId,
    this.reading = '',
    this.afterShipId = 0,
    this.afterLv = 0,
    this.sortNo = 0,
    this.classTypeId = 0,
    this.speed = 0,
    this.range = 0,
    this.maxFuel = 0,
    this.maxAmmo = 0,
    this.slotCount = 0,
    this.slotCapacities = const <int>[],
    this.buildTimeMinutes = 0,
    this.baseAntiSub = 0,
    this.baseFirepower = 0,
    this.maxFirepower = 0,
    this.baseTorpedo = 0,
    this.maxTorpedo = 0,
    this.baseAntiAir = 0,
    this.maxAntiAir = 0,
    this.baseArmor = 0,
    this.maxArmor = 0,
    this.baseLuck = 0,
    this.maxLuck = 0,
    this.baseHp = 0,
    this.maxHp = 0,
    this.powerUp = const <int>[],
    this.modernizationRangeIndices = const <int>{},
    this.equipTypeIds = const <int>{},
    this.limitedEquipmentIdsByType = const <int, Set<int>>{},
    this.portraitFileName,
    this.portraitVersion,
  });

  /// api_mst_ship.api_id: internal ship master ID, not the encyclopedia number.
  final int id;
  final String name;

  /// api_yomi: Japanese reading, or an enemy variant such as elite/flagship.
  final String reading;
  final int shipTypeId;
  final int afterShipId;
  final int afterLv;

  /// api_sortno: encyclopedia number; never use this as a ship master ID.
  final int sortNo;
  final int classTypeId;
  final int speed;
  final int range;
  final int maxFuel;
  final int maxAmmo;
  final int slotCount;
  final List<int> slotCapacities;
  final int buildTimeMinutes;
  final int baseAntiSub;
  final int baseFirepower;
  final int maxFirepower;
  final int baseTorpedo;
  final int maxTorpedo;
  final int baseAntiAir;
  final int maxAntiAir;
  final int baseArmor;
  final int maxArmor;
  final int baseLuck;
  final int maxLuck;
  final int baseHp;
  final int maxHp;

  /// api_mst_ship.api_powup: firepower, torpedo, anti-air and armor fodder gains.
  final List<int> powerUp;

  /// Indices whose two-value status ranges were present in api_mst_ship.
  /// A real [0, 0] range means MAX; absent legacy data means unknown.
  final Set<int> modernizationRangeIndices;
  final Set<int> equipTypeIds;
  final Map<int, Set<int>> limitedEquipmentIdsByType;
  final String? portraitFileName;
  final String? portraitVersion;

  /// Returns the remaining capacity for modernization of the stat at index [statIndex]
  /// (0: firepower, 1: torpedo, 2: antiAir, 3: armor, 4: luck),
  /// given current [kyouka]. HP and ASW have no Poi master status pair.
  int? remainingModernization(int statIndex, int kyouka) {
    return switch (statIndex) {
      0 =>
        (maxFirepower > 0 || modernizationRangeIndices.contains(0))
            ? maxFirepower - (baseFirepower + kyouka)
            : null,
      1 =>
        (maxTorpedo > 0 || modernizationRangeIndices.contains(1))
            ? maxTorpedo - (baseTorpedo + kyouka)
            : null,
      2 =>
        (maxAntiAir > 0 || modernizationRangeIndices.contains(2))
            ? maxAntiAir - (baseAntiAir + kyouka)
            : null,
      3 =>
        (maxArmor > 0 || modernizationRangeIndices.contains(3))
            ? maxArmor - (baseArmor + kyouka)
            : null,
      4 =>
        (maxLuck > 0 || modernizationRangeIndices.contains(4))
            ? maxLuck - (baseLuck + kyouka)
            : null,
      _ => null,
    };
  }

  MasterShip copyWith({
    String? portraitFileName,
    String? portraitVersion,
    int? baseFirepower,
    int? maxFirepower,
    int? baseTorpedo,
    int? maxTorpedo,
    int? baseAntiAir,
    int? maxAntiAir,
    int? baseArmor,
    int? maxArmor,
    int? baseLuck,
    int? maxLuck,
    int? baseHp,
    int? maxHp,
  }) {
    return MasterShip(
      id: id,
      name: name,
      reading: reading,
      shipTypeId: shipTypeId,
      afterShipId: afterShipId,
      afterLv: afterLv,
      sortNo: sortNo,
      classTypeId: classTypeId,
      speed: speed,
      range: range,
      maxFuel: maxFuel,
      maxAmmo: maxAmmo,
      slotCount: slotCount,
      slotCapacities: slotCapacities,
      buildTimeMinutes: buildTimeMinutes,
      baseAntiSub: baseAntiSub,
      baseFirepower: baseFirepower ?? this.baseFirepower,
      maxFirepower: maxFirepower ?? this.maxFirepower,
      baseTorpedo: baseTorpedo ?? this.baseTorpedo,
      maxTorpedo: maxTorpedo ?? this.maxTorpedo,
      baseAntiAir: baseAntiAir ?? this.baseAntiAir,
      maxAntiAir: maxAntiAir ?? this.maxAntiAir,
      baseArmor: baseArmor ?? this.baseArmor,
      maxArmor: maxArmor ?? this.maxArmor,
      baseLuck: baseLuck ?? this.baseLuck,
      maxLuck: maxLuck ?? this.maxLuck,
      baseHp: baseHp ?? this.baseHp,
      maxHp: maxHp ?? this.maxHp,
      powerUp: powerUp,
      modernizationRangeIndices: modernizationRangeIndices,
      equipTypeIds: equipTypeIds,
      limitedEquipmentIdsByType: limitedEquipmentIdsByType,
      portraitFileName: portraitFileName ?? this.portraitFileName,
      portraitVersion: portraitVersion ?? this.portraitVersion,
    );
  }
}

class MasterSlotItem {
  const MasterSlotItem({
    required this.id,
    required this.name,
    this.sortNo = 0,
    this.firepower = 0,
    this.torpedo = 0,
    this.bombing = 0,
    this.antiAir = 0,
    this.antiSub = 0,
    this.lineOfSight = 0,
    this.accuracy = 0,
    this.evasion = 0,
    this.armor = 0,
    this.range = 0,
    this.type = const <int>[],
    this.interception = 0,
    this.antiBomber = 0,
    this.distance = 0,
    this.resourceVersion = '',
  });

  /// Equipment master ID (api_mst_slotitem.api_id), not an owned instance ID.
  final int id;
  final String name;

  /// Encyclopedia/display number (api_sortno), not a lookup key.
  final int sortNo;
  final int firepower;
  final int torpedo;
  final int bombing;
  final int antiAir;
  final int antiSub;
  final int lineOfSight;
  final int accuracy;
  final int evasion;
  final int armor;
  final int range;

  /// Raw api_type: index 2 is equipment category, index 3 is the icon ID.
  final List<int> type;
  final int interception;
  final int antiBomber;
  final int distance;
  final String resourceVersion;
}

class MasterMission {
  const MasterMission({
    required this.id,
    required this.name,
    required this.duration,
    this.displayNumber = '',
    this.mapAreaId = 0,
    this.fuelConsumptionRate = 0,
    this.ammunitionConsumptionRate = 0,
    this.winItem1 = const [],
    this.winItem2 = const [],
  });

  final int id;
  final String name;
  final Duration duration;
  final String displayNumber;
  final int mapAreaId;
  final double fuelConsumptionRate;
  final double ammunitionConsumptionRate;
  final List<int> winItem1;
  final List<int> winItem2;

  int get fuelConsumptionPercent => (fuelConsumptionRate * 100).round();
  int get ammunitionConsumptionPercent =>
      (ammunitionConsumptionRate * 100).round();

  DateTime? startedAt(DateTime? completionTime) {
    return completionTime?.subtract(duration);
  }
}

class MasterMapInfo {
  const MasterMapInfo({
    required this.id,
    required this.mapAreaId,
    required this.mapNo,
    required this.name,
    this.operationText = '',
    this.requiredDefeatCount,
    this.maxMapHp,
  });

  final int id;
  final int mapAreaId;
  final int mapNo;
  final String name;
  final String operationText;
  final int? requiredDefeatCount;
  final int? maxMapHp;

  String get displayName {
    final operation = operationText.trim();
    if (operation.isEmpty ||
        operation == name ||
        name.endsWith('/$operation')) {
      return name;
    }
    return '$name/$operation';
  }
}

class MemberMapInfo {
  const MemberMapInfo({
    required this.id,
    required this.mapAreaId,
    required this.mapNo,
    this.name = '',
    this.operationText = '',
    this.cleared = false,
    this.defeatCount,
    this.requiredDefeatCount,
    this.currentHp,
    this.maxHp,
    this.gaugeType,
    this.gaugeNum,
    this.gaugeMaxNum,
    this.selectedRank,
    this.isEvent = false,
  });

  final int id;
  final int mapAreaId;
  final int mapNo;
  final String name;
  final String operationText;
  final bool cleared;
  final int? defeatCount;
  final int? requiredDefeatCount;
  final int? currentHp;
  final int? maxHp;
  final int? gaugeType;
  final int? gaugeNum;
  final int? gaugeMaxNum;
  final int? selectedRank;
  final bool isEvent;

  String get code => '$mapAreaId-$mapNo';

  String get displayName {
    if (name.isNotEmpty) return name;
    final operation = operationText.trim();
    if (operation.isEmpty || operation == name) return name;
    return '$name/$operation';
  }

  bool get isExtra =>
      !isEvent &&
      (mapNo >= 5 ||
          (mapAreaId == 1 && mapNo == 6) ||
          (mapAreaId == 1 && mapNo == 5));

  bool get isSpNormal =>
      !isEvent &&
      !isExtra &&
      ((mapAreaId == 7 && mapNo >= 2) ||
          (gaugeMaxNum != null && gaugeMaxNum! > 1));

  String get categoryTag {
    if (isEvent) return 'Event';
    if (isExtra) return 'Extra';
    if (isSpNormal) return 'SP Normal';
    return 'Normal';
  }

  String? get rankName => switch (selectedRank) {
    4 => '甲',
    3 => '乙',
    2 => '丙',
    1 => '丁',
    _ => null,
  };

  bool get hasGauge => isEvent || isExtra || isSpNormal;

  int get currentGaugeValue {
    if (currentHp != null && maxHp != null && maxHp! > 0) {
      return currentHp!;
    }
    if (requiredDefeatCount != null && requiredDefeatCount! > 0) {
      final req = requiredDefeatCount!;
      final count = defeatCount ?? (cleared ? req : 0);
      final current = req - count;
      return current.clamp(0, req);
    }
    return 0;
  }

  int get maxGaugeValue {
    if (currentHp != null && maxHp != null && maxHp! > 0) {
      return maxHp!;
    }
    if (requiredDefeatCount != null && requiredDefeatCount! > 0) {
      return requiredDefeatCount!;
    }
    return 0;
  }

  bool get isGaugeCleared {
    if (isEvent) {
      return cleared || (currentHp != null && currentHp! <= 0);
    }
    return currentGaugeValue <= 0;
  }

  double get percentage {
    final max = maxGaugeValue;
    if (max <= 0) return isGaugeCleared ? 0.0 : 1.0;
    return (currentGaugeValue / max).clamp(0.0, 1.0);
  }

  MemberMapInfo copyWith({
    int? id,
    int? mapAreaId,
    int? mapNo,
    String? name,
    String? operationText,
    bool? cleared,
    int? defeatCount,
    int? requiredDefeatCount,
    int? currentHp,
    int? maxHp,
    int? gaugeType,
    int? gaugeNum,
    int? gaugeMaxNum,
    int? selectedRank,
    bool? isEvent,
  }) {
    return MemberMapInfo(
      id: id ?? this.id,
      mapAreaId: mapAreaId ?? this.mapAreaId,
      mapNo: mapNo ?? this.mapNo,
      name: name ?? this.name,
      operationText: operationText ?? this.operationText,
      cleared: cleared ?? this.cleared,
      defeatCount: defeatCount ?? this.defeatCount,
      requiredDefeatCount: requiredDefeatCount ?? this.requiredDefeatCount,
      currentHp: currentHp ?? this.currentHp,
      maxHp: maxHp ?? this.maxHp,
      gaugeType: gaugeType ?? this.gaugeType,
      gaugeNum: gaugeNum ?? this.gaugeNum,
      gaugeMaxNum: gaugeMaxNum ?? this.gaugeMaxNum,
      selectedRank: selectedRank ?? this.selectedRank,
      isEvent: isEvent ?? this.isEvent,
    );
  }
}

class OwnedShip {
  const OwnedShip({
    required this.id,
    required this.masterId,
    required this.level,
    this.currentHp = 0,
    this.maxHp = 0,
    this.condition = 49,
    this.currentFuel = 0,
    this.currentAmmo = 0,
    this.experience = 0,
    this.nextExperience = 0,
    this.firepower = 0,
    this.firepowerMax = 0,
    this.torpedo = 0,
    this.torpedoMax = 0,
    this.antiAir = 0,
    this.antiAirMax = 0,
    this.antiSub = 0,
    this.lineOfSight = 0,
    this.armor = 0,
    this.armorMax = 0,
    this.evasion = 0,
    this.luck = 0,
    this.luckMax = 0,
    this.modernization = const <int>[],
    this.sallyArea = 0,
    this.specialEffectKinds = const <int>[],
    this.maxSlotCounts = const <int>[],
    this.speed = 0,
    this.range = 0,
    this.slotIds = const <int>[],
    this.onSlot = const <int>[],
    this.extraSlotId = -1,
    this.repairDurationMilliseconds = 0,
    this.repairFuelCost = 0,
    this.repairSteelCost = 0,
    this.locked = false,
  });

  final int id;
  final int masterId;
  final int level;
  final int currentHp;
  final int maxHp;
  final int condition;
  final int currentFuel;
  final int currentAmmo;
  final int experience;
  final int nextExperience;
  final int firepower;
  final int firepowerMax;
  final int torpedo;
  final int torpedoMax;
  final int antiAir;
  final int antiAirMax;
  final int antiSub;
  final int lineOfSight;
  final int armor;
  final int armorMax;
  final int evasion;
  final int luck;
  final int luckMax;

  /// api_kyouka: firepower, torpedo, anti-air, armor, luck, HP, ASW increments.
  final List<int> modernization;
  final int sallyArea;
  final List<int> specialEffectKinds;

  /// Personal hangar capacities (api_onslot_max), distinct from surviving planes.
  final List<int> maxSlotCounts;
  final int speed;
  final int range;
  final List<int> slotIds;
  final List<int> onSlot;
  final int extraSlotId;
  final int repairDurationMilliseconds;
  final int repairFuelCost;
  final int repairSteelCost;
  final bool locked;

  int effectiveSpeed(MasterShip? master) =>
      speed > 0 ? speed : master?.speed ?? 0;

  int effectiveRange(MasterShip? master) =>
      range > 0 ? range : master?.range ?? 0;
}

class OwnedSlotItem {
  const OwnedSlotItem({
    int? instanceId,
    int? masterSlotItemId,
    int? id,
    int? masterId,
    this.level = 0,
    this.proficiency = 0,
    this.locked = false,
  }) : assert(instanceId != null || id != null),
       assert(masterSlotItemId != null || masterId != null),
       instanceId = instanceId ?? id ?? -1,
       masterSlotItemId = masterSlotItemId ?? masterId ?? -1;

  /// The account-scoped ID of this concrete equipment item (`api_id`).
  final int instanceId;

  /// The official equipment Master ID (`api_slotitem_id`).
  final int masterSlotItemId;
  final int level;
  final int proficiency;
  final bool locked;

  @Deprecated('Use instanceId so this is not confused with a Master ID.')
  int get id => instanceId;

  @Deprecated('Use masterSlotItemId so this is not confused with instanceId.')
  int get masterId => masterSlotItemId;
}

class FleetMission {
  const FleetMission({this.state = 0, this.missionId = 0, this.completionTime});

  final int state;
  final int missionId;
  final DateTime? completionTime;

  bool get isActive => state > 0 && completionTime != null;
}

class Fleet {
  const Fleet({
    required this.id,
    required this.name,
    this.shipIds = const <int>[],
    this.slotCount = 6,
    this.mission = const FleetMission(),
  });

  final int id;
  final String name;
  final List<int> shipIds;
  final int slotCount;
  final FleetMission mission;

  String get displayName => name.trim().isNotEmpty ? name.trim() : '第$id舰队';
}

class FleetPreset {
  const FleetPreset({
    required this.slot,
    required this.name,
    required this.shipIds,
    required this.trackingId,
  });

  final int slot;
  final String name;
  final List<int> shipIds;

  /// Local identity. The game can move a record to another numbered slot.
  final String trackingId;
}

class RepairDock {
  const RepairDock({
    required this.id,
    this.state = 0,
    this.shipId = 0,
    this.completionTime,
    this.fuelCost = 0,
    this.steelCost = 0,
  });

  final int id;
  final int state;
  final int shipId;
  final DateTime? completionTime;
  final int fuelCost;
  final int steelCost;

  bool get isRepairing => state > 0 && shipId > 0;
  bool get isLocked => state < 0;
}

class ConstructionDock {
  const ConstructionDock({
    required this.id,
    this.state = 0,
    this.createdShipMasterId = 0,
    this.completionTime,
    this.startedAt,
    this.fuel = 0,
    this.ammunition = 0,
    this.steel = 0,
    this.bauxite = 0,
    this.developmentMaterial = 0,
  });

  final int id;
  final int state;
  final int createdShipMasterId;
  final DateTime? completionTime;
  final DateTime? startedAt;
  final int fuel;
  final int ammunition;
  final int steel;
  final int bauxite;
  final int developmentMaterial;

  bool get isBuilding => state > 0;
  bool get isLocked => state < 0;
  bool isCompletedAt(DateTime now) {
    if (!isBuilding || createdShipMasterId <= 0) {
      return false;
    }
    if (state == 3) {
      return true;
    }
    return completionTime != null && !now.isBefore(completionTime!);
  }

  bool get isLargeConstruction =>
      fuel >= 1000 || ammunition >= 1000 || steel >= 1000 || bauxite >= 1000;
}

class GameQuest {
  /// Older caches may lack some of the four fixed resource cells. Preserve
  /// their positions, matching the live quest-list decoder.
  static List<int> cachedMaterials(Object? raw) => List<int>.generate(4, (i) {
    if (raw is! List || i >= raw.length) return 0;
    return switch (raw[i]) {
      num value when value.isFinite => value.toInt(),
      String value => int.tryParse(value) ?? 0,
      _ => 0,
    };
  }, growable: false);

  const GameQuest({
    required this.id,
    required this.title,
    required this.detail,
    required this.category,
    required this.type,
    required this.state,
    required this.progressFlag,
    this.materials = const <int>[0, 0, 0, 0],
    this.progressCurrent,
    this.progressRequired,
    this.localCompletionVerified,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String detail;
  final int category;
  final int type;
  final int state;
  final int progressFlag;
  final List<int> materials;
  final int? progressCurrent;
  final int? progressRequired;

  /// Whether additional client-observed conditions for local completion hold.
  ///
  /// `null` preserves the historical exact-progress behavior for quests that
  /// do not need a separate condition check.
  final bool? localCompletionVerified;
  final DateTime? updatedAt;

  bool get isAccepted => state >= 2;
  bool get isServerCompleted => state == 3;
  bool get isLocallyCompleted =>
      progressCurrent != null &&
      progressRequired != null &&
      progressRequired! > 0 &&
      progressCurrent! >= progressRequired! &&
      (localCompletionVerified ?? true);
  bool get isCompleted => isServerCompleted || isLocallyCompleted;
  String? get exactProgressLabel =>
      progressCurrent == null || progressRequired == null
      ? null
      : '$progressCurrent/$progressRequired';

  GameQuest incrementExactProgress(int delta, {DateTime? updatedAt}) {
    final current = progressCurrent;
    final required = progressRequired;
    if (current == null || required == null || delta <= 0) return this;
    return GameQuest(
      id: id,
      title: title,
      detail: detail,
      category: category,
      type: type,
      state: state,
      progressFlag: progressFlag,
      materials: materials,
      progressCurrent: (current + delta).clamp(0, required),
      progressRequired: required,
      localCompletionVerified: localCompletionVerified,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  GameQuest withState(int value) => GameQuest(
    id: id,
    title: title,
    detail: detail,
    category: category,
    type: type,
    state: value,
    progressFlag: progressFlag,
    materials: materials,
    progressCurrent: progressCurrent,
    progressRequired: progressRequired,
    localCompletionVerified: localCompletionVerified,
    updatedAt: updatedAt,
  );

  GameQuest withLocalCompletionVerified(bool verified, {DateTime? updatedAt}) {
    return GameQuest(
      id: id,
      title: title,
      detail: detail,
      category: category,
      type: type,
      state: state,
      progressFlag: progressFlag,
      materials: materials,
      progressCurrent: progressCurrent,
      progressRequired: progressRequired,
      localCompletionVerified: verified,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String get serverProgressPercentLabel => isServerCompleted
      ? '100%'
      : switch (progressFlag) {
          1 => '50%',
          2 => '80%',
          _ => '＜50%',
        };

  /// Keep observed counts visible as they advance, falling back to game
  /// milestones when no count is available. Server completion remains final.
  String get displayProgressLabel {
    if (isServerCompleted) return serverProgressPercentLabel;
    return exactProgressLabel ?? progressPercentLabel;
  }

  String get progressPercentLabel =>
      isLocallyCompleted ? '100%' : serverProgressPercentLabel;

  String get progressLabel {
    if (isCompleted) {
      return '已完成';
    }
    return switch (progressFlag) {
      1 => '服务器进度 50% 以上',
      2 => '服务器进度 80% 以上',
      _ => '进行中',
    };
  }

  String get categoryLabel => switch (category) {
    1 => '编成',
    2 || 8 || 9 || 10 => '出击',
    3 => '演习',
    4 => '远征',
    5 => '补给 / 入渠',
    6 || 11 => '工厂',
    7 => '改修',
    _ => '其他',
  };

  Color get categoryColor => switch (category) {
    1 => const Color(0xff19BB2E),
    2 || 8 || 9 || 10 => const Color(0xffe73939),
    3 => const Color(0xff87da61),
    4 => const Color(0xff16C2A3),
    5 => const Color(0xffE2C609),
    6 || 11 => const Color(0xff805444),
    7 => const Color(0xffc792e8),
    _ => const Color(0xffffffff),
  };

  String getPeriodLabel(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return switch (type) {
      1 => localizations?.questDaily ?? '日常',
      2 => localizations?.questWeekly ?? '周常',
      3 => localizations?.questMonthly ?? '月常',
      4 => localizations?.questOneTime ?? '单',
      5 => localizations?.questOther ?? '其他',
      _ => localizations?.questUnknown ?? '期',
    };
  }

  Color get periodColor => switch (type) {
    1 => const Color(0xff4B9FD5), // 日常 (Daily) - Blue
    2 => const Color(0xffDB6565), // 周常 (Weekly) - Red
    3 => const Color(0xff80C16B), // 月常 (Monthly) - Green
    4 => const Color(0xffE0C345), // 单 (One-time) - Yellow
    5 => const Color(0xffE58C4F), // 其他 (Other) - Orange
    _ => const Color(0xff5c6c70), // 期 (Unknown) - Gray
  };

  bool isExpired(DateTime now) {
    if (updatedAt == null) return false;

    // Kancolle resets happen at 5:00 AM JST (UTC+9)
    // To align this boundary to 00:00, we use a +4 hour offset from UTC.
    // 5:00 JST = 20:00 UTC (previous day). 20:00 + 4 hours = 24:00 = 00:00!
    const int fourHours = 4 * 60 * 60 * 1000;
    const int oneDay = 24 * 60 * 60 * 1000;
    const int oneWeek = 7 * oneDay;

    final t1 = updatedAt!.millisecondsSinceEpoch;
    final t2 = now.millisecondsSinceEpoch;

    bool isDifferentDay() {
      final day1 = (t1 + fourHours) ~/ oneDay;
      final day2 = (t2 + fourHours) ~/ oneDay;
      return day1 != day2;
    }

    bool isDifferentWeek() {
      // Jan 1 1970 is Thursday. To align week boundary to Monday 05:00 JST, subtract 4 days padding.
      final week1 = (t1 + fourHours - (4 * oneDay)) ~/ oneWeek;
      final week2 = (t2 + fourHours - (4 * oneDay)) ~/ oneWeek;
      return week1 != week2;
    }

    bool isDifferentMonth() {
      final date1 = DateTime.fromMillisecondsSinceEpoch(
        t1 + fourHours,
        isUtc: true,
      );
      final date2 = DateTime.fromMillisecondsSinceEpoch(
        t2 + fourHours,
        isUtc: true,
      );
      return date1.month != date2.month || date1.year != date2.year;
    }

    if (!isDifferentDay()) return false;

    // Daily quests (api_type == 1) or specific bd1/bd2 daily IDs
    if (type == 1 || id == 211 || id == 212) return true;

    // Weekly quests
    if (type == 2 && isDifferentWeek()) return true;

    // Monthly quests
    if (type == 3 && isDifferentMonth()) return true;

    return false;
  }
}

class ShipEquipment {
  const ShipEquipment({required this.owned, required this.master});

  final OwnedSlotItem owned;
  final MasterSlotItem? master;
}

enum CombinedFleetType {
  none(0, '出击舰队'),
  carrierTaskForce(1, '空母机动部队'),
  surfaceTaskForce(2, '水上打击部队'),
  transportEscort(3, '输送护卫部队');

  const CombinedFleetType(this.apiValue, this.label);

  final int apiValue;
  final String label;

  static CombinedFleetType fromApiValue(int value) {
    for (final type in values) {
      if (type.apiValue == value) {
        return type;
      }
    }
    return CombinedFleetType.none;
  }
}

class LandBaseSquadronState {
  const LandBaseSquadronState({
    required this.squadronId,
    this.state = 0,
    this.slotItemId = 0,
    this.currentCount = 0,
    this.maxCount = 0,
    this.condition = 1,
  });

  final int squadronId;
  final int state;
  final int slotItemId;
  final int currentCount;
  final int maxCount;
  final int condition;

  LandBaseSquadronState copyWith({
    int? state,
    int? slotItemId,
    int? currentCount,
    int? maxCount,
    int? condition,
  }) => LandBaseSquadronState(
    squadronId: squadronId,
    state: state ?? this.state,
    slotItemId: slotItemId ?? this.slotItemId,
    currentCount: currentCount ?? this.currentCount,
    maxCount: maxCount ?? this.maxCount,
    condition: condition ?? this.condition,
  );
}

class LandBaseState {
  const LandBaseState({
    required this.areaId,
    required this.baseId,
    required this.name,
    this.actionKind = 0,
    this.distanceBase = 0,
    this.distanceBonus = 0,
    this.squadrons = const <LandBaseSquadronState>[],
    this.maxHp,
    this.currentHp,
    this.lastRaidDamage = 0,
  });

  final int areaId;
  final int baseId;
  final String name;
  final int actionKind;
  final int distanceBase;
  final int distanceBonus;
  final List<LandBaseSquadronState> squadrons;
  final int? maxHp;
  final int? currentHp;
  final int lastRaidDamage;

  int get effectiveDistance => distanceBase + distanceBonus;

  LandBaseState copyWith({
    String? name,
    int? actionKind,
    int? distanceBase,
    int? distanceBonus,
    List<LandBaseSquadronState>? squadrons,
    int? maxHp,
    int? currentHp,
    int? lastRaidDamage,
    bool clearHp = false,
  }) => LandBaseState(
    areaId: areaId,
    baseId: baseId,
    name: name ?? this.name,
    actionKind: actionKind ?? this.actionKind,
    distanceBase: distanceBase ?? this.distanceBase,
    distanceBonus: distanceBonus ?? this.distanceBonus,
    squadrons: squadrons ?? this.squadrons,
    maxHp: clearHp ? null : maxHp ?? this.maxHp,
    currentHp: clearHp ? null : currentHp ?? this.currentHp,
    lastRaidDamage: clearHp ? 0 : lastRaidDamage ?? this.lastRaidDamage,
  );
}

class GameState {
  static const Set<int> _uncountedEquipmentMasterIds = <int>{
    42,
    43,
    145,
    146,
    150,
    241,
  };

  const GameState({
    this.memberId = 0,
    this.admiralLevel = 0,
    this.maxShipCount,
    this.maxEquipmentCount,
    this.resources = const <GameResourceType, int>{},
    Map<int, int> useItems = const <int, int>{},
    bool hasUseItemData = false,
    int furnitureCoins = 0,
    bool hasFurnitureCoinData = false,
    this.masterShipTypes = const <int, MasterShipType>{},
    this.masterShips = const <int, MasterShip>{},
    this.masterSlotItems = const <int, MasterSlotItem>{},
    this.masterSlotItemTypes = const <int, String>{},
    this.expansionSlotEquipmentTypeIds = const <int>{},
    this.expansionSlotSpecialRules = const <int, ExpansionSlotSpecialRule>{},
    this.expansionSlotLimitsByShipId = const <int, Set<int>>{},
    this.hasEquipmentCompatibilityData = false,
    this.masterMissions = const <int, MasterMission>{},
    this.masterMapInfos = const <int, MasterMapInfo>{},
    this.masterMapAreas = const <int, String>{},
    Map<int, int> mapDifficulties = const <int, int>{},
    this.memberMapInfos = const <int, MemberMapInfo>{},
    this.ships = const <int, OwnedShip>{},
    this.slotItems = const <int, OwnedSlotItem>{},
    this.fleets = const <Fleet>[],
    this.fleetPresets,
    this.fleetPresetCapacity,
    this.hasLiveFleetPresets = false,
    Map<int, Set<int>>? pendingExpeditionSupplyShipIds,
    this.repairDocks = const <RepairDock>[],
    this.constructionDocks = const <ConstructionDock>[],
    this.landBases = const <LandBaseState>[],
    this.quests = const <int, GameQuest>{},
    this.availableQuests = const <int, GameQuest>{},
    this.hasQuestData = false,
    this.hasCompleteQuestData = false,
    this.activeQuestCount = 0,
    this.questCapacity = 5,
    this.combinedFleetType = CombinedFleetType.none,
    this.serverOrigin = '',
    this.hasMasterData = false,
    this.hasPortData = false,
    this.hasEquipmentInventory = false,
    this.pendingExportShipIds = const <int>{},
    this.combatState = CombatState.empty,
    this.updatedAt,
  }) : // Private nullable backing fields keep pre-hot-reload instances safe.
       // ignore: prefer_initializing_formals
       _useItems = useItems,
       // ignore: prefer_initializing_formals
       _hasUseItemData = hasUseItemData,
       // ignore: prefer_initializing_formals
       _furnitureCoins = furnitureCoins,
       // ignore: prefer_initializing_formals
       _hasFurnitureCoinData = hasFurnitureCoinData,
       // ignore: prefer_initializing_formals
       _mapDifficulties = mapDifficulties,
       // ignore: prefer_initializing_formals
       _pendingExpeditionSupplyShipIds = pendingExpeditionSupplyShipIds;

  static const GameState empty = GameState();

  final int memberId;
  final int admiralLevel;
  final int? maxShipCount;
  final int? maxEquipmentCount;
  final Map<GameResourceType, int> resources;
  final Map<int, int>? _useItems;
  final bool? _hasUseItemData;
  final int? _furnitureCoins;
  final bool? _hasFurnitureCoinData;
  final Map<int, MasterShipType> masterShipTypes;
  final Map<int, MasterShip> masterShips;
  final Map<int, MasterSlotItem> masterSlotItems;
  final Map<int, String> masterSlotItemTypes;
  final Set<int> expansionSlotEquipmentTypeIds;
  final Map<int, ExpansionSlotSpecialRule> expansionSlotSpecialRules;
  final Map<int, Set<int>> expansionSlotLimitsByShipId;
  final bool hasEquipmentCompatibilityData;
  final Map<int, MasterMission> masterMissions;
  final Map<int, MasterMapInfo> masterMapInfos;
  final Map<int, String> masterMapAreas;
  final Map<int, int>? _mapDifficulties;
  final Map<int, MemberMapInfo> memberMapInfos;
  final Map<int, OwnedShip> ships;
  final Map<int, OwnedSlotItem> slotItems;
  final List<Fleet> fleets;

  /// Null until a complete list has been observed or restored for this account.
  final List<FleetPreset>? fleetPresets;
  final int? fleetPresetCapacity;

  /// A complete list has been received during the current capture session.
  final bool hasLiveFleetPresets;
  final Map<int, Set<int>>? _pendingExpeditionSupplyShipIds;

  /// Ship IDs awaiting fuel and ammo data, grouped by the fleet they returned with.
  /// These IDs remain pending if a ship leaves that fleet.
  Map<int, Set<int>> get pendingExpeditionSupplyShipIds =>
      _pendingExpeditionSupplyShipIds ?? const {};

  final List<RepairDock> repairDocks;
  final List<ConstructionDock> constructionDocks;
  final List<LandBaseState> landBases;
  final Map<int, GameQuest> quests;

  /// Tasks observed in this session, including available but unaccepted tasks.
  /// Kept separate from [quests], which drives active progress tracking.
  final Map<int, GameQuest> availableQuests;
  final bool hasQuestData;
  final bool hasCompleteQuestData;
  final int activeQuestCount;
  final int questCapacity;
  final CombinedFleetType combinedFleetType;
  final String serverOrigin;
  final bool hasMasterData;
  final bool hasPortData;
  // Only a complete live inventory response makes equipment exportable.
  final bool hasEquipmentInventory;

  final Set<int> pendingExportShipIds;

  bool get canExportFleet =>
      hasPortData && hasEquipmentInventory && pendingExportShipIds.isEmpty;
  final CombatState combatState;
  final DateTime? updatedAt;

  int? resource(GameResourceType type) => resources[type];
  Map<int, int> get useItems => _useItems ?? const <int, int>{};
  bool get hasUseItemData => _hasUseItemData ?? false;
  int? useItemCount(int id) => hasUseItemData ? (useItems[id] ?? 0) : null;
  int get furnitureCoins => _furnitureCoins ?? 0;
  bool get hasFurnitureCoinData => _hasFurnitureCoinData ?? false;
  int get equipmentCapacityUsed => slotItems.values
      .where(
        (item) => !_uncountedEquipmentMasterIds.contains(item.masterSlotItemId),
      )
      .length;

  List<OwnedShip> shipsForFleet(int fleetId) {
    Fleet? fleet;
    for (final candidate in fleets) {
      if (candidate.id == fleetId) {
        fleet = candidate;
        break;
      }
    }
    if (fleet == null) {
      return const <OwnedShip>[];
    }
    return <OwnedShip>[for (final id in fleet.shipIds) ?ships[id]];
  }

  Fleet? fleetForShip(int shipId) {
    for (final fleet in fleets) {
      if (fleet.shipIds.contains(shipId)) {
        return fleet;
      }
    }
    return null;
  }

  MasterShip? masterForShip(OwnedShip ship) => masterShips[ship.masterId];

  MasterShipType? typeForShip(OwnedShip ship) {
    final master = masterForShip(ship);
    return master == null ? null : masterShipTypes[master.shipTypeId];
  }

  Map<int, int> get mapDifficulties => _mapDifficulties ?? const <int, int>{};

  String? mapName(int areaId, int mapNo) =>
      masterMapInfos[areaId * 100 + mapNo]?.displayName;

  int mapDifficulty(int areaId, int mapNo) =>
      mapDifficulties[areaId * 100 + mapNo] ?? 0;

  List<ShipEquipment> equipmentForShip(OwnedShip ship) {
    final ids = <int>[
      ...ship.slotIds.where((id) => id > 0),
      if (ship.extraSlotId > 0) ship.extraSlotId,
    ];
    return <ShipEquipment>[
      for (final id in ids)
        if (slotItems[id] case final owned?)
          ShipEquipment(
            owned: owned,
            master: masterSlotItems[owned.masterSlotItemId],
          ),
    ];
  }

  GameState copyWith({
    int? memberId,
    int? admiralLevel,
    int? maxShipCount,
    int? maxEquipmentCount,
    Map<GameResourceType, int>? resources,
    Map<int, int>? useItems,
    bool? hasUseItemData,
    int? furnitureCoins,
    bool? hasFurnitureCoinData,
    Map<int, MasterShipType>? masterShipTypes,
    Map<int, MasterShip>? masterShips,
    Map<int, MasterSlotItem>? masterSlotItems,
    Map<int, String>? masterSlotItemTypes,
    Set<int>? expansionSlotEquipmentTypeIds,
    Map<int, ExpansionSlotSpecialRule>? expansionSlotSpecialRules,
    Map<int, Set<int>>? expansionSlotLimitsByShipId,
    bool? hasEquipmentCompatibilityData,
    Map<int, MasterMission>? masterMissions,
    Map<int, MasterMapInfo>? masterMapInfos,
    Map<int, String>? masterMapAreas,
    Map<int, int>? mapDifficulties,
    Map<int, MemberMapInfo>? memberMapInfos,
    Map<int, OwnedShip>? ships,
    Map<int, OwnedSlotItem>? slotItems,
    List<Fleet>? fleets,
    List<FleetPreset>? fleetPresets,
    int? fleetPresetCapacity,
    bool? hasLiveFleetPresets,
    Map<int, Set<int>>? pendingExpeditionSupplyShipIds,
    List<RepairDock>? repairDocks,
    List<ConstructionDock>? constructionDocks,
    List<LandBaseState>? landBases,
    Map<int, GameQuest>? quests,
    Map<int, GameQuest>? availableQuests,
    bool? hasQuestData,
    bool? hasCompleteQuestData,
    int? activeQuestCount,
    int? questCapacity,
    CombinedFleetType? combinedFleetType,
    String? serverOrigin,
    bool? hasMasterData,
    bool? hasPortData,
    bool? hasEquipmentInventory,
    Set<int>? pendingExportShipIds,
    CombatState? combatState,
    DateTime? updatedAt,
  }) {
    return GameState(
      memberId: memberId ?? this.memberId,
      admiralLevel: admiralLevel ?? this.admiralLevel,
      maxShipCount: maxShipCount ?? this.maxShipCount,
      maxEquipmentCount: maxEquipmentCount ?? this.maxEquipmentCount,
      resources: resources ?? this.resources,
      useItems: useItems ?? this.useItems,
      hasUseItemData: hasUseItemData ?? this.hasUseItemData,
      furnitureCoins: furnitureCoins ?? this.furnitureCoins,
      hasFurnitureCoinData: hasFurnitureCoinData ?? this.hasFurnitureCoinData,
      masterShipTypes: masterShipTypes ?? this.masterShipTypes,
      masterShips: masterShips ?? this.masterShips,
      masterSlotItems: masterSlotItems ?? this.masterSlotItems,
      masterSlotItemTypes: masterSlotItemTypes ?? this.masterSlotItemTypes,
      expansionSlotEquipmentTypeIds:
          expansionSlotEquipmentTypeIds ?? this.expansionSlotEquipmentTypeIds,
      expansionSlotSpecialRules:
          expansionSlotSpecialRules ?? this.expansionSlotSpecialRules,
      expansionSlotLimitsByShipId:
          expansionSlotLimitsByShipId ?? this.expansionSlotLimitsByShipId,
      hasEquipmentCompatibilityData:
          hasEquipmentCompatibilityData ?? this.hasEquipmentCompatibilityData,
      masterMissions: masterMissions ?? this.masterMissions,
      masterMapInfos: masterMapInfos ?? this.masterMapInfos,
      masterMapAreas: masterMapAreas ?? this.masterMapAreas,
      mapDifficulties: mapDifficulties ?? this.mapDifficulties,
      memberMapInfos: memberMapInfos ?? this.memberMapInfos,
      ships: ships ?? this.ships,
      slotItems: slotItems ?? this.slotItems,
      fleets: fleets ?? this.fleets,
      fleetPresets: fleetPresets ?? this.fleetPresets,
      fleetPresetCapacity: fleetPresetCapacity ?? this.fleetPresetCapacity,
      hasLiveFleetPresets: hasLiveFleetPresets ?? this.hasLiveFleetPresets,
      pendingExpeditionSupplyShipIds:
          pendingExpeditionSupplyShipIds ?? this.pendingExpeditionSupplyShipIds,
      repairDocks: repairDocks ?? this.repairDocks,
      constructionDocks: constructionDocks ?? this.constructionDocks,
      landBases: landBases ?? this.landBases,
      quests: quests ?? this.quests,
      availableQuests: availableQuests ?? this.availableQuests,
      hasQuestData: hasQuestData ?? this.hasQuestData,
      hasCompleteQuestData: hasCompleteQuestData ?? this.hasCompleteQuestData,
      activeQuestCount: activeQuestCount ?? this.activeQuestCount,
      questCapacity: questCapacity ?? this.questCapacity,
      combinedFleetType: combinedFleetType ?? this.combinedFleetType,
      serverOrigin: serverOrigin ?? this.serverOrigin,
      hasMasterData: hasMasterData ?? this.hasMasterData,
      hasPortData: hasPortData ?? this.hasPortData,
      hasEquipmentInventory:
          hasEquipmentInventory ?? this.hasEquipmentInventory,
      pendingExportShipIds: pendingExportShipIds ?? this.pendingExportShipIds,
      combatState: combatState ?? this.combatState,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

import 'package:flutter/material.dart';

enum RelicSlot {
  weapon,    // Slot 1: Weapon Edge / Catalyst Tip (Base ATK & Crit Multipliers)
  armor,     // Slot 2: Core Plating / Harness (Armor, Resistance & Max HP)
  boots,     // Slot 3: Kinetic Gyro / Piston Joint (Speed & AP Turn Accumulation Rate)
  offhand,   // Slot 4: Ancillary Guard / Plinth Bulwark
  talisman,  // Slot 5: Catalyst Talisman / Anima Focus
  sigil,     // Slot 6: Sovereign Sigil / Crest
  totem,     // Slot 7: Ash Totem / Relic Idol (Hybrid Attribute & Synergy Focus)
}

extension RelicSlotArmature on RelicSlot {
  static const List<RelicSlot> activeSlots = [
    RelicSlot.weapon,
    RelicSlot.armor,
    RelicSlot.talisman,
    RelicSlot.sigil,
    RelicSlot.totem,
  ];

  /// Master GDD §7.3 Armature Relic Gear Slot Names
  String get armatureSlotName {
    switch (this) {
      case RelicSlot.weapon:
        return 'Weapon Edge / Catalyst Tip';
      case RelicSlot.armor:
        return 'Core Plating / Harness';
      case RelicSlot.boots:
        return 'Kinetic Gyro / Piston Joint';
      case RelicSlot.offhand:
        return 'Ancillary Guard / Bulwark';
      case RelicSlot.talisman:
        return 'Catalyst Talisman / Focus';
      case RelicSlot.sigil:
        return 'Sovereign Sigil / Crest';
      case RelicSlot.totem:
        return 'Ash Totem / Relic Idol';
    }
  }

  String get armatureRoleDescription {
    switch (this) {
      case RelicSlot.weapon:
        return 'Base ATK & Critical Multipliers';
      case RelicSlot.armor:
        return 'Armor, Resistance & Max HP';
      case RelicSlot.boots:
        return 'Speed & AP Turn Rate';
      case RelicSlot.offhand:
        return 'Flat Defense & Guarding';
      case RelicSlot.talisman:
        return 'Critical Power & Focus';
      case RelicSlot.sigil:
        return 'All Attributes & Synergy';
      case RelicSlot.totem:
        return 'Hybrid Power, Speed & Set Completion';
    }
  }

  bool get isCoreArmatureSlot =>
      this == RelicSlot.weapon || this == RelicSlot.armor || this == RelicSlot.boots;
}

enum RelicSubStatType {
  critRate,        // +3% to +6% Crit Rate
  critDamage,      // +10% to +20% Crit Damage
  speed,           // +3 to +6 Speed
  debuffAccuracy,  // +6% to +12% Debuff Infliction Accuracy
  lifesteal,       // +4% to +8% Lifesteal
  armorPenetration,// +5% to +10% Armor Piercing
  ultimateCharge,  // +8% to +16% Ultimate Charge Rate
  ultimateDamage,  // +12% to +25% Ultimate Ability Damage
  attack,          // +15 to +30 ATK
  defense,         // +15 to +30 DEF
  hp,              // +60 to +120 HP
  cinderPerAttack, // +1 to +3 Cinder per Basic Attack
  aoeDamage,       // +6% to +12% AoE Skill Damage
  healShieldPower, // +6% to +12% Healing & Aegis Shield Potency
}

@immutable
class RelicSubStat {
  final RelicSubStatType type;
  final double value;

  const RelicSubStat({
    required this.type,
    required this.value,
  });

  String get displayLabel {
    switch (type) {
      case RelicSubStatType.critRate:
        return '+${(value * 100).toStringAsFixed(1)}% CRIT Rate';
      case RelicSubStatType.critDamage:
        return '+${(value * 100).toStringAsFixed(1)}% CRIT DMG';
      case RelicSubStatType.speed:
        return '+${value.toInt()} SPD';
      case RelicSubStatType.debuffAccuracy:
        return '+${(value * 100).toStringAsFixed(1)}% Accuracy';
      case RelicSubStatType.lifesteal:
        return '+${(value * 100).toStringAsFixed(1)}% Lifesteal';
      case RelicSubStatType.armorPenetration:
        return '+${(value * 100).toStringAsFixed(1)}% Armor Pen';
      case RelicSubStatType.ultimateCharge:
        return '+${(value * 100).toStringAsFixed(1)}% Ult Charge';
      case RelicSubStatType.ultimateDamage:
        return '+${(value * 100).toStringAsFixed(1)}% Ult DMG';
      case RelicSubStatType.attack:
        return '+${value.toInt()} ATK';
      case RelicSubStatType.defense:
        return '+${value.toInt()} DEF';
      case RelicSubStatType.hp:
        return '+${value.toInt()} HP';
      case RelicSubStatType.cinderPerAttack:
        return '+${value.toInt()} Cinder/Atk';
      case RelicSubStatType.aoeDamage:
        return '+${(value * 100).toStringAsFixed(0)}% AoE DMG';
      case RelicSubStatType.healShieldPower:
        return '+${(value * 100).toStringAsFixed(0)}% Heal/Ward';
    }
  }

  Color get displayColor {
    switch (type) {
      case RelicSubStatType.critRate:
        return const Color(0xFFFFB300);
      case RelicSubStatType.critDamage:
        return const Color(0xFFFF7043);
      case RelicSubStatType.speed:
        return const Color(0xFF26C6DA);
      case RelicSubStatType.debuffAccuracy:
        return const Color(0xFF7C4DFF);
      case RelicSubStatType.lifesteal:
        return const Color(0xFFEF5350);
      case RelicSubStatType.armorPenetration:
        return const Color(0xFFE040FB);
      case RelicSubStatType.ultimateCharge:
        return const Color(0xFFFFD54F);
      case RelicSubStatType.ultimateDamage:
        return const Color(0xFFFF5252);
      case RelicSubStatType.attack:
        return const Color(0xFFFF8A65);
      case RelicSubStatType.defense:
        return const Color(0xFF90CAF9);
      case RelicSubStatType.hp:
        return const Color(0xFFA5D6A7);
      case RelicSubStatType.cinderPerAttack:
        return const Color(0xFFFF6D00);
      case RelicSubStatType.aoeDamage:
        return const Color(0xFFFF7043);
      case RelicSubStatType.healShieldPower:
        return const Color(0xFF69F0AE);
    }
  }

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'value': value,
  };

  factory RelicSubStat.fromJson(Map<String, dynamic> json) {
    return RelicSubStat(
      type: RelicSubStatType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => RelicSubStatType.critRate,
      ),
      value: (json['value'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

enum RelicSetType {
  bloodleech,    // 2-pc: +15% Lifesteal
  ironclad,      // 2-pc: +20% Defense (+25 Flat)
  tempest,       // 2-pc: +12 Speed
  shadowstalker, // 2-pc: +15% Crit Rate, +10 Speed
  bonepiercer,   // 2-pc: +20% Armor Penetration
  soulbinder,    // 2-pc: +25% Ultimate Charge Rate
  hexseeker,     // 2-pc: +20% Debuff Infliction Accuracy
  executioner,   // 4-pc: +30% Crit DMG, +10% Crit Rate
  blightweaver,  // 4-pc: Attacks inflict Blight; +30% DMG vs Blighted foes
  dreadnought,   // 4-pc: +30% Max HP; reflects 20% damage back to attackers
  cataclysm,     // 4-pc: +40% Ultimate Ability Damage
  cinderforged,  // 2/4-pc: +4/+10 Cinder per Attack, +15 ATK, +15 Starting Cinders (Dungeon/Quest)
  pyrebound,     // 2/4-pc: +20%/+45% AoE Skill DMG, AoE applies 2s Burn
  sanctified,    // 2/4-pc: +25%/+50% Heal/Ward Potency, skills mend lowest ally
}

enum RelicRarity {
  common,
  rare,
  epic,
  legendary,
}

enum RelicJewelType {
  emberRuby,      // +24 ATK, +3% Crit Rate
  ironheartOnyx,  // +180 HP, +18 DEF
  cinderOpal,     // +2 Cinder/Atk, +12 ATK
  verdigrisJade,  // +8 SPD, +8% AoE DMG
  sanctuaryPearl, // +12% Heal/Ward, +120 HP
}

extension RelicJewelInfo on RelicJewelType {
  String get displayName {
    switch (this) {
      case RelicJewelType.emberRuby:
        return 'Ember Ruby';
      case RelicJewelType.ironheartOnyx:
        return 'Ironheart Onyx';
      case RelicJewelType.cinderOpal:
        return 'Cinder Opal';
      case RelicJewelType.verdigrisJade:
        return 'Verdigris Jade';
      case RelicJewelType.sanctuaryPearl:
        return 'Sanctuary Pearl';
    }
  }

  String get statSummary {
    switch (this) {
      case RelicJewelType.emberRuby:
        return '+24 ATK • +3% Crit';
      case RelicJewelType.ironheartOnyx:
        return '+180 HP • +18 DEF';
      case RelicJewelType.cinderOpal:
        return '+2 Cinder/Atk • +12 ATK';
      case RelicJewelType.verdigrisJade:
        return '+8 SPD • +8% AoE';
      case RelicJewelType.sanctuaryPearl:
        return '+12% Heal/Ward • +120 HP';
    }
  }

  Color get color {
    switch (this) {
      case RelicJewelType.emberRuby:
        return const Color(0xFFFF5252);
      case RelicJewelType.ironheartOnyx:
        return const Color(0xFF90CAF9);
      case RelicJewelType.cinderOpal:
        return const Color(0xFFFF9100);
      case RelicJewelType.verdigrisJade:
        return const Color(0xFF26C6DA);
      case RelicJewelType.sanctuaryPearl:
        return const Color(0xFF69F0AE);
    }
  }

  IconData get icon => Icons.diamond;

  int get goldCost => 120;
  int get oreCost => 20;

  List<RelicSubStat> get bonusSubStats {
    switch (this) {
      case RelicJewelType.emberRuby:
        return const [
          RelicSubStat(type: RelicSubStatType.attack, value: 24),
          RelicSubStat(type: RelicSubStatType.critRate, value: 0.03),
        ];
      case RelicJewelType.ironheartOnyx:
        return const [
          RelicSubStat(type: RelicSubStatType.hp, value: 180),
          RelicSubStat(type: RelicSubStatType.defense, value: 18),
        ];
      case RelicJewelType.cinderOpal:
        return const [
          RelicSubStat(type: RelicSubStatType.cinderPerAttack, value: 2),
          RelicSubStat(type: RelicSubStatType.attack, value: 12),
        ];
      case RelicJewelType.verdigrisJade:
        return const [
          RelicSubStat(type: RelicSubStatType.speed, value: 8),
          RelicSubStat(type: RelicSubStatType.aoeDamage, value: 0.08),
        ];
      case RelicJewelType.sanctuaryPearl:
        return const [
          RelicSubStat(type: RelicSubStatType.healShieldPower, value: 0.12),
          RelicSubStat(type: RelicSubStatType.hp, value: 120),
        ];
    }
  }
}

enum RelicInscriptionType {
  ashenEdge,       // +28 ATK, +6% Armor Pen
  vanguardsWard,   // +20 DEF, +140 HP
  cruciblePulse,   // +2 Cinder/Atk, +10% Ult Charge
  sanguineLeech,   // +7% Lifesteal, +15 ATK
  cataclysmicRune, // +10% AoE DMG, +12% Crit DMG
}

extension RelicInscriptionInfo on RelicInscriptionType {
  String get displayName {
    switch (this) {
      case RelicInscriptionType.ashenEdge:
        return 'Ashen Edge';
      case RelicInscriptionType.vanguardsWard:
        return "Vanguard's Ward";
      case RelicInscriptionType.cruciblePulse:
        return 'Crucible Pulse';
      case RelicInscriptionType.sanguineLeech:
        return 'Sanguine Leech';
      case RelicInscriptionType.cataclysmicRune:
        return 'Cataclysmic Rune';
    }
  }

  String get statSummary {
    switch (this) {
      case RelicInscriptionType.ashenEdge:
        return '+28 ATK • +6% Armor Pen';
      case RelicInscriptionType.vanguardsWard:
        return '+20 DEF • +140 HP';
      case RelicInscriptionType.cruciblePulse:
        return '+2 Cinder/Atk • +10% Ult Charge';
      case RelicInscriptionType.sanguineLeech:
        return '+7% Lifesteal • +15 ATK';
      case RelicInscriptionType.cataclysmicRune:
        return '+10% AoE • +12% Crit DMG';
    }
  }

  Color get color {
    switch (this) {
      case RelicInscriptionType.ashenEdge:
        return const Color(0xFFFF8A65);
      case RelicInscriptionType.vanguardsWard:
        return const Color(0xFF64B5F6);
      case RelicInscriptionType.cruciblePulse:
        return const Color(0xFFFFD54F);
      case RelicInscriptionType.sanguineLeech:
        return const Color(0xFFEF5350);
      case RelicInscriptionType.cataclysmicRune:
        return const Color(0xFFE040FB);
    }
  }

  IconData get icon => Icons.auto_fix_high;

  int get goldCost => 160;
  int get oreCost => 30;

  List<RelicSubStat> get bonusSubStats {
    switch (this) {
      case RelicInscriptionType.ashenEdge:
        return const [
          RelicSubStat(type: RelicSubStatType.attack, value: 28),
          RelicSubStat(type: RelicSubStatType.armorPenetration, value: 0.06),
        ];
      case RelicInscriptionType.vanguardsWard:
        return const [
          RelicSubStat(type: RelicSubStatType.defense, value: 20),
          RelicSubStat(type: RelicSubStatType.hp, value: 140),
        ];
      case RelicInscriptionType.cruciblePulse:
        return const [
          RelicSubStat(type: RelicSubStatType.cinderPerAttack, value: 2),
          RelicSubStat(type: RelicSubStatType.ultimateCharge, value: 0.10),
        ];
      case RelicInscriptionType.sanguineLeech:
        return const [
          RelicSubStat(type: RelicSubStatType.lifesteal, value: 0.07),
          RelicSubStat(type: RelicSubStatType.attack, value: 15),
        ];
      case RelicInscriptionType.cataclysmicRune:
        return const [
          RelicSubStat(type: RelicSubStatType.aoeDamage, value: 0.10),
          RelicSubStat(type: RelicSubStatType.critDamage, value: 0.12),
        ];
    }
  }
}

@immutable
class RelicEntity {
  final String id;
  final String name;
  final RelicSlot slot;
  final RelicRarity rarity;
  final RelicSetType setType;
  final int bonusAttack;
  final int bonusDefense;
  final int bonusHp;
  final int bonusSpeed;
  final double bonusCritRate;
  final List<RelicSubStat> subStats;
  final String description;
  final String? equippedUnitId;
  final int upgradeLevel; // 0 to 10
  final RelicJewelType? socketedJewel;
  final int jewelTier; // 1 to 3
  final RelicInscriptionType? inscription;
  final int inscriptionTier; // 1 to 3

  const RelicEntity({
    required this.id,
    required this.name,
    required this.slot,
    required this.rarity,
    required this.setType,
    this.bonusAttack = 0,
    this.bonusDefense = 0,
    this.bonusHp = 0,
    this.bonusSpeed = 0,
    this.bonusCritRate = 0.0,
    this.subStats = const [],
    required this.description,
    this.equippedUnitId,
    this.upgradeLevel = 0,
    this.socketedJewel,
    this.jewelTier = 1,
    this.inscription,
    this.inscriptionTier = 1,
  });

  static double tierMultiplier(int tier) =>
      tier >= 3 ? 2.0 : (tier == 2 ? 1.5 : 1.0);

  /// Forged gear tier unlocked by Sculptor level:
  /// Lv.1–19 = Tier 1, Lv.20–29 = Tier 2, Lv.30–39 = Tier 3, Lv.40–49 = Tier 4, Lv.50 = Tier 5.
  static int forgeTierForLevel(int sculptorLevel) {
    if (sculptorLevel >= 50) return 5;
    if (sculptorLevel >= 40) return 4;
    if (sculptorLevel >= 30) return 3;
    if (sculptorLevel >= 20) return 2;
    return 1;
  }

  /// Stat scaling multiplier for forged gear tiers (early is solid, endgame scales strongly).
  static double forgeTierStatMultiplier(int forgeTier) {
    switch (forgeTier) {
      case 5:
        return 2.85;
      case 4:
        return 2.25;
      case 3:
        return 1.75;
      case 2:
        return 1.35;
      case 1:
      default:
        return 1.0;
    }
  }

  List<RelicSubStat> get _allEffectiveSubStats => [
    ...subStats,
    if (socketedJewel != null)
      for (final s in socketedJewel!.bonusSubStats)
        RelicSubStat(type: s.type, value: s.value * tierMultiplier(jewelTier)),
    if (inscription != null)
      for (final s in inscription!.bonusSubStats)
        RelicSubStat(
          type: s.type,
          value: s.value * tierMultiplier(inscriptionTier),
        ),
  ];

  String get displayName {
    if (upgradeLevel >= 10) {
      return '★ $name +10 [MASTERWORK]';
    } else if (upgradeLevel > 0) {
      return '$name +$upgradeLevel';
    }
    return name;
  }

  /// Whether relic has achieved the Masterwork Armature Awakening tier (+10)
  bool get isMasterwork => upgradeLevel >= 10;
  bool get canUpgrade => upgradeLevel < 10;

  /// Effective Crit Rate including both base weapon/item crit and all sub-stat/jewel/enchant rolls
  double get totalCritRate {
    double crit = bonusCritRate;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.critRate) {
        crit += s.value;
      }
    }
    return crit;
  }

  /// Total Crit Damage provided by sub-stats, jewels, and inscriptions
  double get totalCritDamage {
    double critDmg = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.critDamage) {
        critDmg += s.value;
      }
    }
    return critDmg;
  }

  /// Total Lifesteal provided by sub-stats, jewels, and inscriptions
  double get totalSubLifesteal {
    double ls = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.lifesteal) {
        ls += s.value;
      }
    }
    return ls;
  }

  /// Total Armor Penetration provided by sub-stats, jewels, and inscriptions
  double get totalArmorPenetration {
    double pen = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.armorPenetration) {
        pen += s.value;
      }
    }
    return pen;
  }

  /// Total Ultimate Charge Rate provided by sub-stats, jewels, and inscriptions
  double get totalUltimateCharge {
    double charge = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.ultimateCharge) {
        charge += s.value;
      }
    }
    return charge;
  }

  /// Total Ultimate Damage bonus provided by sub-stats, jewels, and inscriptions
  double get totalUltimateDamage {
    double ultDmg = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.ultimateDamage) {
        ultDmg += s.value;
      }
    }
    return ultDmg;
  }

  /// Total Debuff Accuracy provided by sub-stats, jewels, and inscriptions
  double get totalDebuffAccuracy {
    double acc = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.debuffAccuracy) {
        acc += s.value;
      }
    }
    return acc;
  }

  /// Total bonus Cinder per basic attack provided by sub-stats, jewels, and inscriptions
  int get totalCinderPerAttack {
    int cinders = 0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.cinderPerAttack) {
        cinders += s.value.round();
      }
    }
    return cinders;
  }

  /// Total bonus AoE damage provided by sub-stats, jewels, and inscriptions
  double get totalAoeDamage {
    double aoe = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.aoeDamage) {
        aoe += s.value;
      }
    }
    return aoe;
  }

  /// Total bonus Healing & Shield potency provided by sub-stats, jewels, and inscriptions
  double get totalHealShieldPower {
    double heal = 0.0;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.healShieldPower) {
        heal += s.value;
      }
    }
    return heal;
  }

  /// Total Attack including sub-stats, jewels, inscriptions, and +10 Masterwork resonance
  int get totalAttack {
    int atk = bonusAttack;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.attack) {
        atk += s.value.toInt();
      }
    }
    if (isMasterwork) {
      atk = (atk * 1.10).round();
    }
    return atk;
  }

  /// Total Defense including sub-stats, jewels, inscriptions, and +10 Masterwork resonance
  int get totalDefense {
    int def = bonusDefense;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.defense) {
        def += s.value.toInt();
      }
    }
    if (isMasterwork) {
      def = (def * 1.10).round();
    }
    return def;
  }

  /// Total HP including sub-stats, jewels, inscriptions, and +10 Masterwork resonance
  int get totalHp {
    int hp = bonusHp;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.hp) {
        hp += s.value.toInt();
      }
    }
    if (isMasterwork) {
      hp = (hp * 1.10).round();
    }
    return hp;
  }

  /// Total Speed including sub-stats, jewels, inscriptions, and +10 Masterwork resonance
  int get totalSpeed {
    int spd = bonusSpeed;
    for (final s in _allEffectiveSubStats) {
      if (s.type == RelicSubStatType.speed) {
        spd += s.value.toInt();
      }
    }
    if (isMasterwork && spd > 0) {
      spd = (spd * 1.10).round();
    }
    return spd;
  }

  /// World promotion refinement cap (Tied to unlocked Chapter / World tier):
  /// - Chapter 1: Refinement Cap +3
  /// - Chapter 2: Refinement Cap +6
  /// - Chapter 3+: Refinement Cap +10 (Master Armature Awakening)
  static int maxRefinementTierForChapter(int chapter) {
    if (chapter <= 1) return 3;
    if (chapter == 2) return 6;
    return 10;
  }

  bool canUpgradeForChapter(int chapter) => upgradeLevel < maxRefinementTierForChapter(chapter);
  int get upgradeCostIchor => (upgradeLevel + 1) * 85;
  int get upgradeCostOre => ((upgradeLevel + 1) * 6).clamp(5, 50);

  /// Mission-specific Relic Sets (different equipment sets themed to each mission / region):
  /// - Mission 1 (Ashen Perimeter): Ironclad (+DEF) & Tempest (+SPD)
  /// - Mission 2 (Smoldering Barricade): Bloodleech (+Lifesteal) & Shadowstalker (+CRIT/SPD)
  /// - Mission 3+ (Sanctuary Frontier / Caldera): Executioner, Blightweaver, Dreadnought
  static List<RelicSetType> setsForChapter(int chapter) {
    switch (chapter) {
      case 1:
        return const [
          RelicSetType.ironclad,
          RelicSetType.tempest,
          RelicSetType.soulbinder,
        ];
      case 2:
        return const [
          RelicSetType.bloodleech,
          RelicSetType.shadowstalker,
          RelicSetType.bonepiercer,
          RelicSetType.hexseeker,
          RelicSetType.ironclad,
        ];
      case 3:
      default:
        return const [
          RelicSetType.executioner,
          RelicSetType.blightweaver,
          RelicSetType.dreadnought,
          RelicSetType.cataclysm,
          RelicSetType.bloodleech,
          RelicSetType.shadowstalker,
          RelicSetType.bonepiercer,
          RelicSetType.soulbinder,
          RelicSetType.hexseeker,
        ];
    }
  }

  RelicEntity copyWith({
    String? id,
    String? name,
    RelicSlot? slot,
    RelicRarity? rarity,
    RelicSetType? setType,
    int? bonusAttack,
    int? bonusDefense,
    int? bonusHp,
    int? bonusSpeed,
    double? bonusCritRate,
    List<RelicSubStat>? subStats,
    String? description,
    String? equippedUnitId,
    bool clearEquipped = false,
    int? upgradeLevel,
    RelicJewelType? socketedJewel,
    int? jewelTier,
    bool clearJewel = false,
    RelicInscriptionType? inscription,
    int? inscriptionTier,
    bool clearInscription = false,
  }) {
    return RelicEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      slot: slot ?? this.slot,
      rarity: rarity ?? this.rarity,
      setType: setType ?? this.setType,
      bonusAttack: bonusAttack ?? this.bonusAttack,
      bonusDefense: bonusDefense ?? this.bonusDefense,
      bonusHp: bonusHp ?? this.bonusHp,
      bonusSpeed: bonusSpeed ?? this.bonusSpeed,
      bonusCritRate: bonusCritRate ?? this.bonusCritRate,
      subStats: subStats ?? this.subStats,
      description: description ?? this.description,
      equippedUnitId: clearEquipped ? null : (equippedUnitId ?? this.equippedUnitId),
      upgradeLevel: upgradeLevel ?? this.upgradeLevel,
      socketedJewel: clearJewel ? null : (socketedJewel ?? this.socketedJewel),
      jewelTier: clearJewel ? 1 : (jewelTier ?? this.jewelTier),
      inscription: clearInscription ? null : (inscription ?? this.inscription),
      inscriptionTier: clearInscription ? 1 : (inscriptionTier ?? this.inscriptionTier),
    );
  }

  static bool isFivePieceCraftedSet(RelicSetType type) {
    switch (type) {
      case RelicSetType.cinderforged:
      case RelicSetType.pyrebound:
      case RelicSetType.sanctified:
      case RelicSetType.ironclad:
      case RelicSetType.bloodleech:
      case RelicSetType.executioner:
        return true;
      default:
        return false;
    }
  }

  static int setMinPieces(RelicSetType type) {
    switch (type) {
      case RelicSetType.blightweaver:
      case RelicSetType.dreadnought:
      case RelicSetType.cataclysm:
        return 4;
      default:
        return 2;
    }
  }

  Color get rarityColor {
    switch (rarity) {
      case RelicRarity.common:
        return const Color(0xFF9E9E9E);
      case RelicRarity.rare:
        return const Color(0xFF42A5F5);
      case RelicRarity.epic:
        return const Color(0xFFAB47BC);
      case RelicRarity.legendary:
        return const Color(0xFFFFB300);
    }
  }

  IconData get slotIcon {
    switch (slot) {
      case RelicSlot.weapon:
        return Icons.colorize;
      case RelicSlot.armor:
        return Icons.shield;
      case RelicSlot.offhand:
        return Icons.security;
      case RelicSlot.boots:
        return Icons.directions_walk;
      case RelicSlot.talisman:
        return Icons.auto_awesome;
      case RelicSlot.sigil:
        return Icons.token;
      case RelicSlot.totem:
        return Icons.temple_buddhist;
    }
  }

  static String setBonusDescription(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
        return '2pc: +15% Lifesteal • 3pc: +20 ATK, +5% Crit • 4pc: +25% Lifesteal, +40 ATK • 5pc: +35% Lifesteal, +65 ATK, +15% Crit DMG';
      case RelicSetType.ironclad:
        return '2pc: +20% DEF (+25) • 3pc: +180 HP, +15 DEF • 4pc: +400 HP, +40 DEF • 5pc: +700 HP, +75 DEF, +10% Heal/Ward';
      case RelicSetType.tempest:
        return '2-Piece: +12 Initiative Speed for faster turn ticks';
      case RelicSetType.shadowstalker:
        return '2-Piece: +15% Critical Strike Chance & +10 Initiative Speed';
      case RelicSetType.bonepiercer:
        return '2-Piece: +20% Armor Penetration against enemy defenses';
      case RelicSetType.soulbinder:
        return '2-Piece: +25% Ultimate / Limit Burst charge rate';
      case RelicSetType.hexseeker:
        return '2-Piece: +20% Debuff Infliction Accuracy';
      case RelicSetType.executioner:
        return '2pc: +8% Crit, +15 ATK • 3pc: +15% Crit DMG, +10% Armor Pen • 4pc: +45% Crit DMG, +18% Crit • 5pc: +70% Crit DMG, +25% Armor Pen, +40 ATK';
      case RelicSetType.blightweaver:
        return '4-Piece: +15% ATK (+20 Flat); strikes inflict 3-turn Blight poison; +30% damage vs Blighted foes';
      case RelicSetType.dreadnought:
        return '4-Piece: +30% Maximum HP (+150 Flat); reflects 20% incoming damage back to attacker';
      case RelicSetType.cataclysm:
        return '4-Piece: +40% Ultimate Ability / Limit Burst strike damage';
      case RelicSetType.cinderforged:
        return '2pc: +4 Cinder/Atk, +15 ATK • 3pc: +15 ATK, +8% Ult Charge • 4pc: +10 Cinder/Atk, +15 Start Cinders • 5pc: +14 Cinder/Atk, +25 Start Cinders, +15% AoE';
      case RelicSetType.pyrebound:
        return '2pc: +20% AoE, +15 ATK • 3pc: +15 ATK, +6% Crit • 4pc: +45% AoE, Burn • 5pc: +65% AoE, +15% Crit DMG, +2 Cinder/Atk';
      case RelicSetType.sanctified:
        return '2pc: +25% Heal/Ward, +120 HP • 3pc: +20 DEF, +8% Ult Charge • 4pc: +50% Heal/Ward, Mend • 5pc: +70% Heal/Ward, +220 HP, +2 Cinder/Atk';
    }
  }

  static String setName(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
        return 'Bloodleech (2-5pc)';
      case RelicSetType.ironclad:
        return 'Ironclad Bastion (2-5pc)';
      case RelicSetType.tempest:
        return 'Tempest Weaver (2-Piece)';
      case RelicSetType.shadowstalker:
        return 'Shadowstalker (2-Piece)';
      case RelicSetType.bonepiercer:
        return 'Bonepiercer (2-Piece)';
      case RelicSetType.soulbinder:
        return 'Soulbinder (2-Piece)';
      case RelicSetType.hexseeker:
        return 'Hexseeker (2-Piece)';
      case RelicSetType.executioner:
        return 'Executioner (2-5pc)';
      case RelicSetType.blightweaver:
        return 'Blightweaver (4-Piece)';
      case RelicSetType.dreadnought:
        return 'Dreadnought Bastion (4-Piece)';
      case RelicSetType.cataclysm:
        return 'Cataclysm (4-Piece)';
      case RelicSetType.cinderforged:
        return 'Cinderforged (2-5pc)';
      case RelicSetType.pyrebound:
        return 'Pyrebound (2-5pc)';
      case RelicSetType.sanctified:
        return 'Sanctified (2-5pc)';
    }
  }

  static int setRequiredPieces(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
      case RelicSetType.ironclad:
      case RelicSetType.tempest:
      case RelicSetType.shadowstalker:
      case RelicSetType.bonepiercer:
      case RelicSetType.soulbinder:
      case RelicSetType.hexseeker:
      case RelicSetType.cinderforged:
      case RelicSetType.pyrebound:
      case RelicSetType.sanctified:
      case RelicSetType.executioner:
        return 2;
      case RelicSetType.blightweaver:
      case RelicSetType.dreadnought:
      case RelicSetType.cataclysm:
        return 4;
    }
  }

  static String setTacticalRole(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
        return 'Sustain & Brawling (ideal for Frontline Skirmishers & Warriors)';
      case RelicSetType.ironclad:
        return 'Damage Mitigation (ideal for Juggernauts & Guardian Tanks)';
      case RelicSetType.tempest:
        return 'Turn Acceleration (ideal for Supports & Fast Disrupters)';
      case RelicSetType.shadowstalker:
        return 'Precision & First Strike (ideal for Assassins & Marksmen)';
      case RelicSetType.bonepiercer:
        return 'Armor Shredding (ideal for high-defense boss encounters)';
      case RelicSetType.soulbinder:
        return 'Energy Generation (ideal for rapid Limit Burst cyclers)';
      case RelicSetType.hexseeker:
        return 'Affliction Dominance (ideal for Occultists & Blight spreaders)';
      case RelicSetType.executioner:
        return 'Burst Lethality (ideal for Crit-focused DPS & Assassins)';
      case RelicSetType.blightweaver:
        return 'Attritional Damage & DoT (ideal for Occultists & Mages)';
      case RelicSetType.dreadnought:
        return 'Thorns & Mega Tanking (ideal for pure High-HP Juggernauts)';
      case RelicSetType.cataclysm:
        return 'Ultimate Decimation (ideal for devastating Limit Burst finish)';
      case RelicSetType.cinderforged:
        return 'Dungeon & Quest Exclusive — Rapid Cinder Generation & Skill Cycling';
      case RelicSetType.pyrebound:
        return 'AoE & Cleave Specialist — Amplifies multi-target skills & applies Burn';
      case RelicSetType.sanctified:
        return 'Healer & Ward Specialist — Boosts healing, Aegis shields & squad sustain';
    }
  }

  static Color setAccentColor(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
        return const Color(0xFFEF5350);
      case RelicSetType.ironclad:
        return const Color(0xFF42A5F5);
      case RelicSetType.tempest:
        return const Color(0xFF26C6DA);
      case RelicSetType.shadowstalker:
        return const Color(0xFFFFB300);
      case RelicSetType.bonepiercer:
        return const Color(0xFFE040FB);
      case RelicSetType.soulbinder:
        return const Color(0xFFFFD54F);
      case RelicSetType.hexseeker:
        return const Color(0xFF7C4DFF);
      case RelicSetType.executioner:
        return const Color(0xFFAB47BC);
      case RelicSetType.blightweaver:
        return const Color(0xFF66BB6A);
      case RelicSetType.dreadnought:
        return const Color(0xFF7E57C2);
      case RelicSetType.cataclysm:
        return const Color(0xFFFF5252);
      case RelicSetType.cinderforged:
        return const Color(0xFFFF6D00);
      case RelicSetType.pyrebound:
        return const Color(0xFFFF7043);
      case RelicSetType.sanctified:
        return const Color(0xFF69F0AE);
    }
  }

  static IconData setIcon(RelicSetType type) {
    switch (type) {
      case RelicSetType.bloodleech:
        return Icons.water_drop;
      case RelicSetType.ironclad:
        return Icons.shield;
      case RelicSetType.tempest:
        return Icons.air;
      case RelicSetType.shadowstalker:
        return Icons.flash_on;
      case RelicSetType.bonepiercer:
        return Icons.colorize;
      case RelicSetType.soulbinder:
        return Icons.auto_awesome;
      case RelicSetType.hexseeker:
        return Icons.visibility;
      case RelicSetType.executioner:
        return Icons.colorize;
      case RelicSetType.blightweaver:
        return Icons.bubble_chart;
      case RelicSetType.dreadnought:
        return Icons.security;
      case RelicSetType.cataclysm:
        return Icons.whatshot;
      case RelicSetType.cinderforged:
        return Icons.local_fire_department;
      case RelicSetType.pyrebound:
        return Icons.whatshot_outlined;
      case RelicSetType.sanctified:
        return Icons.healing;
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slot': slot.name,
      'rarity': rarity.name,
      'setType': setType.name,
      'bonusAttack': bonusAttack,
      'bonusDefense': bonusDefense,
      'bonusHp': bonusHp,
      'bonusSpeed': bonusSpeed,
      'bonusCritRate': bonusCritRate,
      'subStats': subStats.map((s) => s.toJson()).toList(),
      'description': description,
      'equippedUnitId': equippedUnitId,
      'upgradeLevel': upgradeLevel,
      if (socketedJewel != null) 'socketedJewel': socketedJewel!.name,
      if (jewelTier > 1) 'jewelTier': jewelTier,
      if (inscription != null) 'inscription': inscription!.name,
      if (inscriptionTier > 1) 'inscriptionTier': inscriptionTier,
    };
  }

  factory RelicEntity.fromJson(Map<String, dynamic> json) {
    final jewelName = json['socketedJewel'] as String?;
    final inscName = json['inscription'] as String?;
    return RelicEntity(
      id: json['id'] as String,
      name: json['name'] as String,
      slot: RelicSlot.values.firstWhere(
        (s) => s.name == json['slot'],
        orElse: () => RelicSlot.weapon,
      ),
      rarity: RelicRarity.values.firstWhere(
        (r) => r.name == json['rarity'],
        orElse: () => RelicRarity.common,
      ),
      setType: RelicSetType.values.firstWhere(
        (st) => st.name == json['setType'],
        orElse: () => RelicSetType.ironclad,
      ),
      bonusAttack: (json['bonusAttack'] as num?)?.toInt() ?? 0,
      bonusDefense: (json['bonusDefense'] as num?)?.toInt() ?? 0,
      bonusHp: (json['bonusHp'] as num?)?.toInt() ?? 0,
      bonusSpeed: (json['bonusSpeed'] as num?)?.toInt() ?? 0,
      bonusCritRate: (json['bonusCritRate'] as num?)?.toDouble() ?? 0.0,
      subStats: (json['subStats'] as List<dynamic>?)
              ?.map((e) => RelicSubStat.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      description: json['description'] as String? ?? '',
      equippedUnitId: json['equippedUnitId'] as String?,
      upgradeLevel: (json['upgradeLevel'] as num?)?.toInt() ?? 0,
      socketedJewel: jewelName == null
          ? null
          : RelicJewelType.values.where((j) => j.name == jewelName).firstOrNull,
      jewelTier: ((json['jewelTier'] as num?)?.toInt() ?? 1).clamp(1, 3),
      inscription: inscName == null
          ? null
          : RelicInscriptionType.values.where((i) => i.name == inscName).firstOrNull,
      inscriptionTier: ((json['inscriptionTier'] as num?)?.toInt() ?? 1).clamp(1, 3),
    );
  }
}

import 'dart:math';
import '../../core/combat_math.dart';
import '../../shared/models/unit_entity.dart';

enum SummonBannerType {
  ashenBloodline,
  consecratedSigil,
  cryptCovenant,
  commanderCovenant,
  voidCovenant,
}

class BannerConfig {
  final SummonBannerType type;
  final String title;
  final String subtitle;
  final String loreDescription;
  final String currencyName;
  final int singleCost;
  final int multiCost;
  final bool usesSigils;
  final double gen1Rate;
  final double gen2Rate;
  final double gen3Rate;
  final String bannerBadge;
  final String themeColorHex;

  const BannerConfig({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.loreDescription,
    required this.currencyName,
    required this.singleCost,
    required this.multiCost,
    required this.usesSigils,
    required this.gen1Rate,
    required this.gen2Rate,
    required this.gen3Rate,
    required this.bannerBadge,
    required this.themeColorHex,
  });
}

class SummonResult {
  final List<UnitEntity> summonedUnits;
  final int ichorSpent;
  final int sigilsSpent;
  final BannerConfig banner;

  const SummonResult({
    required this.summonedUnits,
    required this.ichorSpent,
    required this.sigilsSpent,
    required this.banner,
  });
}

class SummoningService {
  static final Map<SummonBannerType, BannerConfig> banners = {
    SummonBannerType.ashenBloodline: const BannerConfig(
      type: SummonBannerType.ashenBloodline,
      title: 'RETINUE VANGUARD RECRUITMENT',
      subtitle: 'Frontline & Ranged Warband Companions',
      loreDescription:
          'Spend Gold to recruit battle-ready Retinue Companions for your 3-unit squad. Pulling a companion you already own automatically Awakens (Stars-Up) them with permanent +18% HP/ATK & +15% DEF!',
      currencyName: 'Gold',
      singleCost: 400,
      multiCost: 3600, // 10 pulls for 3600 (10% discount)
      usesSigils: false,
      gen1Rate: 0.78,
      gen2Rate: 0.17,
      gen3Rate: 0.05,
      bannerBadge: 'GOLD RECRUITMENT',
      themeColorHex: '#E5A93C',
    ),
    SummonBannerType.consecratedSigil: const BannerConfig(
      type: SummonBannerType.consecratedSigil,
      title: 'ELITE SIGIL CONVOCATION',
      subtitle: 'Veteran & Pureblood Retinue Champions',
      loreDescription:
          'Spend Bloodline Sigils earned from Chapter clears and 3-Star masteries to recruit high-tier Retinue Champions. Duplicate pulls automatically Star-Up your existing companion!',
      currencyName: 'Bloodline Sigils',
      singleCost: 2,
      multiCost: 18, // 10 pulls for 18 sigils (10% discount)
      usesSigils: true,
      gen1Rate: 0.30,
      gen2Rate: 0.45,
      gen3Rate: 0.25,
      bannerBadge: 'ELITE SIGILS',
      themeColorHex: '#D4AF37',
    ),
    SummonBannerType.cryptCovenant: const BannerConfig(
      type: SummonBannerType.cryptCovenant,
      title: 'CATACOMB EXCAVATION',
      subtitle: 'Occult Vanguard & Ghoul Extraction',
      loreDescription:
          'Mine the ancient subterranean catacombs to unearth bone archers, spectral stalkers, and calcified blight spellweavers with heightened affinity.',
      currencyName: 'Gold',
      singleCost: 500,
      multiCost: 4500,
      usesSigils: false,
      gen1Rate: 0.75,
      gen2Rate: 0.20,
      gen3Rate: 0.05,
      bannerBadge: 'MINERAL SINUS',
      themeColorHex: '#9C27B0',
    ),
    SummonBannerType.commanderCovenant: const BannerConfig(
      type: SummonBannerType.commanderCovenant,
      title: 'PROGENITOR AWAKENING RITE',
      subtitle: 'Sovereign Faction Progenitor Calling',
      loreDescription:
          'Channel Bloodline Sigils into noble imperial relics to awaken high faction progenitors: Lord Vladislav, Lady Valeria, High Inquisitor Malakor, or Mother Morrigan.',
      currencyName: 'Bloodline Sigils',
      singleCost: 3,
      multiCost: 27,
      usesSigils: true,
      gen1Rate: 0.20,
      gen2Rate: 0.50,
      gen3Rate: 0.30,
      bannerBadge: 'PROGENITOR COVENANT',
      themeColorHex: '#FF1744',
    ),
    SummonBannerType.voidCovenant: const BannerConfig(
      type: SummonBannerType.voidCovenant,
      title: 'VOID INCURSION & RIFT GLASS',
      subtitle: 'Occult Runic Warp Transmutation',
      loreDescription:
          'Shatter resonant obsidian geodes infused with abyssal void energy. Summon rift guardians, phase assassins, gravity warlock masters, and commanders.',
      currencyName: 'Bloodline Sigils',
      singleCost: 2,
      multiCost: 18, // 10 pulls for 18 sigils (10% discount)
      usesSigils: true,
      gen1Rate: 0.45,
      gen2Rate: 0.40,
      gen3Rate: 0.15,
      bannerBadge: 'ABYSSAL RIFT',
      themeColorHex: '#E040FB',
    ),
  };

  static int reserveCapacityForHospiceTier(int hospiceTier) {
    if (hospiceTier >= 4) return 60;
    if (hospiceTier == 3) return 40;
    if (hospiceTier == 2) return 25;
    return 15;
  }

  static ({double gen1, double gen2, double gen3}) effectiveRatesForBanner(
    BannerConfig banner, {
    int hospiceTier = 1,
  }) {
    if (hospiceTier <= 1) {
      return (gen1: banner.gen1Rate, gen2: banner.gen2Rate, gen3: banner.gen3Rate);
    }
    final double g2 = banner.gen2Rate * 1.15;
    final double g3 = banner.gen3Rate * 1.15 + (hospiceTier >= 4 ? 0.05 : 0.0);
    final double g1 = (1.0 - g2 - g3).clamp(0.05, 1.0);
    final double total = g1 + g2 + g3;
    return (gen1: g1 / total, gen2: g2 / total, gen3: g3 / total);
  }

  /// Performs a single (1x) or multi (10x) summon based on count and selected banner.
  /// Deducts currency from totalIchor/bloodlineSigils and returns a SummonResult.
  static SummonResult performSummon({
    required SummonBannerType bannerType,
    required int count,
    required int currentIchor,
    required int currentSigils,
    bool guaranteeStarterVanguard = false,
    int hospiceTier = 1,
    Random? rng,
  }) {
    final banner = banners[bannerType]!;
    final bool isFreeStarterSingle = guaranteeStarterVanguard && count == 1;
    final cost = isFreeStarterSingle
        ? 0
        : (count >= 10
            ? (count ~/ 10) * banner.multiCost + (count % 10) * banner.singleCost
            : count * banner.singleCost);
    final random = rng ?? Random();

    if (banner.usesSigils) {
      if (currentSigils < cost) {
        throw StateError('Insufficient Bloodline Sigils: Required $cost, available $currentSigils');
      }
    } else {
      if (currentIchor < cost) {
        throw StateError('Insufficient Gold: Required $cost, available $currentIchor');
      }
    }

    final List<UnitEntity> summoned = [];
    for (int i = 0; i < count; i++) {
      if (guaranteeStarterVanguard && i == 0) {
        summoned.add(UnitEntity(
          id: 'summon_starter_footman_${DateTime.now().microsecondsSinceEpoch}',
          speciesId: 'iron_footman',
          name: 'Iron Footman',
          customAvatarAsset: 'assets/images/iron_footman_idle.png',
          generation: 1,
          rarity: UnitRarity.uncommon,
          archetype: Archetype.juggernaut,
          slot: FormationSlot.front2,
          level: 1,
          maxLevel: 10,
          currentHp: 900,
          maxHp: 900,
          attack: 115,
          defense: 150,
          speed: 95,
          nativeTraitId: 'iron_bastion',
          lineageAncestors: const [],
        ));
      } else {
        summoned.add(_rollSingleUnit(banner, random, i, hospiceTier: hospiceTier));
      }
    }

    // Hospice Gates Tier 3+: Guarantee at least one Gen 3 / 3-Star Veteran per 10x Convocation
    if (hospiceTier >= 3 && count >= 10 && !summoned.any((u) => u.generation >= 3)) {
      final guaranteed = _rollSingleUnit(
        banner,
        random,
        count,
        hospiceTier: hospiceTier,
        forcedGeneration: 3,
      );
      summoned[summoned.length - 1] = guaranteed.rarity.index < UnitRarity.rare.index
          ? guaranteed.copyWith(rarity: UnitRarity.rare)
          : guaranteed;
    }

    return SummonResult(
      summonedUnits: summoned,
      ichorSpent: banner.usesSigils ? 0 : cost,
      sigilsSpent: banner.usesSigils ? cost : 0,
      banner: banner,
    );
  }

  static UnitEntity _rollSingleUnit(
    BannerConfig banner,
    Random rng,
    int indexOffset, {
    int hospiceTier = 1,
    int? forcedGeneration,
  }) {
    final int generation;
    if (forcedGeneration != null) {
      generation = forcedGeneration;
    } else {
      final rates = effectiveRatesForBanner(banner, hospiceTier: hospiceTier);
      final roll = rng.nextDouble();
      if (roll < rates.gen3) {
        generation = 3;
      } else if (roll < rates.gen3 + rates.gen2) {
        generation = 2;
      } else {
        generation = 1;
      }
    }

    final archetypeIndex = rng.nextInt(6);
    final archetype = Archetype.values[archetypeIndex];
    final timestamp = DateTime.now().microsecondsSinceEpoch + indexOffset;

    UnitEntity unit;
    if (banner.type == SummonBannerType.commanderCovenant) {
      unit = _generateCommanderOrArchon(
        generation,
        archetype,
        timestamp,
        rng,
        commanderRate: hospiceTier >= 4 ? 0.75 : 0.60,
      );
    } else if (banner.type == SummonBannerType.voidCovenant) {
      unit = _generateVoidCultSpecialist(generation, archetype, timestamp, rng);
    } else if (banner.type == SummonBannerType.cryptCovenant) {
      unit = _generateCryptSpecialist(generation, archetype, timestamp, rng);
    } else {
      unit = _generateAshOrStandardThrall(generation, archetype, timestamp, rng);
    }

    // Hospice Gates Tier 4: Legendary Pilgrims chance on Gen 3 non-commander pulls
    if (hospiceTier >= 4 &&
        unit.generation >= 3 &&
        banner.type != SummonBannerType.commanderCovenant &&
        rng.nextDouble() < 0.25) {
      unit = unit.copyWith(rarity: UnitRarity.legendary);
    }
    return unit;
  }

  static UnitEntity _generateAshOrStandardThrall(
    int generation,
    Archetype archetype,
    int timestamp,
    Random rng,
  ) {
    final statMult = 1.0 + (generation - 1) * 0.35;
    final UnitRarity rolledRarity = generation >= 3
        ? UnitRarity.epic
        : (generation == 2 ? UnitRarity.rare : UnitRarity.uncommon);

    switch (archetype) {
      case Archetype.juggernaut:
        final int jugRoll = rng.nextInt(3);
        final bool rollGolem = jugRoll == 2;
        final bool rollButcher = jugRoll == 1 && generation >= 2;
        return UnitEntity(
          id: 'summon_jug_$timestamp',
          speciesId: rollGolem ? 'ossuary_golem' : (rollButcher ? 'flayed_butcher' : 'iron_footman'),
          name: rollGolem ? 'Ossuary Golem' : (rollButcher ? 'Flayed Butcher' : 'Iron Footman'),
          customAvatarAsset: rollGolem
              ? 'assets/images/ossuary_golem.png'
              : (rollButcher
                  ? 'assets/images/flayed_butcher.png'
                  : 'assets/images/iron_footman_idle.png'),
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.juggernaut,
          slot: FormationSlot.front1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: ((rollGolem ? 980 : (rollButcher ? 920 : 880)) * statMult).round(),
          maxHp: ((rollGolem ? 980 : (rollButcher ? 920 : 880)) * statMult).round(),
          attack: ((rollGolem ? 112 : (rollButcher ? 132 : 115)) * statMult).round(),
          defense: ((rollGolem ? 155 : (rollButcher ? 120 : 140)) * statMult).round(),
          speed: ((rollGolem ? 84 : 92) * statMult).round(),
          nativeTraitId: rollButcher ? 'rend_flesh' : 'iron_bastion',
          graftedTraitId: generation >= 3 ? 'shield_bash' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.assassin:
        final bool rollGhoul = generation >= 2 && rng.nextBool();
        return UnitEntity(
          id: 'summon_asn_$timestamp',
          speciesId: rollGhoul ? 'grave_ghoul' : 'grave_duelist',
          name: rollGhoul ? 'Grave Ghoul' : 'Grave Duelist',
          customAvatarAsset: rollGhoul
              ? 'assets/images/grave_ghoul_g1.png'
              : 'assets/images/grave_duelist.png',
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.assassin,
          slot: FormationSlot.front2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (660 * statMult).round(),
          maxHp: (660 * statMult).round(),
          attack: (152 * statMult).round(),
          defense: (72 * statMult).round(),
          speed: (126 * statMult).round(),
          critRate: 0.20 + (generation * 0.05),
          critDamage: 1.60,
          nativeTraitId: 'vicious_strike',
          graftedTraitId: generation >= 3 ? 'rend_flesh' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.marksman:
        return UnitEntity(
          id: 'summon_mrk_$timestamp',
          speciesId: 'iron_arbalest',
          name: 'Iron Arbalest',
          customAvatarAsset: 'assets/images/marksman_base.png',
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.marksman,
          slot: FormationSlot.back1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (590 * statMult).round(),
          maxHp: (590 * statMult).round(),
          attack: (165 * statMult).round(),
          defense: (68 * statMult).round(),
          speed: (110 * statMult).round(),
          critRate: 0.22,
          critDamage: 1.65,
          nativeTraitId: 'piercing_bolt',
          graftedTraitId: generation >= 3 ? 'keen_eye' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.skirmisher:
        final bool rollLancer = rng.nextBool();
        return UnitEntity(
          id: 'summon_skm_$timestamp',
          speciesId: rollLancer ? 'pyre_lancer' : 'feral_warhound',
          name: rollLancer ? 'Pyre Lancer' : 'Feral Warhound',
          customAvatarAsset: rollLancer
              ? 'assets/images/pyre_lancer.png'
              : 'assets/images/feral_warhound.png',
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.skirmisher,
          slot: FormationSlot.front3,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: ((rollLancer ? 660 : 640) * statMult).round(),
          maxHp: ((rollLancer ? 660 : 640) * statMult).round(),
          attack: ((rollLancer ? 156 : 144) * statMult).round(),
          defense: ((rollLancer ? 76 : 80) * statMult).round(),
          speed: ((rollLancer ? 132 : 128) * statMult).round(),
          nativeTraitId: rollLancer ? 'ember_strike' : 'pack_instinct',
          graftedTraitId: generation >= 3 ? 'rend_flesh' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.support:
        return UnitEntity(
          id: 'summon_sup_$timestamp',
          speciesId: 'sun_scorched_cleric',
          name: 'Sun-Scorched Cleric',
          customAvatarAsset: 'assets/images/sun_scorched_cleric.png',
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.support,
          slot: FormationSlot.back2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (730 * statMult).round(),
          maxHp: (730 * statMult).round(),
          attack: (118 * statMult).round(),
          defense: (92 * statMult).round(),
          speed: (104 * statMult).round(),
          nativeTraitId: 'sanctified_censer',
          graftedTraitId: generation >= 3 ? 'sanguine_mend' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.occultist:
        final bool rollApothecary = rng.nextBool();
        return UnitEntity(
          id: 'summon_occ_$timestamp',
          speciesId: rollApothecary ? 'plague_apothecary' : 'blood_initiate',
          name: rollApothecary ? 'Plague Apothecary' : 'Blood Initiate',
          customAvatarAsset: rollApothecary
              ? 'assets/images/plague_apothecary.png'
              : 'assets/images/blood_initiate.png',
          generation: generation,
          rarity: rolledRarity,
          archetype: Archetype.occultist,
          slot: FormationSlot.back2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: ((rollApothecary ? 650 : 610) * statMult).round(),
          maxHp: ((rollApothecary ? 650 : 610) * statMult).round(),
          attack: ((rollApothecary ? 148 : 158) * statMult).round(),
          defense: ((rollApothecary ? 78 : 70) * statMult).round(),
          speed: ((rollApothecary ? 106 : 98) * statMult).round(),
          nativeTraitId: rollApothecary ? 'miasma_conduit' : 'blight_curse',
          graftedTraitId: generation >= 3 ? 'shadow_bolt' : null,
          lineageAncestors: const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
    }
  }

  static UnitEntity _generateCommanderOrArchon(
    int generation,
    Archetype archetype,
    int timestamp,
    Random rng, {
    double commanderRate = 0.60,
  }) {
    // 60% base (75% at Hospice Tier 4) chance to pull one of the four legendary commanders directly
    final isCommanderPull = rng.nextDouble() < commanderRate;
    if (isCommanderPull) {
      final cmdRoll = rng.nextInt(4);
      final statMult = 1.0 + (generation - 1) * 0.40;
      switch (cmdRoll) {
        case 0:
          return UnitEntity(
            id: 'summon_cmd_vladislav_$timestamp',
            speciesId: 'commander_vladislav',
            name: generation >= 3 ? 'Paragon Lord Vladislav' : (generation == 2 ? 'Veteran Lord Vladislav' : 'Lord Vladislav'),
            generation: generation,
            rarity: UnitRarity.legendary,
            archetype: Archetype.assassin,
            slot: FormationSlot.front1,
            level: 1,
            maxLevel: 30 + (generation * 5),
            currentHp: (900 * statMult).round(),
            maxHp: (900 * statMult).round(),
            attack: (140 * statMult).round(),
            defense: (110 * statMult).round(),
            speed: (105 * statMult).round(),
            resist: 65,
            critRate: 0.20,
            critDamage: 1.60,
            nativeTraitId: 'vampiric_conduit',
            lineageAncestors: ['strigoi_lord'],
            plinthMaterial: PlinthMaterial.gold,
          );
        case 1:
          return UnitEntity(
            id: 'summon_cmd_valeria_$timestamp',
            speciesId: 'commander_valeria',
            name: generation >= 3 ? 'Paragon Lady Valeria' : (generation == 2 ? 'Veteran Lady Valeria' : 'Lady Valeria'),
            generation: generation,
            rarity: UnitRarity.legendary,
            archetype: Archetype.juggernaut,
            slot: FormationSlot.front1,
            level: 1,
            maxLevel: 30 + (generation * 5),
            currentHp: (950 * statMult).round(),
            maxHp: (950 * statMult).round(),
            attack: (130 * statMult).round(),
            defense: (135 * statMult).round(),
            speed: (100 * statMult).round(),
            resist: 70,
            critRate: 0.20,
            critDamage: 1.50,
            nativeTraitId: 'iron_fortitude',
            lineageAncestors: ['ironclad_matron'],
            plinthMaterial: PlinthMaterial.gold,
          );
        case 2:
          return UnitEntity(
            id: 'summon_cmd_malakor_$timestamp',
            speciesId: 'commander_malakor',
            name: generation >= 3 ? 'Paragon Inquisitor Malakor' : (generation == 2 ? 'Veteran Inquisitor Malakor' : 'High Inquisitor Malakor'),
            generation: generation,
            rarity: UnitRarity.legendary,
            archetype: Archetype.skirmisher,
            slot: FormationSlot.front2,
            level: 1,
            maxLevel: 30 + (generation * 5),
            currentHp: (880 * statMult).round(),
            maxHp: (880 * statMult).round(),
            attack: (150 * statMult).round(),
            defense: (110 * statMult).round(),
            speed: (115 * statMult).round(),
            resist: 60,
            critRate: 0.25,
            critDamage: 1.65,
            nativeTraitId: 'purifying_flame',
            lineageAncestors: ['calx_justiciar'],
            plinthMaterial: PlinthMaterial.gold,
          );
        case 3:
        default:
          return UnitEntity(
            id: 'summon_cmd_morrigan_$timestamp',
            speciesId: 'commander_morrigan',
            name: generation >= 3 ? 'Paragon Mother Morrigan' : (generation == 2 ? 'Veteran Mother Morrigan' : 'Mother Morrigan'),
            generation: generation,
            rarity: UnitRarity.legendary,
            archetype: Archetype.occultist,
            slot: FormationSlot.back2,
            level: 1,
            maxLevel: 30 + (generation * 5),
            currentHp: (780 * statMult).round(),
            maxHp: (780 * statMult).round(),
            attack: (165 * statMult).round(),
            defense: (90 * statMult).round(),
            speed: (105 * statMult).round(),
            resist: 75,
            critRate: 0.20,
            critDamage: 1.55,
            nativeTraitId: 'miasma_conduit',
            lineageAncestors: ['mire_matron'],
            plinthMaterial: PlinthMaterial.gold,
          );
      }
    }
    // Otherwise fallback to elite standard/crypt unit with Epic rarity
    final fallbackUnit = _generateAshOrStandardThrall(generation, archetype, timestamp, rng);
    return fallbackUnit.copyWith(rarity: UnitRarity.epic);
  }

  static UnitEntity _generateCryptSpecialist(
    int generation,
    Archetype archetype,
    int timestamp,
    Random rng,
  ) {
    final statMult = 1.0 + (generation - 1) * 0.35;
    final String genPrefix = generation == 1 ? 'Crypt' : (generation == 2 ? 'Awakened' : 'Ancient Sovereign');

    switch (archetype) {
      case Archetype.juggernaut:
        return UnitEntity(
          id: 'summon_crypt_jug_$timestamp',
          speciesId: 'rotting_husk',
          name: '$genPrefix Rotting Husk',
          generation: generation,
          archetype: Archetype.juggernaut,
          slot: FormationSlot.front1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (880 * statMult).round(),
          maxHp: (880 * statMult).round(),
          attack: (105 * statMult).round(),
          defense: (138 * statMult).round(),
          speed: (85 * statMult).round(),
          nativeTraitId: 'iron_bastion',
          graftedTraitId: generation >= 3 ? 'shield_bash' : null,
          lineageAncestors: generation > 1 ? ['grave_titan'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
          customAvatarAsset: 'assets/images/Crypt Stalkers/CRY-01-VAN-G1 Tombstone Sentinel.png',
        );
      case Archetype.assassin:
        return UnitEntity(
          id: 'summon_crypt_asn_$timestamp',
          speciesId: 'grave_ghoul',
          name: '$genPrefix Grave Ghoul',
          generation: generation,
          archetype: Archetype.assassin,
          slot: FormationSlot.front2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (620 * statMult).round(),
          maxHp: (620 * statMult).round(),
          attack: (152 * statMult).round(),
          defense: (68 * statMult).round(),
          speed: (124 * statMult).round(),
          nativeTraitId: 'rend_flesh',
          graftedTraitId: generation >= 3 ? 'death_mark' : null,
          lineageAncestors: generation > 1 ? ['strigoi_lord'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
          customAvatarAsset: 'assets/images/grave_ghoul_g1.png',
        );
      case Archetype.marksman:
        return UnitEntity(
          id: 'summon_crypt_mrk_$timestamp',
          speciesId: 'bone_archer',
          name: '$genPrefix Bone Archer',
          generation: generation,
          archetype: Archetype.marksman,
          slot: FormationSlot.back1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (560 * statMult).round(),
          maxHp: (560 * statMult).round(),
          attack: (160 * statMult).round(),
          defense: (62 * statMult).round(),
          speed: (112 * statMult).round(),
          nativeTraitId: 'piercing_arrow',
          graftedTraitId: generation >= 3 ? 'keen_eye' : null,
          lineageAncestors: generation > 1 ? ['wraith_sniper'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.skirmisher:
        return UnitEntity(
          id: 'summon_crypt_skm_$timestamp',
          speciesId: 'blood_bat',
          name: '$genPrefix Vampiric Skirmisher',
          generation: generation,
          archetype: Archetype.skirmisher,
          slot: FormationSlot.front3,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (600 * statMult).round(),
          maxHp: (600 * statMult).round(),
          attack: (142 * statMult).round(),
          defense: (75 * statMult).round(),
          speed: (128 * statMult).round(),
          nativeTraitId: 'screech',
          graftedTraitId: generation >= 3 ? 'dive_bomb' : null,
          lineageAncestors: generation > 1 ? ['strigoi_lord'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
        );
      case Archetype.support:
        return UnitEntity(
          id: 'summon_crypt_sup_$timestamp',
          speciesId: 'blood_alchemist',
          name: '$genPrefix Blood Alchemist',
          generation: generation,
          archetype: Archetype.support,
          slot: FormationSlot.back2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (670 * statMult).round(),
          maxHp: (670 * statMult).round(),
          attack: (118 * statMult).round(),
          defense: (85 * statMult).round(),
          speed: (100 * statMult).round(),
          nativeTraitId: 'toxic_infusion',
          graftedTraitId: generation >= 3 ? 'sanguine_mend' : null,
          lineageAncestors: generation > 1 ? ['sanguine_priestess'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
          customAvatarAsset: 'assets/images/blood_initiate.png',
        );
      case Archetype.occultist:
        return UnitEntity(
          id: 'summon_crypt_occ_$timestamp',
          speciesId: 'blight_necromancer',
          name: '$genPrefix Blight Necromancer',
          generation: generation,
          archetype: Archetype.occultist,
          slot: FormationSlot.back1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (610 * statMult).round(),
          maxHp: (610 * statMult).round(),
          attack: (158 * statMult).round(),
          defense: (72 * statMult).round(),
          speed: (95 * statMult).round(),
          nativeTraitId: 'blight_curse',
          graftedTraitId: generation >= 3 ? 'shadow_bolt' : null,
          lineageAncestors: generation > 1 ? ['lich_dominus'] : const [],
          plinthMaterial: generation >= 3 ? PlinthMaterial.gold : (generation == 2 ? PlinthMaterial.obsidian : PlinthMaterial.iron),
          customAvatarAsset: 'assets/images/Crypt Stalkers/CRY-04-MAG-G1 Blood Scribe.png',
        );
    }
  }

  static UnitEntity _generateVoidCultSpecialist(
    int generation,
    Archetype archetype,
    int timestamp,
    Random rng,
  ) {
    final statMult = 1.0 + (generation - 1) * 0.35;
    final String genPrefix = generation == 1 ? 'Initiate' : (generation == 2 ? 'Rift-Touched' : 'Obsidian Archon');

    switch (archetype) {
      case Archetype.juggernaut:
        return UnitEntity(
          id: 'summon_void_jug_$timestamp',
          speciesId: generation >= 3 ? 'obsidian_sentinel' : 'void_bound_thrall',
          name: '$genPrefix Void Sentinel',
          generation: generation,
          archetype: Archetype.juggernaut,
          slot: FormationSlot.front1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (920 * statMult).round(),
          maxHp: (920 * statMult).round(),
          attack: (110 * statMult).round(),
          defense: (145 * statMult).round(),
          speed: (88 * statMult).round(),
          nativeTraitId: 'rift_plating',
          graftedTraitId: generation >= 3 ? 'iron_bastion' : null,
          lineageAncestors: generation > 1 ? ['void_bound_thrall'] : const [],
          plinthMaterial: PlinthMaterial.obsidian,
        );
      case Archetype.assassin:
      case Archetype.skirmisher:
        return UnitEntity(
          id: 'summon_void_asn_$timestamp',
          speciesId: generation >= 3 ? 'void_ripper' : 'shadow_flayer',
          name: '$genPrefix Void Ripper',
          generation: generation,
          archetype: Archetype.assassin,
          slot: FormationSlot.front2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (680 * statMult).round(),
          maxHp: (680 * statMult).round(),
          attack: (155 * statMult).round(),
          defense: (70 * statMult).round(),
          speed: (130 * statMult).round(),
          critRate: 0.25 + (generation * 0.04),
          critDamage: 1.65,
          nativeTraitId: 'phase_shadow_rend',
          graftedTraitId: generation >= 3 ? 'rend_flesh' : null,
          lineageAncestors: generation > 1 ? ['shadow_flayer'] : const [],
          plinthMaterial: PlinthMaterial.obsidian,
        );
      case Archetype.marksman:
        return UnitEntity(
          id: 'summon_void_mrk_$timestamp',
          speciesId: generation >= 3 ? 'void_ray_stalker' : 'acolyte_slinger',
          name: '$genPrefix Void Ray Stalker',
          generation: generation,
          archetype: Archetype.marksman,
          slot: FormationSlot.back1,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (590 * statMult).round(),
          maxHp: (590 * statMult).round(),
          attack: (170 * statMult).round(),
          defense: (60 * statMult).round(),
          speed: (112 * statMult).round(),
          critRate: 0.22,
          critDamage: 1.65,
          nativeTraitId: 'void_beam_charge',
          graftedTraitId: generation >= 3 ? 'keen_eye' : null,
          lineageAncestors: generation > 1 ? ['acolyte_slinger'] : const [],
          plinthMaterial: PlinthMaterial.obsidian,
        );
      case Archetype.occultist:
        return UnitEntity(
          id: 'summon_void_occ_$timestamp',
          speciesId: generation >= 3 ? 'blight_arch_warlock' : 'cultist_apprentice',
          name: '$genPrefix Void Arch-Warlock',
          generation: generation,
          archetype: Archetype.occultist,
          slot: FormationSlot.back2,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (570 * statMult).round(),
          maxHp: (570 * statMult).round(),
          attack: (165 * statMult).round(),
          defense: (65 * statMult).round(),
          speed: (95 * statMult).round(),
          nativeTraitId: 'singularity_pull',
          graftedTraitId: generation >= 3 ? 'shadow_bolt' : null,
          lineageAncestors: generation > 1 ? ['cultist_apprentice'] : const [],
          plinthMaterial: PlinthMaterial.obsidian,
        );
      case Archetype.support:
        return UnitEntity(
          id: 'summon_void_sup_$timestamp',
          speciesId: generation >= 3 ? 'herald_dark_gate' : 'chanter_void',
          name: '$genPrefix Dark Gate Herald',
          generation: generation,
          archetype: Archetype.support,
          slot: FormationSlot.front3,
          level: 1,
          maxLevel: 10 * generation,
          currentHp: (740 * statMult).round(),
          maxHp: (740 * statMult).round(),
          attack: (115 * statMult).round(),
          defense: (88 * statMult).round(),
          speed: (104 * statMult).round(),
          nativeTraitId: 'dimensional_rift_surge',
          graftedTraitId: generation >= 3 ? 'sanguine_mend' : null,
          lineageAncestors: generation > 1 ? ['chanter_void'] : const [],
          plinthMaterial: PlinthMaterial.obsidian,
        );
    }
  }
}

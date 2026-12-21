import 'dart:math';
import 'package:flutter/material.dart';
import '../../generals/general_command_service.dart';

enum CrucibleSkillDiscipline {
  ash,
  iron,
  sanguine,
  mire,
}

enum CrucibleSkillBranch {
  wrath,      // Attack / Single-Target Execution (Crimson & Embers)
  bastion,    // Defense / Protection (Iron & Stone)
  resonance,  // Sanguine / Single-Target Drain, Bleed Rupture & Retinue Tempo
  miasma,     // Blood Alchemist AoE / Plague Novas, Blood Vortex & Column Contagion
  vitae,      // Healing / Restoration (Emerald & Life Vitae)
  calamity,   // AoE / Area Cleaves & Novas (Amber & Volcanic Storms)
  apex,       // Crown Finishers (White-Gold Overdrive)
}

enum SculptorClassArchetype {
  forgeBerserker, // Paths: Wrath (Armor Shred) & Calamity (AoE / Vortex) + Apex
  ironcladWarden, // Paths: Bastion (Armor / Stuns) & Vitae (Squad Healing) + Apex
  bloodAlchemist, // Paths: Resonance (Sanguine Drain/Rupture) & Miasma (Plague/Blood AoE) + Apex
}

enum SculptorGender {
  male,
  female,
}

class CrucibleSkillNode {
  final String id;
  final String name;
  final CrucibleSkillDiscipline discipline;
  final CrucibleSkillBranch branch;
  final int tier; // 1 = Starter, 2 = Core Specialization, 3 = Heavy Devastation, 4 = Apex Finisher
  final int requiredBranchPoints; // Points required in this branch (0 for T1, 1 for T2, 2 for T3, 3 for Apex)
  final Map<CrucibleSkillBranch, int> requiredCrossBranchPoints; // Optional hybrid multi-branch SP gates
  final String? prerequisiteSkillId; // Specific preceding skill required to be at least Rank 1 (T2) or Rank 2 (T3+)
  final String? exclusiveGroupId; // Mutual-exclusion fork group; leveling one locks others in the same group
  final int defaultSlot; // 1 to 5
  final int cinderCost;
  final IconData icon;
  final String? iconAsset;
  final Color primaryColor;
  final Color borderColor;
  final String actionType;
  final String summary;
  final List<String> rankDescriptions;
  final double baseMultiplier;
  final int maxRank;
  final double cooldownSeconds;
  final bool isPassive;

  int rank; // Current rank (1..maxRank = unlocked/upgraded)

  CrucibleSkillNode({
    required this.id,
    required this.name,
    required this.discipline,
    this.branch = CrucibleSkillBranch.wrath,
    this.tier = 1,
    this.requiredBranchPoints = 0,
    this.requiredCrossBranchPoints = const {},
    this.prerequisiteSkillId,
    this.exclusiveGroupId,
    required this.defaultSlot,
    required this.cinderCost,
    required this.icon,
    this.iconAsset,
    required this.primaryColor,
    required this.borderColor,
    required this.actionType,
    required this.summary,
    required this.rankDescriptions,
    required this.baseMultiplier,
    this.maxRank = 3,
    this.rank = 1,
    this.cooldownSeconds = 6.0,
    this.isPassive = false,
  });

  bool get isUnlocked => rank > 0;
  bool get canUpgrade => rank < maxRank;

  double get effectiveMultiplier {
    if (rank <= 1) return baseMultiplier;
    if (rank == 2) return baseMultiplier * 1.25;
    return baseMultiplier * 1.50; // Rank 3
  }

  double get effectiveCooldownSeconds {
    if (rank <= 1) return cooldownSeconds;
    if (rank == 2) return (cooldownSeconds * 0.90); // 10% CDR
    return (cooldownSeconds * 0.80); // 20% CDR at Rank 3
  }

  String get currentRankDescription {
    final idx = (rank - 1).clamp(0, rankDescriptions.length - 1);
    return rankDescriptions[idx];
  }
}

class CrucibleSkillTreeState {
  final Map<String, CrucibleSkillNode> allSkills = {};
  final List<String> equippedSkillIds = List.filled(5, '');
  static const int maxSculptorLevel = 30;
  static const int statPointsPerLevel = 3;
  int availableSkillPoints = 0;
  int sculptorLevel = 1;
  int sculptorXp = 0;
  int castleCrucibleTier = 1;
  int statVitality = 0; // +35 Max HP per point
  int statMight = 0;    // +8 ATK per point
  int statBulwark = 0;  // +6 DEF per point
  int statAgility = 0;  // +3 SPD & +1% Crit Rate per point
  SculptorClassArchetype activeClass = SculptorClassArchetype.forgeBerserker;
  SculptorGender activeGender = SculptorGender.male;

  static String heroKeyFor(SculptorClassArchetype cls, SculptorGender gender) {
    final String clsPrefix;
    switch (cls) {
      case SculptorClassArchetype.forgeBerserker:
        clsPrefix = 'forge_berserker';
        break;
      case SculptorClassArchetype.ironcladWarden:
        clsPrefix = 'ironclad_warden';
        break;
      case SculptorClassArchetype.bloodAlchemist:
        clsPrefix = 'blood_alchemist';
        break;
    }
    final String genderSuffix = gender == SculptorGender.female ? 'female' : 'male';
    return '${clsPrefix}_$genderSuffix';
  }

  static String portraitAssetFor(SculptorClassArchetype cls, SculptorGender gender) =>
      'assets/images/sculptors/${heroKeyFor(cls, gender)}.png';

  String get activeHeroKey => heroKeyFor(activeClass, activeGender);
  String get activePortraitAsset => portraitAssetFor(activeClass, activeGender);
  String get activeIdleSheet => 'assets/animations/sculptors/${activeHeroKey}_idle_sheet.png';
  String get activeAttackSheet => 'assets/animations/sculptors/${activeHeroKey}_attack_sheet.png';
  String get activeSkillSheet => 'assets/animations/sculptors/${activeHeroKey}_skill_sheet.png';
  String get activeBuffSheet {
    if (activeHeroKey == 'forge_berserker_male') {
      return 'assets/animations/sculptors/forge_berserker_male_buff_sheet.png';
    }
    if (activeHeroKey == 'ironclad_warden_male') {
      return 'assets/animations/sculptors/ironclad_warden_male_buff_sheet.png';
    }
    if (activeHeroKey == 'blood_alchemist_male') {
      return 'assets/animations/sculptors/blood_alchemist_male_buff_sheet.png';
    }
    return activeSkillSheet;
  }

  String get activeClassDisplayName {
    switch (activeClass) {
      case SculptorClassArchetype.forgeBerserker:
        return 'FORGE BERSERKER';
      case SculptorClassArchetype.ironcladWarden:
        return 'IRONCLAD WARDEN';
      case SculptorClassArchetype.bloodAlchemist:
        return 'BLOOD ALCHEMIST';
    }
  }

  Color get activeClassPrimaryColor {
    switch (activeClass) {
      case SculptorClassArchetype.forgeBerserker:
        return const Color(0xFFFF6D00);
      case SculptorClassArchetype.ironcladWarden:
        return const Color(0xFF00E5FF);
      case SculptorClassArchetype.bloodAlchemist:
        return const Color(0xFFFF1744);
    }
  }

  String get activeAutoStrikeName {
    switch (activeClass) {
      case SculptorClassArchetype.forgeBerserker:
        return 'Cinder Strike';
      case SculptorClassArchetype.ironcladWarden:
        return 'Bastion Strike';
      case SculptorClassArchetype.bloodAlchemist:
        return 'Sanguine Bolt';
    }
  }

  static const List<String> allSculptorSheets = [
    'assets/animations/sculptors/forge_berserker_male_idle_sheet.png',
    'assets/animations/sculptors/forge_berserker_male_attack_sheet.png',
    'assets/animations/sculptors/forge_berserker_male_skill_sheet.png',
    'assets/animations/sculptors/forge_berserker_male_buff_sheet.png',
    'assets/animations/sculptors/forge_berserker_female_idle_sheet.png',
    'assets/animations/sculptors/forge_berserker_female_attack_sheet.png',
    'assets/animations/sculptors/forge_berserker_female_skill_sheet.png',
    'assets/animations/sculptors/ironclad_warden_male_idle_sheet.png',
    'assets/animations/sculptors/ironclad_warden_male_attack_sheet.png',
    'assets/animations/sculptors/ironclad_warden_male_skill_sheet.png',
    'assets/animations/sculptors/ironclad_warden_male_buff_sheet.png',
    'assets/animations/sculptors/ironclad_warden_female_idle_sheet.png',
    'assets/animations/sculptors/ironclad_warden_female_attack_sheet.png',
    'assets/animations/sculptors/ironclad_warden_female_skill_sheet.png',
    'assets/animations/sculptors/blood_alchemist_male_idle_sheet.png',
    'assets/animations/sculptors/blood_alchemist_male_attack_sheet.png',
    'assets/animations/sculptors/blood_alchemist_male_skill_sheet.png',
    'assets/animations/sculptors/blood_alchemist_male_buff_sheet.png',
    'assets/animations/sculptors/blood_alchemist_female_idle_sheet.png',
    'assets/animations/sculptors/blood_alchemist_female_attack_sheet.png',
    'assets/animations/sculptors/blood_alchemist_female_skill_sheet.png',
  ];

  /// Convex Wartune/Raid-style XP curve:
  /// Lv.1->2 = 250 XP (Stage 1-1 instant unlock), Lv.2->3 = 858 XP, Lv.3->4 = 1,767 XP (~end of Ch.1),
  /// scaling smoothly up to Max Lv. 30 across Chapters 1-10 & Bloodbound/Lunacy tiers.
  int get xpToNextLevel {
    if (sculptorLevel >= maxSculptorLevel) return 0;
    if (sculptorLevel <= 1) return 250;
    return (420 * pow(sculptorLevel, 1.95)).round();
  }

  double get sculptorHpMultiplier => 1.0 + (sculptorLevel - 1) * 0.06;
  double get sculptorAtkMultiplier => 1.0 + (sculptorLevel - 1) * 0.05;
  double get sculptorDefMultiplier => 1.0 + (sculptorLevel - 1) * 0.05;

  /// Awards Sculptor XP and converts level-ups into +1★ Skill Point each (capped at Lv. 30).
  int addSculptorXp(int amount) {
    if (amount <= 0 || sculptorLevel >= maxSculptorLevel) return 0;
    sculptorXp += amount;
    int levelsGained = 0;
    while (sculptorLevel < maxSculptorLevel && sculptorXp >= xpToNextLevel) {
      sculptorXp -= xpToNextLevel;
      sculptorLevel++;
      availableSkillPoints++;
      levelsGained++;
    }
    if (sculptorLevel >= maxSculptorLevel) {
      sculptorXp = 0;
    }
    return levelsGained;
  }

  /// Ensures the skill tree's Sculptor level and Skill Points never lag behind
  /// The Ash Sculptor's brigade UnitEntity level (e.g. from battle XP or +100 XP training).
  /// Awards +1★ Skill Point for each level synced.
  int syncSculptorLevelWithUnit(int unitLevel) {
    final int targetLevel = unitLevel.clamp(1, maxSculptorLevel);
    if (targetLevel <= sculptorLevel) return 0;
    final int levelsGained = targetLevel - sculptorLevel;
    sculptorLevel = targetLevel;
    availableSkillPoints += levelsGained;
    if (sculptorLevel >= maxSculptorLevel) {
      sculptorXp = 0;
    }
    return levelsGained;
  }

  List<CrucibleSkillBranch> get visibleBranchesForActiveClass {
    switch (activeClass) {
      case SculptorClassArchetype.forgeBerserker:
        return [CrucibleSkillBranch.wrath, CrucibleSkillBranch.calamity, CrucibleSkillBranch.apex];
      case SculptorClassArchetype.ironcladWarden:
        return [CrucibleSkillBranch.bastion, CrucibleSkillBranch.vitae, CrucibleSkillBranch.apex];
      case SculptorClassArchetype.bloodAlchemist:
        return [CrucibleSkillBranch.resonance, CrucibleSkillBranch.miasma, CrucibleSkillBranch.apex];
    }
  }

  CrucibleSkillTreeState() {
    _initializeAllSkills();
    configureStartingDiscipline(CrucibleSkillBranch.wrath, startWithBasics: true);
  }

  void _initializeAllSkills() {
    // ==========================================
    // 1. ASH & PYRE DISCIPLINE (Malakor / Forge)
    // ==========================================
    allSkills['ash_cleave'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'ash_cleave',
      branch: CrucibleSkillBranch.wrath,
      name: 'Forge Cleave',
      discipline: CrucibleSkillDiscipline.ash,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 3.5,
      icon: Icons.sports_mma,
      iconAsset: 'assets/images/icons/skills/icon_skill_forge_cleave.png',
      primaryColor: const Color(0xFFB3261E),
      borderColor: const Color(0xFFFF8A80),
      actionType: 'forge_cleave',
      summary: 'Main cinder generator consuming 0 Cinders. Generates +18 Cinders, inflicts Bleed, and restores 6% Max HP on hit.',
      baseMultiplier: 1.40,
      rankDescriptions: [
        'Rank 1: 140% ATK cleave + 1 Bleed stack + 6% Max HP self-heal. Generates +18 Cinders (3.5s CD).',
        'Rank 2: 175% ATK cleave + 2 Bleeds + 6% Max HP self-heal + 10% armor pierce. Generates +22 Cinders (3.2s CD).',
        'Rank 3: 210% ATK cleave + 3 Bleeds + 6% Max HP self-heal + row splash. Generates +26 Cinders (2.8s CD).',
      ],
    );

    allSkills['ash_brand'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'ash_cleave',
      id: 'ash_brand',
      name: 'Sundering Brand',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.wrath,
      defaultSlot: 2,
      cinderCost: 30,
      cooldownSeconds: 6.0,
      icon: Icons.local_fire_department,
      iconAsset: 'assets/images/icons/skills/icon_skill_sundering_brand.png',
      primaryColor: const Color(0xFFC2185B),
      borderColor: const Color(0xFFFF4081),
      actionType: 'sundering_brand',
      summary: 'SINGLE-TARGET SPECIALIZATION: Molten brand that shatters armor and triggers a free Retinue Follow-Up Strike.',
      baseMultiplier: 1.75,
      rankDescriptions: [
        'Rank 1: 175% ATK DMG, shatters 50% Armor, triggers Retinue Follow-Up Strike (companion hits for 85% ATK).',
        'Rank 2: 215% ATK DMG, shatters 65% Armor + inflicts 3s Vulnerable.',
        'Rank 3: 260% ATK DMG, completely breaks Armor (100% shred) + triggers double Retinue Follow-Up.',
      ],
    );

    allSkills['ash_bastion'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'iron_slam',
      id: 'ash_bastion',
      branch: CrucibleSkillBranch.bastion,
      name: 'Obsidian Bastion',
      discipline: CrucibleSkillDiscipline.ash,
      defaultSlot: 3,
      cinderCost: 25,
      cooldownSeconds: 9.0,
      icon: Icons.shield,
      iconAsset: 'assets/images/icons/skills/icon_skill_cinder_bulwark.png',
      primaryColor: const Color(0xFF00695C),
      borderColor: const Color(0xFF00BFA5),
      actionType: 'obsidian_bastion',
      summary: 'Projects defensive volcanic basalt Aegis barriers across commander and retinue.',
      baseMultiplier: 0.25, // Shield % max HP
      rankDescriptions: [
        'Rank 1: 25% Max HP Aegis barrier to Sculptor, 65% of that to companions.',
        'Rank 2: 35% Max HP Aegis barrier + reflects 15% physical damage.',
        'Rank 3: 45% Max HP Aegis barrier + grants +20 Armor to all allies.',
      ],
    );

    allSkills['ash_whirlwind'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'ash_whirlwind',
      name: 'Ember Whirlwind',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      defaultSlot: 4,
      cinderCost: 45,
      cooldownSeconds: 12.0,
      icon: Icons.cyclone,
      iconAsset: 'assets/images/icons/skills/icon_skill_ember_whirlwind.png',
      primaryColor: const Color(0xFFE65100),
      borderColor: const Color(0xFFFFAB40),
      actionType: 'ember_whirlwind',
      summary: 'Sweeping vortex of white-hot slag striking all front and midline enemies.',
      baseMultiplier: 2.10,
      rankDescriptions: [
        'Rank 1: 210% AoE Cleave across frontline + 2 Burn stacks.',
        'Rank 2: 260% AoE Cleave + 3 Burns + shreds 25 Armor from all targets.',
        'Rank 3: 315% AoE Cleave + 4 Burns + staggers all targets by -1,500 AP.',
      ],
    );

    allSkills['calamity_fire_barrage'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 0,
      prerequisiteSkillId: 'passive_calamity_cinders',
      id: 'calamity_fire_barrage',
      name: 'Cinder Fire Barrage',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      defaultSlot: 2,
      cinderCost: 35,
      cooldownSeconds: 9.0,
      icon: Icons.local_fire_department,
      iconAsset: 'assets/images/icons/skills/icon_skill_cinder_barrage.png',
      primaryColor: const Color(0xFFFF5722),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'fire_barrage',
      summary: 'AOE SPECIALIZATION: Calls down a blazing meteor barrage across ALL enemies, inflicting heavy Magic AoE damage and Burn.',
      baseMultiplier: 1.55,
      rankDescriptions: [
        'Rank 1: 155% Magic AoE Fire Barrage across all enemies + 3.0s Burn (35🔥 • 9.0s CD).',
        'Rank 2: 195% Magic AoE Fire Barrage + 4.0s Burn + melts 15% Armor.',
        'Rank 3: 240% Magic AoE Fire Barrage + 5.0s Burn + melts 25% Armor.',
      ],
    );

    allSkills['ash_pyre'] = CrucibleSkillNode(
      tier: 4,
      requiredBranchPoints: 3,
      id: 'ash_pyre',
      branch: CrucibleSkillBranch.apex,
      exclusiveGroupId: 'apex_crown_choice',
      name: 'Cataclysmic Pyre',
      discipline: CrucibleSkillDiscipline.ash,
      defaultSlot: 5,
      cinderCost: 80,
      cooldownSeconds: 20.0,
      icon: Icons.bolt,
      iconAsset: 'assets/images/icons/skills/icon_skill_ash_pyre.png',
      primaryColor: const Color(0xFFFF6D00),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'cataclysmic_pyre',
      summary: 'APEX FINISHER: Screen-shattering fire nova across all enemy ranks with Perfect Forge timing.',
      baseMultiplier: 2.50,
      rankDescriptions: [
        'Rank 1: 250% (350% Perfect Forge Crit) Fire Nova across all foes + 3s Burn.',
        'Rank 2: 300% (420% Perfect Forge Crit) Fire Nova + ignites all active bleeds.',
        'Rank 3: 360% (500% Perfect Forge Crit) Cataclysmic Overdrive Nova + ignores 50% Armor.',
      ],
    );

    // ==========================================
    // 2. IRON & BASTION DISCIPLINE (Valeria / Dawn)
    // ==========================================
    allSkills['iron_slam'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'iron_slam',
      name: 'Cold Iron Slam',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 3.5,
      icon: Icons.shield,
      iconAsset: 'assets/images/icons/skills/icon_skill_iron_bastion.png',
      primaryColor: const Color(0xFF5D4037),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'cold_iron_slam',
      summary: 'Tower shield slam consuming 0 Cinders. Generates +18 Cinders, shreds armor, staggers turn order, and grants +35 Aegis & 4% Max HP sustain.',
      baseMultiplier: 1.30,
      rankDescriptions: [
        'Rank 1: 130% ATK DMG, shreds 20 Armor, -1,500 AP stagger, +35 Aegis Shield & 4% Max HP heal. Generates +6 Cinders.',
        'Rank 2: 165% ATK DMG, shreds 35 Armor, -2,500 AP stagger, +35 Aegis Shield & 4% Max HP heal. Generates +8 Cinders.',
        'Rank 3: 200% ATK DMG, shreds 50 Armor, stuns target for 1 turn, +35 Aegis Shield & 4% Max HP heal. Generates +10 Cinders.',
      ],
    );

    allSkills['iron_judgment'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'iron_slam',
      exclusiveGroupId: 'warden_t2_style',
      id: 'iron_judgment',
      name: 'Sundering Judgment',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      defaultSlot: 2,
      cinderCost: 30,
      cooldownSeconds: 6.0,
      icon: Icons.wb_sunny,
      iconAsset: 'assets/images/icons/skills/icon_skill_iron_judgment.png',
      primaryColor: const Color(0xFFF57F17),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'sundering_judgment',
      summary: 'SINGLE-TARGET SPECIALIZATION: Radiant hammer strike that breaks armor and exposes vulnerabilities.',
      baseMultiplier: 1.80,
      rankDescriptions: [
        'Rank 1: 180% Holy DMG, shreds 30% Armor, inflicts 3s Vulnerable.',
        'Rank 2: 225% Holy DMG, shreds 45% Armor, 5s Vulnerable + blinds target.',
        'Rank 3: 275% Holy DMG, shreds 60% Armor + bounces holy shockwave to adjacent column.',
      ],
    );

    allSkills['iron_shockwave'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'iron_slam',
      exclusiveGroupId: 'warden_t2_style',
      id: 'iron_shockwave',
      name: 'Rampart Shockwave',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      defaultSlot: 2,
      cinderCost: 25,
      cooldownSeconds: 6.0,
      icon: Icons.waves,
      iconAsset: 'assets/images/icons/skills/icon_skill_rampart_shockwave.png',
      primaryColor: const Color(0xFF00838F),
      borderColor: const Color(0xFF80DEEA),
      actionType: 'rampart_shockwave',
      summary: 'AOE SPECIALIZATION: Slams tower shield into the earth, unleashing an AoE shockwave across all frontline enemies + Aegis.',
      baseMultiplier: 1.55,
      rankDescriptions: [
        'Rank 1: 155% ATK AoE across frontline enemies, shreds 25 Armor, +25 Aegis Shield.',
        'Rank 2: 185% ATK AoE across frontline enemies, shreds 35 Armor, +35 Aegis Shield.',
        'Rank 3: 215% ATK AoE across all enemies, shreds 45 Armor, +45 Aegis Shield.',
      ],
    );

    allSkills['iron_bulwark'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'passive_bastion_armor',
      id: 'iron_bulwark',
      name: 'Iron Bulwark',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      exclusiveGroupId: 'warden_mastery_fork',
      defaultSlot: 3,
      cinderCost: 25,
      cooldownSeconds: 9.0,
      icon: Icons.security,
      iconAsset: 'assets/images/icons/skills/icon_skill_granite_fortress.png',
      primaryColor: const Color(0xFF37474F),
      borderColor: const Color(0xFF81D4FA),
      actionType: 'iron_bulwark',
      summary: 'Reinforces squad armor and purges harmful afflictions.',
      baseMultiplier: 35.0, // Flat Armor boost
      rankDescriptions: [
        'Rank 1: +35 Armor to squad + cleanses all debuffs.',
        'Rank 2: +50 Armor to squad + cleanses debuffs + 15% damage reduction.',
        'Rank 3: +70 Armor to squad + grants 1 turn of debuff immunity.',
      ],
    );

    allSkills['iron_retribution'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'passive_bastion_aegis',
      id: 'iron_retribution',
      name: 'Dawn Retribution',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      defaultSlot: 4,
      cinderCost: 45,
      cooldownSeconds: 12.0,
      icon: Icons.gavel,
      iconAsset: 'assets/images/icons/skills/icon_skill_rampart_shockwave.png',
      primaryColor: const Color(0xFFFF8F00),
      borderColor: const Color(0xFFFFE082),
      actionType: 'dawn_retribution',
      summary: 'Crushing righteous hammer slam that staggers enemy ranks and enters Counter stance.',
      baseMultiplier: 2.20,
      rankDescriptions: [
        'Rank 1: 220% Holy Strike + staggers all targets by -2,500 AP + counter-reflect stance.',
        'Rank 2: 275% Holy Strike + -3,500 AP stagger + reflects 30% incoming DMG for 4s.',
        'Rank 3: 330% Holy Strike + completely resets target enemy action gauge to 0.',
      ],
    );

    allSkills['iron_wrath'] = CrucibleSkillNode(
      tier: 4,
      requiredBranchPoints: 3,
      id: 'iron_wrath',
      name: 'Wrath of Dawnbound',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.apex,
      exclusiveGroupId: 'apex_crown_choice',
      defaultSlot: 5,
      cinderCost: 80,
      cooldownSeconds: 20.0,
      icon: Icons.flash_on,
      iconAsset: 'assets/images/icons/skills/icon_skill_wrath_dawnbound.png',
      primaryColor: const Color(0xFFFFB300),
      borderColor: const Color(0xFFFFF176),
      actionType: 'wrath_of_the_dawnbound',
      summary: 'APEX FINISHER: Blinding holy tempest annihilating enemy ranks with righteous fury.',
      baseMultiplier: 2.80,
      rankDescriptions: [
        'Rank 1: 280% (380% Perfect Forge Crit) Radiant Nova across all foes.',
        'Rank 2: 340% (460% Perfect Forge Crit) Radiant Nova + blinds all foes for 4s.',
        'Rank 3: 410% (550% Perfect Forge Crit) Dawnbound Apotheosis + fully heals player frontline.',
      ],
    );

    // ==========================================
    // 3. SANGUINE & FLESH DISCIPLINE (Vladislav)
    // ==========================================
    allSkills['sanguine_rend'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'sanguine_rend',
      branch: CrucibleSkillBranch.resonance,
      name: 'Siphon Rend',
      discipline: CrucibleSkillDiscipline.sanguine,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 3.5,
      icon: Icons.bloodtype,
      iconAsset: 'assets/images/icons/skills/icon_skill_siphon_rend.png',
      primaryColor: const Color(0xFF880E4F),
      borderColor: const Color(0xFFFF5252),
      actionType: 'siphon_rend',
      summary: 'Serrated strike consuming 0 Cinders. Main cinder generator (+18 Cinders) and leeches vital essence to restore HP.',
      baseMultiplier: 1.35,
      rankDescriptions: [
        'Rank 1: 135% ATK DMG, leeches 40% DMG as HP. Generates +6 Cinders.',
        'Rank 2: 170% ATK DMG, leeches 60% DMG + heals lowest ally. Generates +8 Cinders.',
        'Rank 3: 210% ATK DMG, leeches 85% DMG + grants +15% lifesteal. Generates +10 Cinders.',
      ],
    );

    allSkills['sanguine_brand'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'sanguine_rend',
      exclusiveGroupId: 'alchemist_t2_style',
      id: 'sanguine_brand',
      name: 'Crimson Brand',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.resonance,
      defaultSlot: 2,
      cinderCost: 30,
      cooldownSeconds: 6.0,
      icon: Icons.whatshot,
      iconAsset: 'assets/images/icons/skills/icon_skill_crimson_brand.png',
      primaryColor: const Color(0xFFC2185B),
      borderColor: const Color(0xFFFF4081),
      actionType: 'crimson_brand',
      summary: 'SINGLE-TARGET SPECIALIZATION: Deep laceration that inflicts 3 Bleeds and instantly ruptures active bleed wounds for burst true damage.',
      baseMultiplier: 1.65,
      rankDescriptions: [
        'Rank 1: 165% ATK + 3 Bleeds, detonates active bleeds for 2x remaining ticks.',
        'Rank 2: 210% ATK + 4 Bleeds, detonates bleeds for 3x remaining ticks.',
        'Rank 3: 260% ATK + 5 Bleeds, causes ruptured blood explosion splashing to adjacent nodes.',
      ],
    );

    allSkills['sanguine_tether'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'sanguine_rend',
      id: 'sanguine_tether',
      name: 'Vein Tether',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.resonance,
      defaultSlot: 3,
      cinderCost: 25,
      cooldownSeconds: 9.0,
      icon: Icons.all_inclusive,
      iconAsset: 'assets/images/icons/skills/icon_skill_vein_tether.png',
      primaryColor: const Color(0xFF4A148C),
      borderColor: const Color(0xFFEA80FC),
      actionType: 'vein_tether',
      summary: 'Blood pact accelerating the circulatory vitality of the retinue.',
      baseMultiplier: 25.0,
      rankDescriptions: [
        'Rank 1: +2,500 AP haste & +25 Aegis to all allies.',
        'Rank 2: +3,500 AP haste & +35 Aegis + 15% bonus attack speed.',
        'Rank 3: +5,000 AP haste & +50 Aegis + resets retinue cooldowns by 1.',
      ],
    );

    allSkills['sanguine_lance'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'sanguine_brand',
      id: 'sanguine_lance',
      name: 'Exsanguinating Lance',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.resonance,
      exclusiveGroupId: 'alchemist_mastery_fork',
      defaultSlot: 4,
      cinderCost: 40,
      cooldownSeconds: 9.0,
      icon: Icons.colorize,
      iconAsset: 'assets/images/icons/skills/icon_skill_soul_transfusion.png',
      primaryColor: const Color(0xFF880E4F),
      borderColor: const Color(0xFFFF80AB),
      actionType: 'sanguine_lance',
      summary: 'Impales target with a condensed crimson spear piercing 40% Armor, inflicting 3 Bleeds, and healing Sculptor & lowest ally.',
      baseMultiplier: 2.25,
      rankDescriptions: [
        'Rank 1: 225% ATK (40% Armor Pierce) + 3 Bleeds; heals Sculptor & lowest ally for 50% DMG dealt.',
        'Rank 2: 280% ATK (55% Armor Pierce) + 4 Bleeds; heals Sculptor & lowest ally for 65% DMG dealt.',
        'Rank 3: 340% ATK (75% Armor Pierce) + 5 Bleeds; overheal converts to Aegis Barrier.',
      ],
    );

    allSkills['sanguine_vortex'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      requiredCrossBranchPoints: const {
        CrucibleSkillBranch.resonance: 2,
        CrucibleSkillBranch.miasma: 2,
      },
      prerequisiteSkillId: null,
      id: 'sanguine_vortex',
      name: 'Blood Vortex',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.miasma,
      defaultSlot: 4,
      cinderCost: 45,
      cooldownSeconds: 12.0,
      icon: Icons.water_drop,
      iconAsset: 'assets/images/icons/skills/icon_skill_blood_vortex.png',
      primaryColor: const Color(0xFFAD1457),
      borderColor: const Color(0xFFFF4081),
      actionType: 'blood_vortex',
      summary: 'Violent AoE blood maelstrom tearing across ALL living enemies (+25% vs bleeding) and healing your squad for 20% Max HP.',
      baseMultiplier: 2.00,
      rankDescriptions: [
        'Rank 1: 200% AoE Blood Siphon across all enemies (+25% vs bleeding) + 2 Bleeds + heals squad 20% Max HP.',
        'Rank 2: 250% AoE Blood Siphon + 3 Bleeds + heals squad 25% Max HP.',
        'Rank 3: 310% AoE Blood Siphon + detonates active bleeds across all foes.',
      ],
    );

    allSkills['sanguine_apex'] = CrucibleSkillNode(
      tier: 4,
      requiredBranchPoints: 3,
      id: 'sanguine_apex',
      name: 'Exsanguination Apex',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.apex,
      exclusiveGroupId: 'apex_crown_choice',
      defaultSlot: 5,
      cinderCost: 80,
      cooldownSeconds: 20.0,
      icon: Icons.storm,
      iconAsset: 'assets/images/icons/skills/icon_skill_exsanguination_apex.png',
      primaryColor: const Color(0xFFB71C1C),
      borderColor: const Color(0xFFFF1744),
      actionType: 'exsanguination_apex',
      summary: 'APEX FINISHER: Tempest of arterial spray instantly executing wounded prey.',
      baseMultiplier: 2.60,
      rankDescriptions: [
        'Rank 1: 260% (360% Perfect Forge Crit) Blood Tempest; executes foes below 25% HP.',
        'Rank 2: 320% (440% Perfect Forge Crit); executes foes below 35% HP.',
        'Rank 3: 390% (520% Perfect Forge Crit); executes foes below 45% HP + revives fallen ally.',
      ],
    );

    // ==========================================
    // 4. MIRE & MIASMA AOE DISCIPLINE (Blood Alchemist Path 2)
    // ==========================================
    allSkills['mire_touch'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'mire_touch',
      name: 'Corrosive Touch',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 3.5,
      icon: Icons.coronavirus,
      iconAsset: 'assets/images/icons/skills/icon_skill_corrosive_touch.png',
      primaryColor: const Color(0xFF1B5E20),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'corrosive_touch',
      summary: 'Caustic fungal grasp consuming 0 Cinders. Generates +18 Cinders, poisons flesh, and staggers enemy turn order.',
      baseMultiplier: 1.30,
      rankDescriptions: [
        'Rank 1: 130% ATK, 2 Poison stacks, -1,000 AP stagger. Generates +18 Cinders.',
        'Rank 2: 165% ATK, 3 Poison stacks, -2,000 AP stagger + slows SPD. Generates +22 Cinders.',
        'Rank 3: 200% ATK, 4 Poison stacks, -3,000 AP stagger + spreads. Generates +26 Cinders.',
      ],
    );

    allSkills['miasma_plague_nova'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'miasma_plague_nova',
      name: 'Vitae Plague Nova',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      defaultSlot: 2,
      cinderCost: 30,
      cooldownSeconds: 7.0,
      icon: Icons.grain,
      iconAsset: 'assets/images/icons/skills/icon_skill_plague_nova.png',
      primaryColor: const Color(0xFF00695C),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'miasma_plague_nova',
      summary: 'Detonates a volatile alchemical blood-mist across ALL enemies, inflicting AoE Magic damage, 2 Bleeds, and 2 Poison stacks.',
      baseMultiplier: 1.55,
      rankDescriptions: [
        'Rank 1: 155% AoE Magic DMG across all foes + 2 Bleed & 2 Poison stacks (30🔥 • 7.0s CD).',
        'Rank 2: 195% AoE Magic DMG across all foes + 3 Bleed & 3 Poison stacks (6.3s CD).',
        'Rank 3: 240% AoE Magic DMG across all foes + 4 Bleed, 4 Poison & Vulnerable (5.6s CD).',
      ],
    );

    allSkills['mire_brand'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'mire_touch',
      exclusiveGroupId: 'alchemist_t2_style',
      id: 'mire_brand',
      name: 'Miasmic Brand',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      defaultSlot: 3,
      cinderCost: 30,
      cooldownSeconds: 6.0,
      icon: Icons.bubble_chart,
      iconAsset: 'assets/images/icons/skills/icon_skill_miasmic_brand.png',
      primaryColor: const Color(0xFF2E7D32),
      borderColor: const Color(0xFF00E676),
      actionType: 'miasmic_brand',
      summary: 'AOE SPECIALIZATION: Plagues target column with virulent spore contagion, dealing AoE column damage and inflicting Poison & Vulnerable.',
      baseMultiplier: 1.60,
      rankDescriptions: [
        'Rank 1: 160% AoE Column DMG + plagues target column with 3 Poison & Vulnerable.',
        'Rank 2: 205% AoE Column DMG + 5 Poison & Vulnerable across column.',
        'Rank 3: 255% AoE Column DMG + shreds 25% Armor across infected column.',
      ],
    );

    allSkills['mire_ward'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'iron_slam',
      id: 'mire_ward',
      name: 'Bone Ward',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.bastion,
      defaultSlot: 3,
      cinderCost: 25,
      cooldownSeconds: 9.0,
      icon: Icons.healing,
      iconAsset: 'assets/images/icons/skills/icon_skill_bone_ward.png',
      primaryColor: const Color(0xFF004D40),
      borderColor: const Color(0xFF64FFDA),
      actionType: 'bone_ward',
      summary: 'Weaves calcified ossuary bones into impenetrable protective aegis wards.',
      baseMultiplier: 0.30, // 30% Max HP
      rankDescriptions: [
        'Rank 1: 30% Max HP ossuary shields across all living allies.',
        'Rank 2: 40% Max HP ossuary shields + absorbs 2 negative status effects.',
        'Rank 3: 50% Max HP ossuary shields + detonates for 50% remaining shield on expiration.',
      ],
    );

    allSkills['mire_catacomb'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'sanguine_vortex',
      id: 'mire_catacomb',
      name: 'Ossuary Catacomb',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      exclusiveGroupId: 'alchemist_mastery_fork',
      defaultSlot: 4,
      cinderCost: 45,
      cooldownSeconds: 12.0,
      icon: Icons.grass,
      iconAsset: 'assets/images/icons/skills/icon_skill_ossuary_catacomb.png',
      primaryColor: const Color(0xFF00796B),
      borderColor: const Color(0xFF80CBC4),
      actionType: 'ossuary_catacomb',
      summary: 'Erupts skeletal spikes across an entire enemy column, stunning all foes in the lane and shielding your squad.',
      baseMultiplier: 2.00,
      rankDescriptions: [
        'Rank 1: 200% AoE Column Rupture + stuns target column + 3 Poison + +40 Squad Barrier.',
        'Rank 2: 250% AoE Column Rupture + stuns column + 4 Poison + +60 Squad Barrier.',
        'Rank 3: 310% AoE Column Rupture + stuns column + 5 Poison + +85 Squad Barrier.',
      ],
    );

    allSkills['mire_apex'] = CrucibleSkillNode(
      tier: 4,
      requiredBranchPoints: 3,
      id: 'mire_apex',
      name: 'Cataclysmic Spore',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.apex,
      exclusiveGroupId: 'apex_crown_choice',
      defaultSlot: 5,
      cinderCost: 80,
      cooldownSeconds: 20.0,
      icon: Icons.eco,
      iconAsset: 'assets/images/icons/skills/icon_skill_cataclysmic_spore.png',
      primaryColor: const Color(0xFF00C853),
      borderColor: const Color(0xFFB9F6CA),
      actionType: 'cataclysmic_spore',
      summary: 'APEX FINISHER: Titanic toxic eruption detonating all poisons for cataclysmic devastation.',
      baseMultiplier: 2.40,
      rankDescriptions: [
        'Rank 1: 240% (340% Perfect Forge Crit) Nature eruption; procs 30% bonus DMG on poisoned foes.',
        'Rank 2: 300% (420% Perfect Forge Crit) eruption; procs 50% bonus DMG on poisoned foes.',
        'Rank 3: 370% (510% Perfect Forge Crit) Extinction Spore; instantly kills non-bosses with 5+ Poison.',
      ],
    );

    // ==========================================
    // 5. PATH OF CALAMITY (AoE / Storms)
    // ==========================================
    allSkills['calamity_nova'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'calamity_nova',
      name: 'Sunburst Nova',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      defaultSlot: 2,
      cinderCost: 30,
      cooldownSeconds: 6.0,
      icon: Icons.wb_sunny,
      iconAsset: 'assets/images/icons/skills/icon_skill_sunburst_nova.png',
      primaryColor: const Color(0xFFFF9100),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'calamity_nova',
      summary: 'Radiant cataclysm blasting all 9 enemy tiles. Blinds foes and staggers turn gauges by -1,500 AP.',
      baseMultiplier: 1.75,
      rankDescriptions: [
        'Rank 1: 175% ATK Holy Nova across all 9 tiles + 3s Blind + -1,500 AP stagger.',
        'Rank 2: 215% ATK Nova + -2,500 AP stagger + shreds 25 Armor.',
        'Rank 3: 260% ATK Nova + completely halts enemy Action Gauge accumulation for 2.5s.',
      ],
    );

    // ==========================================
    // 6. PATH OF VITAE (Healing & Restoration)
    // ==========================================
    allSkills['vitae_mending'] = CrucibleSkillNode(
      tier: 1,
      requiredBranchPoints: 0,
      id: 'vitae_mending',
      name: 'Mending Ash',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.vitae,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 3.5,
      icon: Icons.healing,
      iconAsset: 'assets/images/icons/skills/icon_skill_mending_ash.png',
      primaryColor: const Color(0xFF00E676),
      borderColor: const Color(0xFFB9F6CA),
      actionType: 'vitae_mending',
      summary: 'Restorative strike consuming 0 Cinders. Main cinder generator (+18 Cinders) and heals lowest HP ally for +60 HP.',
      baseMultiplier: 1.10,
      rankDescriptions: [
        'Rank 1: 110% ATK strike, generates +6 Cinders, mends lowest HP ally for +60 HP (+20% ATK).',
        'Rank 2: 135% ATK strike, generates +8 Cinders, mends lowest HP ally for +110 HP (+30% ATK).',
        'Rank 3: 165% ATK strike, generates +10 Cinders, mends squad frontline for +160 HP (+40% ATK).',
      ],
    );

    allSkills['vitae_bloom'] = CrucibleSkillNode(
      tier: 2,
      requiredBranchPoints: 1,
      prerequisiteSkillId: 'passive_vitae_heal',
      id: 'vitae_bloom',
      name: 'Sanctified Bloom',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.vitae,
      defaultSlot: 2,
      cinderCost: 25,
      cooldownSeconds: 6.0,
      icon: Icons.spa,
      iconAsset: 'assets/images/icons/skills/icon_skill_sanctified_bloom.png',
      primaryColor: const Color(0xFF00E676),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'vitae_bloom',
      summary: 'Radiates life-giving ash, restoring 35% Max HP to entire retinue and cleansing all debuffs.',
      baseMultiplier: 0.0,
      rankDescriptions: [
        'Rank 1: Restores 35% Max HP (+140 HP) to all living squad members + cleanses all bleed/burn/poison.',
        'Rank 2: Restores 45% Max HP (+200 HP) + grants 25 Aegis Shield to entire squad.',
        'Rank 3: Restores 60% Max HP (+300 HP) + grants 3s Debuff Immunity to all allies.',
      ],
    );

    allSkills['vitae_conduit'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'vitae_bloom',
      id: 'vitae_conduit',
      name: 'Soul Transfusion',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.vitae,
      defaultSlot: 3,
      cinderCost: 40,
      cooldownSeconds: 9.0,
      icon: Icons.favorite,
      iconAsset: 'assets/images/icons/skills/icon_skill_soul_transfusion.png',
      primaryColor: const Color(0xFF00C853),
      borderColor: const Color(0xFFA7FFEB),
      actionType: 'vitae_conduit',
      summary: 'Drains life from target enemy, converting 100% of damage dealt into squad-wide healing + Regeneration.',
      baseMultiplier: 2.20,
      rankDescriptions: [
        'Rank 1: 220% ATK Life Siphon; 100% of damage healed across squad + 4s Regeneration.',
        'Rank 2: 275% ATK Life Siphon; 125% of damage healed across squad + grants Haste for 3s.',
        'Rank 3: 340% ATK Life Siphon; full overhealing converted to permanent Max HP boost for encounter.',
      ],
    );

    allSkills['vitae_aegis'] = CrucibleSkillNode(
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'vitae_bloom',
      id: 'vitae_aegis',
      name: 'Grace of the Martyr',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.vitae,
      exclusiveGroupId: 'warden_mastery_fork',
      defaultSlot: 4,
      cinderCost: 50,
      cooldownSeconds: 12.0,
      icon: Icons.shield_moon,
      iconAsset: 'assets/images/icons/skills/icon_skill_grace_martyr.png',
      primaryColor: const Color(0xFF1DE9B6),
      borderColor: const Color(0xFF64FFDA),
      actionType: 'vitae_aegis',
      summary: 'Bestows +80 Aegis Barrier & +30% PRR to target ally, or revives a fallen minion at 40% Max HP.',
      baseMultiplier: 0.0,
      rankDescriptions: [
        'Rank 1: Grants +80 Aegis Barrier & -30% damage taken to target ally, or revives fallen minion at 40% HP.',
        'Rank 2: Grants +120 Aegis Barrier & -40% damage taken, or revives fallen minion at 65% HP + full AP.',
        'Rank 3: Grants +180 Aegis Barrier to entire squad, or revives all fallen minions at 100% HP.',
      ],
    );

    // ==========================================
    // PASSIVE TIER UPGRADES (5 RANKS EACH • LONG-TERM PROGRESSION)
    // ==========================================
    allSkills['passive_wrath_atk'] = CrucibleSkillNode(
      id: 'passive_wrath_atk',
      name: 'Pyre-Tempered Edge',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.wrath,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.flash_on,
      iconAsset: 'assets/images/icons/skills/icon_skill_pyre_tempered_edge.png',
      primaryColor: const Color(0xFFB71C1C),
      borderColor: const Color(0xFFFF8A80),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently increases Ash Sculptor ATK by +6% per rank (up to +30%).',
      baseMultiplier: 0.06,
      rankDescriptions: [
        'Rank 1: +6% Ash Sculptor ATK.',
        'Rank 2: +12% Ash Sculptor ATK.',
        'Rank 3: +18% Ash Sculptor ATK.',
        'Rank 4: +24% Ash Sculptor ATK.',
        'Rank 5: +30% Ash Sculptor ATK.',
      ],
    );

    allSkills['passive_wrath_crit'] = CrucibleSkillNode(
      id: 'passive_wrath_crit',
      name: 'Relentless Cinders',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.wrath,
      tier: 2,
      prerequisiteSkillId: 'passive_wrath_atk',
      exclusiveGroupId: 'berserker_spec_fork',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.bolt,
      iconAsset: 'assets/images/icons/skills/icon_skill_relentless_cinders.png',
      primaryColor: const Color(0xFFD84315),
      borderColor: const Color(0xFFFFAB40),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +5% Crit Chance & +10% Crit Damage per rank.',
      baseMultiplier: 0.05,
      rankDescriptions: [
        'Rank 1: +5% Crit Chance, +10% Crit DMG.',
        'Rank 2: +10% Crit Chance, +20% Crit DMG.',
        'Rank 3: +15% Crit Chance, +30% Crit DMG.',
        'Rank 4: +20% Crit Chance, +40% Crit DMG.',
        'Rank 5: +25% Crit Chance, +50% Crit DMG.',
      ],
    );

    allSkills['passive_calamity_cinders'] = CrucibleSkillNode(
      id: 'passive_calamity_cinders',
      name: 'Stoked Furnace',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.whatshot,
      iconAsset: 'assets/images/icons/skills/icon_skill_stoked_furnace.png',
      primaryColor: const Color(0xFFE65100),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'passive',
      summary: 'PASSIVE: Start each battle with +5 extra Cinders per rank (up to +25🔥).',
      baseMultiplier: 5.0,
      rankDescriptions: [
        'Rank 1: +5 Starting Cinders.',
        'Rank 2: +10 Starting Cinders.',
        'Rank 3: +15 Starting Cinders.',
        'Rank 4: +20 Starting Cinders.',
        'Rank 5: +25 Starting Cinders.',
      ],
    );

    allSkills['passive_calamity_burn'] = CrucibleSkillNode(
      id: 'passive_calamity_burn',
      name: 'Wildfire Intensity',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      tier: 2,
      prerequisiteSkillId: 'passive_calamity_cinders',
      exclusiveGroupId: 'berserker_spec_fork',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.local_fire_department,
      iconAsset: 'assets/images/icons/skills/icon_skill_wildfire_intensity.png',
      primaryColor: const Color(0xFFFF6D00),
      borderColor: const Color(0xFFFFAB40),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently increases Sculptor ATK & Speed (+5% ATK, +4 SPD per rank).',
      baseMultiplier: 0.05,
      rankDescriptions: [
        'Rank 1: +5% ATK, +4 Speed.',
        'Rank 2: +10% ATK, +8 Speed.',
        'Rank 3: +15% ATK, +12 Speed.',
        'Rank 4: +20% ATK, +16 Speed.',
        'Rank 5: +25% ATK, +20 Speed.',
      ],
    );

    allSkills['passive_bastion_armor'] = CrucibleSkillNode(
      id: 'passive_bastion_armor',
      name: 'Granite Plating',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.security,
      iconAsset: 'assets/images/icons/skills/icon_skill_granite_plating.png',
      primaryColor: const Color(0xFF006064),
      borderColor: const Color(0xFF00E5FF),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +20 Armor & +6% Max HP per rank.',
      baseMultiplier: 20.0,
      rankDescriptions: [
        'Rank 1: +20 Armor, +6% Max HP.',
        'Rank 2: +40 Armor, +12% Max HP.',
        'Rank 3: +60 Armor, +18% Max HP.',
        'Rank 4: +80 Armor, +24% Max HP.',
        'Rank 5: +100 Armor, +30% Max HP.',
      ],
    );

    allSkills['passive_bastion_aegis'] = CrucibleSkillNode(
      id: 'passive_bastion_aegis',
      name: 'Aegis Resonance',
      discipline: CrucibleSkillDiscipline.iron,
      branch: CrucibleSkillBranch.bastion,
      tier: 2,
      prerequisiteSkillId: 'passive_bastion_armor',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.shield,
      iconAsset: 'assets/images/icons/skills/icon_skill_aegis_resonance.png',
      primaryColor: const Color(0xFF0277BD),
      borderColor: const Color(0xFF80D8FF),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +25 Armor & +4% ATK per rank.',
      baseMultiplier: 25.0,
      rankDescriptions: [
        'Rank 1: +25 Armor, +4% ATK.',
        'Rank 2: +50 Armor, +8% ATK.',
        'Rank 3: +75 Armor, +12% ATK.',
        'Rank 4: +100 Armor, +16% ATK.',
        'Rank 5: +125 Armor, +20% ATK.',
      ],
    );

    allSkills['passive_vitae_heal'] = CrucibleSkillNode(
      id: 'passive_vitae_heal',
      name: 'Living Mineral Sap',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.vitae,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.favorite,
      iconAsset: 'assets/images/icons/skills/icon_skill_living_mineral_sap.png',
      primaryColor: const Color(0xFF1B5E20),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +7% Max HP & +4 Speed per rank.',
      baseMultiplier: 0.07,
      rankDescriptions: [
        'Rank 1: +7% Max HP, +4 Speed.',
        'Rank 2: +14% Max HP, +8 Speed.',
        'Rank 3: +21% Max HP, +12 Speed.',
        'Rank 4: +28% Max HP, +16 Speed.',
        'Rank 5: +35% Max HP, +20 Speed.',
      ],
    );

    allSkills['passive_res_leech'] = CrucibleSkillNode(
      id: 'passive_res_leech',
      name: 'Crimson Vein',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.resonance,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.bloodtype,
      iconAsset: 'assets/images/icons/skills/icon_skill_crimson_vein.png',
      primaryColor: const Color(0xFF6A1B9A),
      borderColor: const Color(0xFFEA80FC),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +5% ATK & +4% Lifesteal per rank.',
      baseMultiplier: 0.04,
      rankDescriptions: [
        'Rank 1: +5% ATK, +4% Lifesteal.',
        'Rank 2: +10% ATK, +8% Lifesteal.',
        'Rank 3: +15% ATK, +12% Lifesteal.',
        'Rank 4: +20% ATK, +16% Lifesteal.',
        'Rank 5: +25% ATK, +20% Lifesteal.',
      ],
    );

    allSkills['passive_res_dot'] = CrucibleSkillNode(
      id: 'passive_res_dot',
      name: 'Virulent Hemorrhage',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.resonance,
      tier: 2,
      prerequisiteSkillId: 'passive_res_leech',
      exclusiveGroupId: 'alchemist_spec_fork',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.coronavirus,
      iconAsset: 'assets/images/icons/skills/icon_skill_virulent_hemorrhage.png',
      primaryColor: const Color(0xFF4A148C),
      borderColor: const Color(0xFFCE93D8),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +5% Crit Chance & +5 Speed per rank.',
      baseMultiplier: 0.05,
      rankDescriptions: [
        'Rank 1: +5% Crit Chance, +5 Speed.',
        'Rank 2: +10% Crit Chance, +10 Speed.',
        'Rank 3: +15% Crit Chance, +15 Speed.',
        'Rank 4: +20% Crit Chance, +20 Speed.',
        'Rank 5: +25% Crit Chance, +25 Speed.',
      ],
    );

    allSkills['passive_miasma_potency'] = CrucibleSkillNode(
      id: 'passive_miasma_potency',
      name: 'Alchemical Crucible',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      tier: 1,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.science,
      iconAsset: 'assets/images/icons/skills/icon_skill_alchemical_crucible.png',
      primaryColor: const Color(0xFF00695C),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'passive',
      summary: 'PASSIVE: Start each battle with +5 extra Cinders & +5% ATK per rank.',
      baseMultiplier: 5.0,
      rankDescriptions: [
        'Rank 1: +5 Starting Cinders, +5% ATK.',
        'Rank 2: +10 Starting Cinders, +10% ATK.',
        'Rank 3: +15 Starting Cinders, +15% ATK.',
        'Rank 4: +20 Starting Cinders, +20% ATK.',
        'Rank 5: +25 Starting Cinders, +25% ATK.',
      ],
    );

    allSkills['passive_miasma_haste'] = CrucibleSkillNode(
      id: 'passive_miasma_haste',
      name: 'Necrotic Vapors',
      discipline: CrucibleSkillDiscipline.mire,
      branch: CrucibleSkillBranch.miasma,
      tier: 2,
      prerequisiteSkillId: 'passive_miasma_potency',
      exclusiveGroupId: 'alchemist_spec_fork',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.air,
      iconAsset: 'assets/images/icons/skills/icon_skill_necrotic_vapors.png',
      primaryColor: const Color(0xFF1B5E20),
      borderColor: const Color(0xFFA5D6A7),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +6% Max HP & +4 Speed per rank.',
      baseMultiplier: 0.06,
      rankDescriptions: [
        'Rank 1: +6% Max HP, +4 Speed.',
        'Rank 2: +12% Max HP, +8 Speed.',
        'Rank 3: +18% Max HP, +12 Speed.',
        'Rank 4: +24% Max HP, +16 Speed.',
        'Rank 5: +30% Max HP, +20 Speed.',
      ],
    );

    allSkills['passive_apex_mastery'] = CrucibleSkillNode(
      id: 'passive_apex_mastery',
      name: 'Eternal Crucible Mastery',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.apex,
      tier: 4,
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.auto_awesome,
      iconAsset: 'assets/images/icons/skills/icon_skill_eternal_crucible_mastery.png',
      primaryColor: const Color(0xFFFF8F00),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'passive',
      summary: 'APEX PASSIVE: +8% ATK, +8% Max HP, +25 Armor & +5 Speed per rank.',
      baseMultiplier: 0.08,
      rankDescriptions: [
        'Rank 1: +8% ATK & HP, +25 Armor, +5 Speed.',
        'Rank 2: +16% ATK & HP, +50 Armor, +10 Speed.',
        'Rank 3: +24% ATK & HP, +75 Armor, +15 Speed.',
        'Rank 4: +32% ATK & HP, +100 Armor, +20 Speed.',
        'Rank 5: +40% ATK & HP, +125 Armor, +25 Speed.',
      ],
    );

    allSkills['passive_wrath_frenzy'] = CrucibleSkillNode(
      id: 'passive_wrath_frenzy',
      name: 'Cinder Frenzy',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.wrath,
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'ash_brand',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.flash_on,
      iconAsset: 'assets/images/icons/skills/icon_skill_cinder_frenzy.png',
      primaryColor: const Color(0xFFD84315),
      borderColor: const Color(0xFFFF8A65),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +5% ATK & +8% Crit Damage per rank.',
      baseMultiplier: 0.05,
      rankDescriptions: [
        'Rank 1: +5% ATK, +8% Crit DMG.',
        'Rank 2: +10% ATK, +16% Crit DMG.',
        'Rank 3: +15% ATK, +24% Crit DMG.',
        'Rank 4: +20% ATK, +32% Crit DMG.',
        'Rank 5: +25% ATK, +40% Crit DMG.',
      ],
    );

    allSkills['passive_calamity_inferno'] = CrucibleSkillNode(
      id: 'passive_calamity_inferno',
      name: 'Ashen Conflagration',
      discipline: CrucibleSkillDiscipline.ash,
      branch: CrucibleSkillBranch.calamity,
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'calamity_fire_barrage',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.whatshot,
      iconAsset: 'assets/images/icons/skills/icon_skill_ashen_conflagration.png',
      primaryColor: const Color(0xFFFF6D00),
      borderColor: const Color(0xFFFFD54F),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +6% ATK & +4 Starting Cinders per rank.',
      baseMultiplier: 0.06,
      rankDescriptions: [
        'Rank 1: +6% ATK, +4 Starting Cinders.',
        'Rank 2: +12% ATK, +8 Starting Cinders.',
        'Rank 3: +18% ATK, +12 Starting Cinders.',
        'Rank 4: +24% ATK, +16 Starting Cinders.',
        'Rank 5: +30% ATK, +20 Starting Cinders.',
      ],
    );

    allSkills['passive_vitae_sanctuary'] = CrucibleSkillNode(
      id: 'passive_vitae_sanctuary',
      name: 'Sacred Conduit',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.vitae,
      tier: 2,
      requiredBranchPoints: 0,
      prerequisiteSkillId: 'vitae_mending',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.shield,
      iconAsset: 'assets/images/icons/skills/icon_skill_sacred_conduit.png',
      primaryColor: const Color(0xFF00796B),
      borderColor: const Color(0xFF69F0AE),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +6% Max HP & +15 Armor per rank.',
      baseMultiplier: 0.06,
      rankDescriptions: [
        'Rank 1: +6% Max HP, +15 Armor.',
        'Rank 2: +12% Max HP, +30 Armor.',
        'Rank 3: +18% Max HP, +45 Armor.',
        'Rank 4: +24% Max HP, +60 Armor.',
        'Rank 5: +30% Max HP, +75 Armor.',
      ],
    );

    allSkills['passive_res_siphon'] = CrucibleSkillNode(
      id: 'passive_res_siphon',
      name: 'Crimson Overflow',
      discipline: CrucibleSkillDiscipline.sanguine,
      branch: CrucibleSkillBranch.resonance,
      tier: 3,
      requiredBranchPoints: 2,
      prerequisiteSkillId: 'sanguine_tether',
      defaultSlot: 1,
      cinderCost: 0,
      cooldownSeconds: 0.0,
      maxRank: 5,
      isPassive: true,
      icon: Icons.bloodtype,
      iconAsset: 'assets/images/icons/skills/icon_skill_crimson_overflow.png',
      primaryColor: const Color(0xFF880E4F),
      borderColor: const Color(0xFFFF80AB),
      actionType: 'passive',
      summary: 'PASSIVE: Permanently grants +4% Lifesteal & +5% Crit Chance per rank.',
      baseMultiplier: 0.04,
      rankDescriptions: [
        'Rank 1: +4% Lifesteal, +5% Crit Chance.',
        'Rank 2: +8% Lifesteal, +10% Crit Chance.',
        'Rank 3: +12% Lifesteal, +15% Crit Chance.',
        'Rank 4: +16% Lifesteal, +20% Crit Chance.',
        'Rank 5: +20% Lifesteal, +25% Crit Chance.',
      ],
    );
  }

  void configureStartingDiscipline(CrucibleSkillBranch branch, {bool startWithBasics = true}) {
    switch (branch) {
      case CrucibleSkillBranch.wrath:
      case CrucibleSkillBranch.calamity:
        activeClass = SculptorClassArchetype.forgeBerserker;
        break;
      case CrucibleSkillBranch.bastion:
      case CrucibleSkillBranch.vitae:
        activeClass = SculptorClassArchetype.ironcladWarden;
        break;
      case CrucibleSkillBranch.resonance:
      case CrucibleSkillBranch.miasma:
      case CrucibleSkillBranch.apex:
        activeClass = SculptorClassArchetype.bloodAlchemist;
        break;
    }

    if (startWithBasics) {
      // Start with only Slot 1 (0-Cinder generator) at Rank 1.
      // All other skills start locked at Rank 0, and Slots 2..5 start empty.
      for (final s in allSkills.values) {
        s.rank = 0;
      }
      equippedSkillIds[1] = '';
      equippedSkillIds[2] = '';
      equippedSkillIds[3] = '';
      equippedSkillIds[4] = '';
      availableSkillPoints = 0;
      sculptorLevel = 1;
      sculptorXp = 0;

      switch (branch) {
        case CrucibleSkillBranch.wrath:
          equippedSkillIds[0] = 'ash_cleave';
          allSkills['ash_cleave']?.rank = 1;
          break;
        case CrucibleSkillBranch.bastion:
          equippedSkillIds[0] = 'iron_slam';
          allSkills['iron_slam']?.rank = 1;
          break;
        case CrucibleSkillBranch.resonance:
        case CrucibleSkillBranch.miasma:
          equippedSkillIds[0] = 'sanguine_rend';
          allSkills['sanguine_rend']?.rank = 1;
          break;
        case CrucibleSkillBranch.vitae:
          equippedSkillIds[0] = 'vitae_mending';
          allSkills['vitae_mending']?.rank = 1;
          break;
        case CrucibleSkillBranch.calamity:
          equippedSkillIds[0] = 'ash_cleave';
          allSkills['ash_cleave']?.rank = 1;
          break;
        case CrucibleSkillBranch.apex:
          equippedSkillIds[0] = 'ash_cleave';
          allSkills['ash_cleave']?.rank = 1;
          break;
      }
    } else {
      // Full 5-Slot Presets for Sandbox / Dev Testing
      switch (branch) {
        case CrucibleSkillBranch.wrath:
          equippedSkillIds[0] = 'ash_cleave';
          equippedSkillIds[1] = 'ash_brand';
          equippedSkillIds[2] = 'iron_judgment';
          equippedSkillIds[3] = 'ash_whirlwind';
          equippedSkillIds[4] = 'ash_pyre';
          break;
        case CrucibleSkillBranch.bastion:
          equippedSkillIds[0] = 'iron_slam';
          equippedSkillIds[1] = 'ash_bastion';
          equippedSkillIds[2] = 'iron_bulwark';
          equippedSkillIds[3] = 'iron_retribution';
          equippedSkillIds[4] = 'iron_wrath';
          break;
        case CrucibleSkillBranch.resonance:
          equippedSkillIds[0] = 'sanguine_rend';
          equippedSkillIds[1] = 'sanguine_brand';
          equippedSkillIds[2] = 'sanguine_tether';
          equippedSkillIds[3] = 'sanguine_lance';
          equippedSkillIds[4] = 'sanguine_apex';
          break;
        case CrucibleSkillBranch.miasma:
          equippedSkillIds[0] = 'mire_touch';
          equippedSkillIds[1] = 'miasma_plague_nova';
          equippedSkillIds[2] = 'mire_brand';
          equippedSkillIds[3] = 'sanguine_vortex';
          equippedSkillIds[4] = 'mire_apex';
          break;
        case CrucibleSkillBranch.vitae:
          equippedSkillIds[0] = 'vitae_mending';
          equippedSkillIds[1] = 'vitae_bloom';
          equippedSkillIds[2] = 'vitae_conduit';
          equippedSkillIds[3] = 'vitae_aegis';
          equippedSkillIds[4] = 'ash_pyre';
          break;
        case CrucibleSkillBranch.calamity:
          equippedSkillIds[0] = 'ash_whirlwind';
          equippedSkillIds[1] = 'calamity_fire_barrage';
          equippedSkillIds[2] = 'calamity_nova';
          equippedSkillIds[3] = 'ash_brand';
          equippedSkillIds[4] = 'ash_pyre';
          break;
        case CrucibleSkillBranch.apex:
          equippedSkillIds[0] = 'ash_cleave';
          equippedSkillIds[1] = 'ash_brand';
          equippedSkillIds[2] = 'ash_bastion';
          equippedSkillIds[3] = 'ash_whirlwind';
          equippedSkillIds[4] = 'ash_pyre';
          break;
      }
    }
  }

  void configureDefaultsForGeneral(GeneralType general) {
    switch (general) {
      case GeneralType.valeria:
        equippedSkillIds[0] = 'iron_slam';
        equippedSkillIds[1] = 'iron_judgment';
        equippedSkillIds[2] = 'iron_bulwark';
        equippedSkillIds[3] = 'iron_retribution';
        equippedSkillIds[4] = 'iron_wrath';
        break;
      case GeneralType.vladislav:
        equippedSkillIds[0] = 'sanguine_rend';
        equippedSkillIds[1] = 'sanguine_brand';
        equippedSkillIds[2] = 'sanguine_tether';
        equippedSkillIds[3] = 'sanguine_vortex';
        equippedSkillIds[4] = 'sanguine_apex';
        break;
      case GeneralType.morrigan:
        equippedSkillIds[0] = 'mire_touch';
        equippedSkillIds[1] = 'mire_brand';
        equippedSkillIds[2] = 'mire_ward';
        equippedSkillIds[3] = 'mire_catacomb';
        equippedSkillIds[4] = 'mire_apex';
        break;
      case GeneralType.malakor:
        equippedSkillIds[0] = 'ash_cleave';
        equippedSkillIds[1] = 'ash_brand';
        equippedSkillIds[2] = 'ash_bastion';
        equippedSkillIds[3] = 'ash_whirlwind';
        equippedSkillIds[4] = 'ash_pyre';
        break;
    }
  }

  CrucibleSkillNode? getSkillInSlot(int slotIndex) {
    if (slotIndex < 0 || slotIndex >= 5) return null;
    final id = equippedSkillIds[slotIndex];
    return allSkills[id];
  }

  bool equipSkill(int slotIndex, String skillId) {
    if (slotIndex < 0 || slotIndex >= 5) return false;
    final skill = allSkills[skillId];
    if (skill == null || !skill.isUnlocked) return false;

    // Check if already equipped elsewhere and swap
    final existingIdx = equippedSkillIds.indexOf(skillId);
    if (existingIdx != -1 && existingIdx != slotIndex) {
      equippedSkillIds[existingIdx] = equippedSkillIds[slotIndex];
    }
    equippedSkillIds[slotIndex] = skillId;
    return true;
  }

  int get totalPointsSpent {
    return wrathPointsSpent + bastionPointsSpent + resonancePointsSpent + miasmaPointsSpent + vitaePointsSpent + calamityPointsSpent + apexPointsSpent;
  }

  int get activeClassTotalTreeRanks {
    final visible = visibleBranchesForActiveClass;
    int total = 0;
    for (final skill in allSkills.values) {
      final bool inLane = skill.branch == visible[0] || skill.branch == visible[1];
      final bool inApex = skill.branch == CrucibleSkillBranch.apex &&
          (skill.id == 'passive_apex_mastery' ||
              (activeClass == SculptorClassArchetype.forgeBerserker && skill.discipline == CrucibleSkillDiscipline.ash) ||
              (activeClass == SculptorClassArchetype.ironcladWarden && skill.discipline == CrucibleSkillDiscipline.iron) ||
              (activeClass == SculptorClassArchetype.bloodAlchemist &&
                  (skill.discipline == CrucibleSkillDiscipline.sanguine ||
                      skill.discipline == CrucibleSkillDiscipline.mire)));
      if (inLane || inApex) {
        final int freeBase = isFreeStarterSkill(skill.id) ? 1 : 0;
        total += (skill.maxRank - freeBase).clamp(0, skill.maxRank);
      }
    }
    return total;
  }

  int _r(String id) => allSkills[id]?.rank ?? 0;

  double get passiveAtkMultiplier =>
      1.0 +
      (_r('passive_wrath_atk') * 0.06) +
      (_r('passive_wrath_frenzy') * 0.05) +
      (_r('passive_calamity_burn') * 0.05) +
      (_r('passive_calamity_inferno') * 0.06) +
      (_r('passive_bastion_aegis') * 0.04) +
      (_r('passive_res_leech') * 0.05) +
      (_r('passive_miasma_potency') * 0.05) +
      (_r('passive_apex_mastery') * 0.08);

  double get passiveHpMultiplier =>
      1.0 +
      (_r('passive_bastion_armor') * 0.06) +
      (_r('passive_vitae_heal') * 0.07) +
      (_r('passive_vitae_sanctuary') * 0.06) +
      (_r('passive_miasma_haste') * 0.06) +
      (_r('passive_apex_mastery') * 0.08);

  int get passiveBonusArmor =>
      (_r('passive_bastion_armor') * 20) +
      (_r('passive_bastion_aegis') * 25) +
      (_r('passive_vitae_sanctuary') * 15) +
      (_r('passive_apex_mastery') * 25);

  int get passiveBonusSpeed =>
      (_r('passive_calamity_burn') * 4) +
      (_r('passive_vitae_heal') * 4) +
      (_r('passive_res_dot') * 5) +
      (_r('passive_miasma_haste') * 4) +
      (_r('passive_apex_mastery') * 5);

  int get passiveStartingCinders =>
      (_r('passive_calamity_cinders') * 5) +
      (_r('passive_calamity_inferno') * 4) +
      (_r('passive_miasma_potency') * 5);

  double get passiveCritRateBonus =>
      (_r('passive_wrath_crit') * 0.05) +
      (_r('passive_res_dot') * 0.05) +
      (_r('passive_res_siphon') * 0.05);

  double get passiveCritDamageBonus =>
      (_r('passive_wrath_crit') * 0.10) + (_r('passive_wrath_frenzy') * 0.08);

  double get passiveLifestealBonus =>
      (_r('passive_res_leech') * 0.04) + (_r('passive_res_siphon') * 0.04);

  int get totalEarnedStatPoints => max(0, (sculptorLevel - 1) * statPointsPerLevel);
  int get totalAllocatedStatPoints => statVitality + statMight + statBulwark + statAgility;
  int get availableStatPoints => max(0, totalEarnedStatPoints - totalAllocatedStatPoints);
  int get allocatedBonusHp => statVitality * 35;
  int get allocatedBonusAtk => statMight * 8;
  int get allocatedBonusDef => statBulwark * 6;
  int get allocatedBonusSpeed => statAgility * 3;
  double get allocatedBonusCritRate => statAgility * 0.01;

  int requiredSculptorLevelForTier(int tier) {
    if (tier <= 1) return 1;
    if (tier == 2) return 2;
    if (tier == 3) return 4;
    return 6;
  }

  int requiredCastleTierForSkillTier(int tier) {
    if (tier <= 2) return 1;
    if (tier == 3) return 2;
    return 3;
  }

  CrucibleSkillNode? getConflictingExclusiveSkill(String skillId) {
    final skill = allSkills[skillId];
    final groupId = skill?.exclusiveGroupId;
    if (skill == null || groupId == null) return null;
    for (final other in allSkills.values) {
      if (other.id != skill.id && other.exclusiveGroupId == groupId && other.rank > 0) {
        return other;
      }
    }
    return null;
  }

  bool isSkillPrerequisiteMet(String skillId) {
    final skill = allSkills[skillId];
    if (skill == null) return false;
    if (getConflictingExclusiveSkill(skillId) != null) return false;

    final reqLv = requiredSculptorLevelForTier(skill.tier);
    final reqCastle = requiredCastleTierForSkillTier(skill.tier);
    if (sculptorLevel < reqLv || castleCrucibleTier < reqCastle) {
      return false;
    }

    // Apex Crown Finishers require 3 points spent anywhere or in discipline
    if (skill.branch == CrucibleSkillBranch.apex) {
      return totalPointsSpent >= 3;
    }

    // Branch points requirement (Tier 2 unlocks as soon as its Tier 1 starter is unlocked)
    if (skill.tier > 2 && getPointsSpentInBranch(skill.branch) < skill.requiredBranchPoints) {
      return false;
    }

    // Hybrid cross-branch point requirements (e.g., Blood Vortex requiring 2+ Blood & 2+ Plague)
    for (final entry in skill.requiredCrossBranchPoints.entries) {
      if (getPointsSpentInBranch(entry.key) < entry.value) {
        return false;
      }
    }

    // Specific predecessor skill must be unlocked (Rank 1+ for Tier 2, Rank 2+ for Tier 3+)
    if (skill.prerequisiteSkillId != null) {
      final prereq = allSkills[skill.prerequisiteSkillId];
      final minPrereqRank = skill.tier <= 2 ? 1 : 2;
      if (prereq == null || prereq.rank < minPrereqRank) {
        return false;
      }
    }

    return true;
  }

  String getPrerequisiteRequirementText(String skillId) {
    final skill = allSkills[skillId];
    if (skill == null) return '';

    final conflict = getConflictingExclusiveSkill(skillId);
    if (conflict != null) {
      return 'Locked by Path Choice: ${conflict.name} (Respec to switch)';
    }

    final List<String> missing = [];
    final reqLv = requiredSculptorLevelForTier(skill.tier);
    final reqCastle = requiredCastleTierForSkillTier(skill.tier);
    if (sculptorLevel < reqLv) {
      missing.add('Sculptor Lv. $reqLv (Now Lv. $sculptorLevel)');
    }
    if (castleCrucibleTier < reqCastle) {
      missing.add('Crucible Tier $reqCastle (Now T$castleCrucibleTier)');
    }

    if (skill.branch == CrucibleSkillBranch.apex) {
      if (totalPointsSpent < 3) {
        missing.add('3 pts in any branch ($totalPointsSpent/3)');
      }
      return missing.isEmpty ? 'Apex Crown Overdrive Unlocked!' : 'Requires: ${missing.join(' • ')}';
    }

    final branchName = skill.branch.name.toUpperCase();
    final ptsSpent = getPointsSpentInBranch(skill.branch);
    if (skill.tier > 2 && ptsSpent < skill.requiredBranchPoints && !skill.requiredCrossBranchPoints.containsKey(skill.branch)) {
      missing.add('${skill.requiredBranchPoints} pts in $branchName ($ptsSpent/${skill.requiredBranchPoints})');
    }

    for (final entry in skill.requiredCrossBranchPoints.entries) {
      final spent = getPointsSpentInBranch(entry.key);
      if (spent < entry.value) {
        missing.add('${entry.value}+ pts in ${entry.key.name.toUpperCase()} ($spent/${entry.value})');
      }
    }

    if (skill.prerequisiteSkillId != null) {
      final prereq = allSkills[skill.prerequisiteSkillId];
      final minPrereqRank = skill.tier <= 2 ? 1 : 2;
      if (prereq != null && prereq.rank < minPrereqRank) {
        missing.add('Rank $minPrereqRank in ${prereq.name}');
      }
    }

    return missing.isEmpty ? 'Prerequisites satisfied' : 'Requires: ${missing.join(' • ')}';
  }

  bool canUpgradeSkill(String skillId) {
    final skill = allSkills[skillId];
    if (skill == null) return false;
    if (availableSkillPoints <= 0) return false;
    if (!skill.canUpgrade) return false;
    return isSkillPrerequisiteMet(skillId);
  }

  bool isFreeStarterSkill(String skillId) {
    switch (activeClass) {
      case SculptorClassArchetype.ironcladWarden:
        return skillId == 'iron_slam';
      case SculptorClassArchetype.bloodAlchemist:
        return skillId == 'sanguine_rend';
      case SculptorClassArchetype.forgeBerserker:
        return skillId == 'ash_cleave';
    }
  }

  void switchSculptorClass(SculptorClassArchetype targetClass) {
    if (activeClass == targetClass) return;
    // Refund all invested SP across the old class first so zero SP is ever lost!
    respecAllPoints();
    for (final skill in allSkills.values) {
      skill.rank = 0;
    }
    activeClass = targetClass;
    for (int i = 0; i < equippedSkillIds.length; i++) {
      equippedSkillIds[i] = '';
    }
    switch (targetClass) {
      case SculptorClassArchetype.forgeBerserker:
        allSkills['ash_cleave']?.rank = 1;
        equippedSkillIds[0] = 'ash_cleave';
        break;
      case SculptorClassArchetype.ironcladWarden:
        allSkills['iron_slam']?.rank = 1;
        equippedSkillIds[0] = 'iron_slam';
        break;
      case SculptorClassArchetype.bloodAlchemist:
        allSkills['sanguine_rend']?.rank = 1;
        equippedSkillIds[0] = 'sanguine_rend';
        break;
    }
    remainingCooldowns.clear();
  }

  bool allocateStatPoint(String statKey) {
    if (availableStatPoints <= 0) return false;
    switch (statKey) {
      case 'vitality':
        statVitality++;
        return true;
      case 'might':
        statMight++;
        return true;
      case 'bulwark':
        statBulwark++;
        return true;
      case 'agility':
        statAgility++;
        return true;
      default:
        return false;
    }
  }

  void resetStatPoints() {
    statVitality = 0;
    statMight = 0;
    statBulwark = 0;
    statAgility = 0;
  }

  void respecAllPoints() {
    int refunded = 0;
    for (final skill in allSkills.values) {
      final int baseRank = isFreeStarterSkill(skill.id) ? 1 : 0;
      if (skill.rank > baseRank) {
        refunded += (skill.rank - baseRank);
        skill.rank = baseRank;
      }
    }
    availableSkillPoints += refunded;
    resetStatPoints();
    remainingCooldowns.clear();
  }

  bool upgradeSkill(String skillId) {
    final skill = allSkills[skillId];
    if (skill == null) return false;
    if (availableSkillPoints <= 0) return false;
    if (!skill.canUpgrade) return false;
    if (!isSkillPrerequisiteMet(skillId)) return false;

    skill.rank++;
    availableSkillPoints--;
    return true;
  }


  // ==========================================
  // 3-BRANCH ARCHETYPE & KEYSTONE PASSIVES
  // ==========================================
  int getPointsSpentInBranch(CrucibleSkillBranch branch) {
    int total = 0;
    for (final skill in allSkills.values) {
      if (skill.branch == branch) {
        final int baseRank = isFreeStarterSkill(skill.id) ? 1 : 0;
        if (skill.rank > baseRank) {
          total += (skill.rank - baseRank);
        }
      }
    }
    return total;
  }

  int get wrathPointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.wrath);
  int get bastionPointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.bastion);
  int get resonancePointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.resonance);
  int get miasmaPointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.miasma);
  int get vitaePointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.vitae);
  int get calamityPointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.calamity);
  int get apexPointsSpent => getPointsSpentInBranch(CrucibleSkillBranch.apex);

  bool get isMoltenOverdriveActive => wrathPointsSpent >= 3;
  bool get isSlagFortressActive => bastionPointsSpent >= 3;
  bool get isCrucibleSymbiosisActive => resonancePointsSpent >= 3;
  bool get isPlagueContagionActive => miasmaPointsSpent >= 3;
  bool get isFontOfRebirthActive => vitaePointsSpent >= 3;
  bool get isSeismicCataclysmActive => calamityPointsSpent >= 3;

  List<CrucibleSkillNode> getSkillsForBranch(CrucibleSkillBranch branch) {
    final list = allSkills.values.where((s) => s.branch == branch).toList();
    list.sort((a, b) {
      final tierCmp = a.tier.compareTo(b.tier);
      if (tierCmp != 0) return tierCmp;
      if (a.isPassive != b.isPassive) return a.isPassive ? -1 : 1;
      return a.cinderCost.compareTo(b.cinderCost);
    });
    return list;
  }

  List<CrucibleSkillNode> getSkillsForDiscipline(CrucibleSkillDiscipline discipline) {
    return allSkills.values.where((s) => s.discipline == discipline).toList();
  }

  // ==========================================
  // REAL-TIME / TURN COOLDOWN TRACKING SYSTEM
  // ==========================================
  final Map<String, double> remainingCooldowns = {};

  double getCooldownRemaining(String skillId) {
    return remainingCooldowns[skillId] ?? 0.0;
  }

  double getCooldownRemainingForSlot(int slotIndex) {
    final skill = getSkillInSlot(slotIndex);
    if (skill == null) return 0.0;
    return getCooldownRemaining(skill.id);
  }

  void startCooldown(String skillId, double seconds) {
    if (seconds > 0.0) {
      remainingCooldowns[skillId] = seconds;
    }
  }

  void updateCooldowns(double deltaSeconds) {
    if (remainingCooldowns.isEmpty) return;
    final keys = remainingCooldowns.keys.toList();
    for (final key in keys) {
      final cur = remainingCooldowns[key] ?? 0.0;
      final next = cur - deltaSeconds;
      if (next <= 0.01) {
        remainingCooldowns.remove(key);
      } else {
        remainingCooldowns[key] = next;
      }
    }
  }

  void resetAllCooldowns() {
    remainingCooldowns.clear();
  }

  CrucibleSkillNode? findSkillForAction(String actionType) {
    for (final skill in allSkills.values) {
      if (skill.actionType == actionType) return skill;
    }
    // Prefix & Finisher fuzzy matching
    for (final skill in allSkills.values) {
      if (actionType.startsWith(skill.actionType) || skill.actionType.startsWith(actionType)) {
        return skill;
      }
    }
    if (actionType.contains('pyre') ||
        actionType.contains('cataclysmic') ||
        actionType.contains('apex') ||
        actionType.contains('wrath') ||
        actionType.contains('spore') ||
        actionType.contains('exsanguination')) {
      return getSkillInSlot(4);
    }
    if (actionType == 'cleave' || actionType == 'forge_cleave' || actionType == 'slam' || actionType == 'rend' || actionType == 'touch') {
      return getSkillInSlot(0);
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    final Map<String, int> ranks = {};
    for (final entry in allSkills.entries) {
      if (entry.value.rank > 0) {
        ranks[entry.key] = entry.value.rank;
      }
    }
    return {
      'activeClass': activeClass.name,
      'activeGender': activeGender.name,
      'sculptorLevel': sculptorLevel,
      'sculptorXp': sculptorXp,
      'availableSkillPoints': availableSkillPoints,
      'castleCrucibleTier': castleCrucibleTier,
      'statVitality': statVitality,
      'statMight': statMight,
      'statBulwark': statBulwark,
      'statAgility': statAgility,
      'equippedSkillIds': List<String>.from(equippedSkillIds),
      'skillRanks': ranks,
    };
  }

  void loadFromJson(Map<String, dynamic> json) {
    final classStr = json['activeClass'] as String?;
    final matchedClass = SculptorClassArchetype.values
        .where((c) => c.name == classStr)
        .firstOrNull;
    if (matchedClass != null) {
      activeClass = matchedClass;
    }
    final genderStr = json['activeGender'] as String?;
    final matchedGender = SculptorGender.values
        .where((g) => g.name == genderStr)
        .firstOrNull;
    if (matchedGender != null) {
      activeGender = matchedGender;
    }

    sculptorLevel = (json['sculptorLevel'] as num?)?.toInt() ?? 1;
    sculptorXp = (json['sculptorXp'] as num?)?.toInt() ?? 0;
    availableSkillPoints = (json['availableSkillPoints'] as num?)?.toInt() ?? 0;
    castleCrucibleTier = (json['castleCrucibleTier'] as num?)?.toInt() ?? 1;
    statVitality = (json['statVitality'] as num?)?.toInt() ?? 0;
    statMight = (json['statMight'] as num?)?.toInt() ?? 0;
    statBulwark = (json['statBulwark'] as num?)?.toInt() ?? 0;
    statAgility = (json['statAgility'] as num?)?.toInt() ?? 0;

    final rawEquipped = json['equippedSkillIds'] as List<dynamic>?;
    if (rawEquipped != null) {
      for (int i = 0; i < equippedSkillIds.length; i++) {
        equippedSkillIds[i] = i < rawEquipped.length ? rawEquipped[i].toString() : '';
      }
    }

    final rawRanks = json['skillRanks'] as Map<String, dynamic>?;
    if (rawRanks != null) {
      for (final skill in allSkills.values) {
        skill.rank = 0;
      }
      rawRanks.forEach((id, val) {
        final node = allSkills[id];
        if (node != null && val is num) {
          node.rank = val.toInt().clamp(0, node.maxRank);
        }
      });
    }
  }
}

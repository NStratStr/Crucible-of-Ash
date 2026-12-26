import 'dart:math';

/// Grid footprint sizing
enum UnitFootprint {
  single1x1,
  horizontal1x2,
  vertical2x1,
  quadColossus2x2,
  worldTitan3x2,
}

/// Geometric area-of-effect and targeting vectors
enum TargetPattern {
  singleTarget,
  reachMidToFront,
  piercingColumnSkewer,
  tShapedCleave,
  stAshlarCross,
  horizontalRowScythe,
  flankShadowLeap,
}

/// Attack Trajectory for Line of Sight & Cover calculations (Rank & Rite Spec Sec 1 & Sec 3)
enum AttackTrajectory {
  directPhysical, // Direct frontal attack: targets Frontline first, blocked by Cover
  lobbedMagic,    // Arc / Magic: can target any coordinate (ignores frontline LoS and Vanguard cover)
  flanking,       // Originates from same row: ignores Vanguard Cover
}

/// Visual combat action event dispatched by the simulation engine
class SpatialActionEvent {
  final String id;
  final String attackerId;
  final String attackerName;
  final String skillName;
  final String targetId;
  final String targetName;
  final int damage;
  final bool isCrit;
  final bool isHeal;
  final int healAmount;
  final String? healTargetId;
  final int bleedStacks;
  final bool isPlayerAttacker;
  final TargetPattern pattern;
  final List<GridNode> affectedNodes;
  final Map<String, int> secondaryTargetHits; // targetId -> damage dealt
  final int timestampMs;
  final bool isSignatureSkill;
  final bool isHolyOrMagic;
  final String? graftedTraitProc;
  final bool isAssistStrike;
  final String? assistAttackerName;
  final String? assistAttackerId;
  final bool isKnockback;
  final bool isWallSplat;
  final bool isUnitCollision;
  final String? collidedWithUnitName;
  final bool isInterrupt;
  final String? interruptedSkillName;

  const SpatialActionEvent({
    required this.id,
    required this.attackerId,
    required this.attackerName,
    required this.skillName,
    required this.targetId,
    required this.targetName,
    required this.damage,
    this.isCrit = false,
    this.isHeal = false,
    this.healAmount = 0,
    this.healTargetId,
    this.bleedStacks = 0,
    required this.isPlayerAttacker,
    this.pattern = TargetPattern.singleTarget,
    this.affectedNodes = const [],
    this.secondaryTargetHits = const {},
    required this.timestampMs,
    this.isSignatureSkill = false,
    this.isHolyOrMagic = false,
    this.graftedTraitProc,
    this.isAssistStrike = false,
    this.assistAttackerName,
    this.assistAttackerId,
    this.isKnockback = false,
    this.isWallSplat = false,
    this.isUnitCollision = false,
    this.collidedWithUnitName,
    this.isInterrupt = false,
    this.interruptedSkillName,
  });
}

/// Dynamic grid node representation on the 3-Row (0=Front, 1=Mid, 2=Back) x 5-Column (0..4) plane
class GridNode {
  final int column; // 0 to 4
  final int row;    // 0 = Front, 1 = Mid, 2 = Back
  final String? occupantUnitId;

  const GridNode({
    required this.column,
    required this.row,
    this.occupantUnitId,
  });

  GridNode copyWith({int? column, int? row, String? occupantUnitId}) {
    return GridNode(
      column: column ?? this.column,
      row: row ?? this.row,
      occupantUnitId: occupantUnitId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridNode && runtimeType == other.runtimeType && column == other.column && row == other.row;

  @override
  int get hashCode => column.hashCode ^ row.hashCode;

  @override
  String toString() => 'GridNode(col: $column, row: $row, occupant: $occupantUnitId)';
}

/// Dynamic Combat Card in Hand
class SpatialCombatCard {
  final String id;
  final String name;
  final int focusCost;
  final String description;
  final TargetPattern pattern;
  final double damageMultiplier;
  final int armorShredPercent;
  final int bleedStacks;
  final bool exhaustsOnCast;

  const SpatialCombatCard({
    required this.id,
    required this.name,
    required this.focusCost,
    required this.description,
    required this.pattern,
    this.damageMultiplier = 1.0,
    this.armorShredPercent = 0,
    this.bleedStacks = 0,
    this.exhaustsOnCast = false,
  });

  String get assetPath {
    if (id == 'phalanx_intercept' || id == 'stand_resolute' || id == 'iron_bulwark' || id == 'sanguine_ward') {
      return 'assets/images/Spells/Ash Armour.jpg';
    }
    if (id == 'searing_brand' || id == 'smite_the_wicked') {
      return 'assets/images/Spells/Sunburst - Tier 1 Spell no text.png';
    }
    if (id == 'smite_the_calcified' || id == 'exsanguinating_strike' || id == 'disrupting_cleave') {
      return 'assets/images/Spells/Soul Shatter.jpg';
    }
    if (id == 'sun_ashlar_wrath' || id == 'sun_king_cataclysm') {
      return 'assets/images/Spells/Sunburst - Tier 1 Spell.png';
    }
    if (id == 'revive_vitae' || id == 'sanguine_revival' || id == 'rebind_flesh') {
      return 'assets/images/Spells/Sanguine Re-Summon.png';
    }
    if (id == 'sanguine_siphon' || id == 'siphon_vitality' || id == 'rend_flesh' || id == 'feast_of_ruin') {
      return 'assets/images/Spells/Sanguine Siphon.jpg';
    }
    if (id == 'vitae_eruption' || id == 'corpse_burst' || id == 'virulent_cascade') {
      return 'assets/images/Spells/Vitae Erution - Tier 1 no txt.png';
    }
    if (id == 'stoke_the_embers' || id == 'retributive_stride' || id == 'quicken' || id == 'unravel_hex' || id == 'echoing_hourglass' || id == 'blood_boil') {
      return 'assets/images/Spells/Attack_spell_magic_circle.png';
    }
    return 'assets/images/Spells/Attack_spell_magic_circle.png';
  }
}

/// Intent Telegraph for live combat anticipation
class SpatialTelegraphIntent {
  final String id;
  final String skillName;
  final TargetPattern pattern;
  final int originCol;
  final int originRow;
  final List<GridNode> targetNodes;
  final int triggerTick;
  final int totalWindupTicks;
  final int rawDamage;

  const SpatialTelegraphIntent({
    required this.id,
    required this.skillName,
    required this.pattern,
    required this.originCol,
    required this.originRow,
    required this.targetNodes,
    required this.triggerTick,
    required this.totalWindupTicks,
    required this.rawDamage,
  });

  String get targetSummary => '${pattern.name} (${targetNodes.length} tiles)';
}

/// Tactical Unit Archetype determining posture adaptation
enum UnitArchetype {
  vanguardMelee, // Melee frontline tank/brawler (Iron Footman, Valeria)
  reachMidline,  // Flayer/spear/rogue (Sanguine Blade)
  backlineCaster, // Mage/healer/artificer (Sun-Smith, Cinder Witch)
  colossusBehemoth, // Multi-node boss (Gorgoroth)
}

/// Physical Row Depth relative to clash line
enum RowDepth {
  front, // Row 0: Direct clash
  mid,   // Row 1: Advancing / reach depth
  back,  // Row 2: Rearguard / distant depth
}

/// Stance Mastery Types (Tabletop Positional Conditions)
enum StanceType {
  none,
  holdTheLine,       // Vanguard: 2 cycles stationary in Frontline -> +30% Armor & lateral cleave
  flankingMomentum,  // Skirmisher: reposition or hit bleeding target -> +40% Crit, 2 Bleed, 3000 AP refund
  aethericAlignment, // Mage: safe Backline casting -> piercing column hit + 1 Global Focus
  sanctifiedHearth,  // Support: clustered allies -> 3% HP regen aura + cleanse
}

/// Extended Spatial Unit State for 30 Hz deterministic simulation loop
class CombatUnitState {
  final String id;
  final String name;
  final String templateId;
  final bool isPlayer;
  final UnitFootprint footprint;
  final UnitArchetype archetype;
  List<GridNode> occupiedNodes;
  final bool isDisplacementImmune;
  final int moveRange;
  int level;
  int currentAp; // 0 to 10,000 threshold (Turn Meter / Action Point)
  int get currentTm => currentAp;
  set currentTm(int val) => currentAp = val;

  /// Petrified Stone Plinth state (Rank & Rite Spec Sec 5)
  /// At 0 HP, unit petrifies into a solid stone obstacle with 3 durability hits.
  bool isPetrifiedPlinth;
  int plinthDurability; // 3 hits durability until shattered
  bool isShattered; // True when plinth durability reaches 0
  int maxHp;
  int hp;
  int maxArmor;
  int armor;
  int attack;
  int speed;
  int bleedStacks;
  int poisonStacks; // DoT Nature: deals true damage/sec; decays ATK & SPD by 2% per stack
  int burnDuration; // in ticks (30 ticks = 1 sec)
  int freezeDuration; // in ticks (hard CC: cannot act, physical hits shatter for 15% max HP bonus damage)
  int stunDuration; // in ticks (freezes AP, drains 25% on apply)
  int vulnerableDuration; // in ticks (+25% incoming damage)
  int hasteDuration; // in ticks (+35% base Speed)
  int aegisShield; // absorbs damage before HP
  int reviveCount; // tracking Soul Fracture (-20% max HP per revive)
  int? baseMaxHp; // original baseline Max HP prior to Soul Fractures
  int invulnerabilityTicks; // grace window after revive (e.g., 6 ticks = 0.2s)
  bool get isInvulnerable => invulnerabilityTicks > 0;
  int ultimateGauge; // 0 to 100%
  int ultimateCooldown; // 0 = Ultimate Burst Ready! Turn-based cooldown (active at battle start)
  bool get isUltimateReady => ultimateCooldown <= 0;
  /// Crucible Cinders resource (0 to 100) for the Ash Sculptor commander abilities
  int crucibleCinders;
  bool isAshSculptor;
  bool get isCinderStrikeReady => true;
  bool get isSunderingBrandReady => crucibleCinders >= 30;
  bool get isObsidianBastionReady => crucibleCinders >= 25;
  bool get isCataclysmicPyreReady => crucibleCinders >= 80;
  int shieldAppliedMs; // timestamp when aegisShield was applied (for one-shot spell animation -> static overlay transition)
  bool isSlagCarapaceActive;
  SpatialTelegraphIntent? pendingIntent;

  // Boss Stagger & Break Bar Mechanics
  int maxStagger;
  int stagger;
  bool isStaggered;
  int staggerDurationTicks;
  bool get hasBreakBar => maxStagger > 0;
  double get staggerFraction => maxStagger > 0 ? (stagger / maxStagger).clamp(0.0, 1.0) : 0.0;

  // Malakor Kinetic Bastion Mechanics
  bool isKineticBastionActive;
  int kineticBastionCharges;
  int maxKineticBastionCharges;
  bool get hasKineticBastion => isKineticBastionActive;
  void addKineticCharge([int amount = 1]) {
    kineticBastionCharges = (kineticBastionCharges + amount).clamp(0, maxKineticBastionCharges);
  }
  void dischargeKineticCharges() {
    kineticBastionCharges = 0;
  }

  // Morvath Necrotic Mire & Plague Feast Mechanics
  bool isNecroticMireActive;
  bool isChannelingPlagueFeast;

  String? customAssetPath;
  final String? nativeTraitId;
  final String? graftedTraitId;
  final List<String> chiseledTraitIds;
  StanceType activeStance;
  int consecutiveTurnsStationary;
  bool hasStanceBonusReady;
  bool movedSinceLastTurn;
  int actionCycleCount;
  int signatureCooldown; // 0 = Signature Skill Ready! Fires every 3rd action cycle (2 basic -> 1 skill)
  bool get isSignatureReady => signatureCooldown <= 0;

  // Armature Relic Gear Bonuses (GDD §7.3)
  double critRateBonus; // Weapon Edge / Catalyst Tip
  double critDamageBonus; // Weapon Edge / Catalyst Tip
  double armorPenetrationBonus; // Armor Piercing
  double apRateMultiplier; // Kinetic Gyro / Piston Joint AP accumulation rate
  double ultimateChargeBonus; // Ultimate / Focus generation
  double lifestealBonus; // Sanguine Lifesteal on strike
  int bonusCinderPerAttack; // Bonus Cinder generated per basic attack (Relic Set / Sub-stat)
  double bonusAoeDamage; // Bonus AoE Skill DMG from Pyrebound set / sub-stats
  double bonusHealShieldPotency; // Bonus Heal & Aegis Shield potency from Sanctified set / sub-stats
  double damageReductionMultiplier;

  CombatUnitState({
    required this.id,
    required this.name,
    required this.templateId,
    required this.isPlayer,
    required this.footprint,
    this.archetype = UnitArchetype.vanguardMelee,
    required this.occupiedNodes,
    bool? isDisplacementImmune,
    this.moveRange = 1,
    this.damageReductionMultiplier = 1.0,
    this.level = 10,
    this.currentAp = 0,
    required this.maxHp,
    required this.hp,
    required this.maxArmor,
    required this.armor,
    required this.attack,
    required this.speed,
    this.bleedStacks = 0,
    this.poisonStacks = 0,
    this.burnDuration = 0,
    this.freezeDuration = 0,
    this.stunDuration = 0,
    this.vulnerableDuration = 0,
    this.hasteDuration = 0,
    this.aegisShield = 0,
    this.reviveCount = 0,
    int? baseMaxHp,
    this.invulnerabilityTicks = 0,
    this.ultimateGauge = 100,
    this.ultimateCooldown = 0,
    this.crucibleCinders = 15,
    this.isAshSculptor = false,
    this.shieldAppliedMs = 0,
    this.isSlagCarapaceActive = false,
    this.maxStagger = 0,
    int? stagger,
    this.isStaggered = false,
    this.staggerDurationTicks = 0,
    this.isKineticBastionActive = false,
    this.kineticBastionCharges = 0,
    this.maxKineticBastionCharges = 5,
    this.isNecroticMireActive = false,
    this.isChannelingPlagueFeast = false,
    this.isPetrifiedPlinth = false,
    this.plinthDurability = 3,
    this.isShattered = false,
    this.pendingIntent,
    StanceType? activeStance,
    this.customAssetPath,
    this.nativeTraitId,
    this.graftedTraitId,
    List<String>? chiseledTraitIds,
    this.consecutiveTurnsStationary = 0,
    this.hasStanceBonusReady = false,
    this.movedSinceLastTurn = false,
    this.actionCycleCount = 0,
    this.signatureCooldown = 0,
    this.critRateBonus = 0.0,
    this.critDamageBonus = 0.0,
    this.armorPenetrationBonus = 0.0,
    this.apRateMultiplier = 1.0,
    this.ultimateChargeBonus = 0.0,
    this.lifestealBonus = 0.0,
    this.bonusCinderPerAttack = 0,
    this.bonusAoeDamage = 0.0,
    this.bonusHealShieldPotency = 0.0,
  })  : stagger = stagger ?? maxStagger,
        baseMaxHp = baseMaxHp ?? maxHp,
        chiseledTraitIds = chiseledTraitIds != null ? List<String>.from(chiseledTraitIds) : [],
        isDisplacementImmune = isDisplacementImmune ?? (footprint != UnitFootprint.single1x1),
        activeStance = activeStance ?? _defaultStanceForArchetype(archetype);

  static StanceType _defaultStanceForArchetype(UnitArchetype archetype) {
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return StanceType.holdTheLine;
      case UnitArchetype.reachMidline:
        return StanceType.flankingMomentum;
      case UnitArchetype.backlineCaster:
        return StanceType.aethericAlignment;
      case UnitArchetype.colossusBehemoth:
        return StanceType.none;
    }
  }

  /// Current physical row depth (0=front, 1=mid, 2=back)
  RowDepth get currentDepth {
    if (occupiedNodes.isEmpty) return RowDepth.front;
    final row = occupiedNodes.first.row;
    if (row == 0) return RowDepth.front;
    if (row == 1) return RowDepth.mid;
    return RowDepth.back;
  }

  /// Archetype combat role label (grid row no longer swaps or nerfs companion kits)
  String get postureLabel {
    if (isAshSculptor) return 'Sovereign Commander';
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Vanguard Bulwark (100% Kit)';
      case UnitArchetype.reachMidline:
        return 'Skirmisher Striker (100% Kit)';
      case UnitArchetype.backlineCaster:
        return 'Arcane Channeler (100% Kit)';
      case UnitArchetype.colossusBehemoth:
        return 'Colossus Titan';
    }
  }

  /// Clean player-facing archetype role title (never raw enum camelCase)
  String get friendlyArchetypeLabel {
    if (isAshSculptor) return 'Crucible Commander';
    final pName = retinuePassiveName;
    if (isPlayer) {
      switch (pName) {
        case 'Bulwark Oath':
          return 'Frontline Tank';
        case "Stalker's Edge":
          return 'Crit Striker';
        case 'Siege Resonator':
          return 'Siege Marksman';
        case 'Sanctified Censer':
          return 'Combat Cleric';
        case 'Bloodhound Frenzy':
          return 'Pack Executor';
        case 'Vitae Conduit':
          return 'Blood Siphoner';
      }
    }
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Frontline Vanguard';
      case UnitArchetype.reachMidline:
        return 'Midline Skirmisher';
      case UnitArchetype.backlineCaster:
        return 'Backline Caster';
      case UnitArchetype.colossusBehemoth:
        return 'Colossus Boss';
    }
  }

  /// Plain-English explanation of how this unit participates and helps in combat
  String get combatRoleHowItHelps {
    if (isAshSculptor) {
      return 'Auto-strikes at 100% Timeline to generate 🔥 Cinders; cast your equipped Skills [1–5] below anytime.';
    }
    if (!isPlayer) {
      if (archetype == UnitArchetype.colossusBehemoth) {
        return '2x2 Boss Titan: Deplete its Armor & Stagger Break Bar with heavy skills to expose +50% Stagger damage!';
      }
      return 'Acts at 100% Timeline ($effectiveSpeed SPD) and unleashes ★ $signatureSkillName every 3rd turn.';
    }
    switch (retinuePassiveName) {
      case 'Bulwark Oath':
        return 'Auto-attacks on Timeline, blocks enemy column attacks when placed in Front row, and buffs squad defense.';
      case "Stalker's Edge":
        return 'Fast auto-striker that boosts your Crit Chance, feeds extra 🔥 Cinders on crits, and detonates Bleeds.';
      case 'Siege Resonator':
        return 'Ranged marksman that pierces rows, shreds enemy Armor, and amplifies all Ash Sculptor Skill/AoE damage.';
      case 'Sanctified Censer':
        return 'Support cleric that heals your lowest-HP ally on every turn and boosts all Shield & Healing effects.';
      case 'Bloodhound Frenzy':
        return 'Aggressive hunter that inflicts Bleed on hit and boosts squad damage by +25% against foes below 50% HP.';
      case 'Vitae Conduit':
        return 'Sanguine caster that grants the Sculptor +18% Lifesteal, feeds 🔥 Cinders on Bleed, and drains enemy HP.';
      default:
        return 'Fights automatically at 100% Timeline, grants an always-on Aura, and fires ★ $signatureSkillName.';
    }
  }

  /// Short scannable Signature Skill summary for live HUD companion cards
  String get signatureShortEffect {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('vladislav')) return '160% Cleave, 2 Bleed & 35% Lifesteal';
    if (key.contains('valeria')) return '145% Strike, -25% Armor & +25 Squad Shield';
    if (key.contains('malakor')) return '160% Holy DMG, Burn & Vulnerable';
    if (key.contains('morrigan')) return '145% Blight, 3 Poison & Vulnerable';
    if (key.contains('iron_footman') || key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut') || key.contains('dreadnought')) {
      return '1.5s Stun, Heavy Stagger & +40 Shield';
    }
    if (key.contains('sanguine_blade') || key.contains('duelist') || key.contains('flayer')) {
      return '185% Crit, Detonates Bleed & +12🔥';
    }
    if (key.contains('arbalest') || key.contains('marksman') || key.contains('archer')) {
      return 'Row Pierce, -35% Armor & Vulnerable';
    }
    if (key.contains('hound') || key.contains('cerberus') || key.contains('warhound')) {
      return '165% Execute (<50% HP), 3 Bleed & Haste';
    }
    if (key.contains('sun_smith') || key.contains('cleric') || key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      return '130% Holy, +45 Squad Heal & +30 Shield';
    }
    if (key.contains('cinder_witch') || key.contains('scribe') || key.contains('sorcerer') || key.contains('archon') || key.contains('occultist') || key.contains('blood_initiate')) {
      return '155% Siphon, +45 Ally Heal & +8🔥';
    }
    return '150% Power Signature Strike';
  }

  /// Always-on Retinue Passive Name granted while this companion is alive
  String get retinuePassiveName {
    if (isAshSculptor) return 'Crucible Sovereign';
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}_${name.toLowerCase()}';
    if (key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut') || key.contains('dreadnought') || key.contains('valeria')) {
      return 'Bulwark Oath';
    }
    if (key.contains('duelist') || key.contains('sanguine_blade') || key.contains('flayer')) {
      return "Stalker's Edge";
    }
    if (key.contains('arbalest') || key.contains('marksman') || key.contains('archer')) {
      return 'Siege Resonator';
    }
    if (key.contains('sun_smith') || key.contains('cleric') || key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      return 'Sanctified Censer';
    }
    if (key.contains('hound') || key.contains('cerberus') || key.contains('warhound') || key.contains('reaver')) {
      return 'Bloodhound Frenzy';
    }
    if (key.contains('cinder_witch') || key.contains('scribe') || key.contains('sorcerer') || key.contains('archon') || key.contains('blood_initiate')) {
      return 'Vitae Conduit';
    }
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Bulwark Oath';
      case UnitArchetype.reachMidline:
        return "Stalker's Edge";
      case UnitArchetype.backlineCaster:
        return 'Vitae Conduit';
      case UnitArchetype.colossusBehemoth:
        return 'Titan Presence';
    }
  }

  /// Concise Retinue Passive summary for tooltips & deployment cards
  String get retinuePassiveSummary {
    if (isAshSculptor) return 'Commands Cinder Skills & Retinue Signatures';
    final pName = retinuePassiveName;
    switch (pName) {
      case 'Bulwark Oath':
        return '+25 Squad Armor & -15% Damage Taken';
      case "Stalker's Edge":
        return '+15% Crit Chance & +4 Cinders on Crit';
      case 'Siege Resonator':
        return '+20% Skill/AoE DMG & -12 Armor Shred';
      case 'Sanctified Censer':
        return 'Heals lowest ally on turn & +20% Heal/Aegis';
      case 'Bloodhound Frenzy':
        return '+25% DMG vs <50% HP & +1 Bleed on hit';
      case 'Vitae Conduit':
        return '+18% Sculptor Lifesteal & +3 Cinders on Bleed';
      default:
        return 'Empowers the Ash Sculptor & Squad';
    }
  }

  /// GDD Sec 3.1 & 7.1: Effective Health (EHP) calculation for sudden death tiebreaking
  double get ehp => hp * (1.0 + armor / 100.0);

  bool get isAlive => hp > 0 && !isPetrifiedPlinth;
  bool get isDowned => hp <= 0 || isPetrifiedPlinth;
  bool get isSolidObstacle => isPetrifiedPlinth && !isShattered;
  bool get isTurnReady => currentAp >= 10000;
  bool get isStunned => stunDuration > 0;
  bool get isFrozen => freezeDuration > 0;
  bool get isBurning => burnDuration > 0;
  bool get isPoisoned => poisonStacks > 0;
  bool get hasBleed => bleedStacks > 0;
  bool get isVulnerable => vulnerableDuration > 0;
  bool get isHasted => hasteDuration > 0;

  /// Effective Attack after Poison decay (2% per stack, up to 30% reduction at 15 stacks)
  int get effectiveAttack {
    final penalty = (poisonStacks * 0.02).clamp(0.0, 0.40);
    return max(1, (attack * (1.0 - penalty)).round());
  }

  /// Effective Speed factoring Poison decay (-2%/stack), Haste (+35%), and Kinetic Gyro AP rate
  int get effectiveSpeed {
    double mult = 1.0;
    if (isHasted) mult += 0.35;
    final penalty = (poisonStacks * 0.02).clamp(0.0, 0.40);
    mult -= penalty;
    mult *= apRateMultiplier;
    return max(1, (speed * mult).round());
  }

  /// Reposition Action Cost (Rank & Rite Spec Sec 2)
  /// 1-tile shift costs 25% TM (2,500 AP), resetting unit TM to 7,500 so unit acts again soon.
  static const int moveApCost = 2500;
  static const int moveRetainedTm = 7500;
  bool get canAffordMovement => currentAp >= moveApCost;

  /// Checks if unit can move to target coordinates based on its moveRange and AP cost
  bool canMoveTo(int targetCol, int targetRow, {bool ignoreApCost = false}) {
    if (isDisplacementImmune) return false;
    if (!ignoreApCost && currentAp < moveApCost) return false;
    if (targetCol < 0 || targetCol > 2 || targetRow < 0 || targetRow > 2) return false;
    if (occupiedNodes.isEmpty) {
      return ignoreApCost; // In pre-battle deployment, unplaced units can be freely deployed onto any tile!
    }
    final anchor = occupiedNodes.first;
    if (anchor.column == targetCol && anchor.row == targetRow) return false;
    if (ignoreApCost) return true; // Free placement across squad grid in pre-battle deployment
    final colDist = (targetCol - anchor.column).abs();
    final rowDist = (targetRow - anchor.row).abs();
    final dist = max(colDist, rowDist);
    return dist > 0 && dist <= moveRange;
  }

  /// Repositions unit to new target nodes with 50% AP cost
  bool repositionTo(List<GridNode> newNodes, {int apPenalty = moveApCost}) {
    if (isDisplacementImmune || currentAp < apPenalty) return false;
    occupiedNodes.clear();
    occupiedNodes.addAll(newNodes);
    if (apPenalty == moveApCost && currentAp >= 10000) {
      currentAp = moveRetainedTm; // Reset to 7,500 TM per Rank & Rite Sec 2
    } else {
      currentAp = max(0, currentAp - apPenalty);
    }
    movedSinceLastTurn = true;
    consecutiveTurnsStationary = 0;
    if (activeStance == StanceType.holdTheLine) {
      hasStanceBonusReady = false;
    } else if (activeStance == StanceType.flankingMomentum) {
      hasStanceBonusReady = true; // Repositioning immediately triggers Flanking Momentum!
    }
    return true;
  }

  /// High-resolution miniature cutout asset path matching Dark Fantasy art roster
  String get assetPath {
    if (isAshSculptor || id == 'ash_sculptor' || templateId == 'ash_sculptor' || templateId.contains('sculptor') || name.contains('Sculptor')) {
      if (customAssetPath != null && customAssetPath!.isNotEmpty && !customAssetPath!.contains('ash_sculptor_idle.png')) {
        return customAssetPath!;
      }
      return 'assets/images/sculptors/forge_berserker_male.png';
    }
    if (customAssetPath != null && customAssetPath!.isNotEmpty) {
      return customAssetPath!;
    }
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('gorgoroth') || key.contains('chapter_titan') || key.contains('world_titan')) {
      return 'assets/images/gorgoroth_the_flayed.png';
    }
    if (key.contains('huskarl') || key.contains('rotting_husk') || key.contains('ash_raider')) {
      return 'assets/images/ashen_huskarl.png';
    }
    if (key.contains('ashfire_skirmisher')) {
      return 'assets/images/ashfire_skirmisher.png';
    }
    if (key.contains('pyre_sentry')) {
      return 'assets/images/pyre_sentry_arbalest.png';
    }
    if (key.contains('ash_sculptor') || key.contains('grave_warden')) {
      return 'assets/images/ash_sculptor_idle.png';
    }
    if (key.contains('duelist') || key.contains('grave_duelist')) {
      return 'assets/images/grave_duelist.png';
    }
    if (key.contains('vladislav')) {
      return 'assets/images/Crypt Stalkers/lord_vladislav_g1.png';
    }
    if (key.contains('tombstone_sentinel') || key.contains('sentinel')) {
      return isPlayer ? 'assets/images/iron_footman_idle.png' : 'assets/images/Crypt Stalkers/CRY-01-VAN-G1 Tombstone Sentinel.png';
    }
    if (key.contains('ossuary_juggernaut') || key.contains('juggernaut')) {
      return 'assets/images/Crypt Stalkers/CRY-01-VAN-G3 Ossuary Juggernaut.png';
    }
    if (key.contains('blood_scribe') || key.contains('scribe')) {
      return 'assets/images/Crypt Stalkers/CRY-04-MAG-G1 Blood Scribe.png';
    }
    if (key.contains('sanguine_sorcerer') || key.contains('sorcerer')) {
      return 'assets/images/Crypt Stalkers/CRY-04-MAG-G3 Sanguine Sorcerer.png';
    }
    if (key.contains('sanguine_archon') || key.contains('archon')) {
      return 'assets/images/Crypt Stalkers/CRY-04-MAG-G6 Sanguine Archon.png';
    }
    if (key.contains('blood_alchemist') || key.contains('alchemist')) {
      return 'assets/images/Crypt Stalkers/CRY-05-SUP-G1 Blood Alchemist.png';
    }
    if (key.contains('sanguine_priestess') || key.contains('priestess')) {
      return 'assets/images/Crypt Stalkers/CRY-05-SUP-G3 Saunguine Priestess.png';
    }
    if (key.contains('sanguine_matron') || key.contains('matron')) {
      return 'assets/images/Crypt Stalkers/CRY-05-SUP-G6 Saunguine Matron.png';
    }
    if (key.contains('sanguine_scourge') || key.contains('scourge')) {
      return 'assets/images/Crypt Stalkers/[CRY-05-SUP-G3] Sanguine Scourge.png';
    }
    if (key.contains('high_inquisitor')) {
      return 'assets/images/Crypt Stalkers/[CRY-05-SUP-G6] Sanguine High-Inquisitor.png';
    }
    if (key.contains('crimson_inquisitor')) {
      return 'assets/images/crimson_inquisitor.png';
    }
    if (key.contains('blood_initiate')) {
      return 'assets/images/blood_initiate.png';
    }
    if (key.contains('ossuary_golem')) {
      return 'assets/images/ossuary_golem.png';
    }
    if (key.contains('pyre_lancer')) {
      return 'assets/images/pyre_lancer.png';
    }
    if (key.contains('plague_apothecary')) {
      return 'assets/images/plague_apothecary.png';
    }
    if (key.contains('morvath')) {
      return 'assets/images/morvath_the_defiler.png';
    }
    if (key.contains('sunken_crypt_archon') || key.contains('boss_sanguine_archon')) {
      return 'assets/images/sunken_crypt_archon.png';
    }
    if (key.contains('cinder_witch')) {
      return 'assets/images/cinder_witch.png';
    }
    if (key.contains('slag_bomber') || key.contains('bombardier')) {
      return 'assets/images/slag_bomber.png';
    }
    if (key.contains('bone_reaper') || key.contains('ossuary_reaper')) {
      return 'assets/images/bone_reaper.png';
    }
    if (key.contains('ash_colossus')) {
      return 'assets/images/ash_colossus.png';
    }
    if (key.contains('ghoul')) {
      return 'assets/images/grave_ghoul_g1.png';
    }
    if (key.contains('cerberus')) {
      return 'assets/images/cerberus_pureblood.png';
    }
    if (key.contains('warhound') || key.contains('beast') || key.contains('crawler') || key.contains('voidfang') || key.contains('hound')) {
      return 'assets/images/feral_warhound.png';
    }
    if (key.contains('golem') || key.contains('magma')) {
      return 'assets/images/magma_golem.png';
    }
    if (key.contains('dreadnaught') || key.contains('dreadnought')) {
      return 'assets/images/ironclad_dreadnought.png';
    }
    if (key.contains('pyre_zealot')) {
      return 'assets/images/ashfire_skirmisher.png';
    }
    if (key.contains('valeria')) {
      return 'assets/images/Ash Legion/lady_valeria_g1.png';
    }
    if (key.contains('iron_footman')) {
      return 'assets/images/iron_footman_idle.png';
    }
    if (key.contains('sanguine_blade') || key.contains('flayer')) {
      return 'assets/images/sanguine_flayer_g3.png';
    }
    if (key.contains('sun_smith') || key.contains('cleric')) {
      return 'assets/images/sun_scorched_cleric.png';
    }
    if (key.contains('marksman') || key.contains('arbalest')) {
      return 'assets/images/marksman_base.png';
    }
    return 'assets/images/footman_base.png';
  }

  /// Distinct Unit Signature Skill Name (triggers every 3rd action cycle)
  String get signatureSkillName {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('vladislav')) return 'Crimson Exsanguination';
    if (key.contains('valeria')) return 'Aegis of the Iron Legion';
    if (key.contains('malakor')) return 'Solar Judgment';
    if (key.contains('morrigan')) return 'Blighted Miasma Hex';
    if (key.contains('void_bound') || (key.contains('sentinel') && key.contains('obsidian'))) {
      return 'Rift Shockwave Pulse';
    }
    if (key.contains('shadow_flayer') || key.contains('void_ripper') || key.contains('ripper')) {
      return 'Phase Shadow Rend';
    }
    if (key.contains('acolyte_slinger') || key.contains('void_ray')) {
      return 'Continuous Void Beam';
    }
    if (key.contains('cultist_apprentice') || key.contains('arch_warlock')) {
      return 'Singularity Gravity Pull';
    }
    if (key.contains('chanter') || key.contains('dark_gate')) {
      return 'Dimensional Rift Surge';
    }
    if (key.contains('iron_footman') || key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut') || key.contains('dreadnought')) {
      return 'Concussive Shield Bash';
    }
    if (key.contains('sanguine_blade') || key.contains('duelist') || key.contains('flayer')) {
      return 'Crimson Riposte';
    }
    if (key.contains('arbalest') || key.contains('marksman') || key.contains('archer')) {
      return 'Sundering Bolt';
    }
    if (key.contains('hound') || key.contains('cerberus') || key.contains('warhound')) {
      return 'Throat Rip';
    }
    if (key.contains('sun_smith') || key.contains('cleric') || key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      return 'Ember Benediction';
    }
    if (key.contains('cinder_witch') || key.contains('scribe') || key.contains('sorcerer') || key.contains('archon') || key.contains('occultist') || key.contains('blood_initiate')) {
      return 'Sanguine Exsanguination';
    }

    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Concussive Shield Bash';
      case UnitArchetype.reachMidline:
        return 'Crimson Riposte';
      case UnitArchetype.backlineCaster:
        return 'Sanguine Exsanguination';
      case UnitArchetype.colossusBehemoth:
        return 'Tectonic Crush';
    }
  }

  /// Signature Skill Tactical Effect Description
  String get signatureSkillDescription {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('vladislav')) {
      return '160% ATK cleave + 2 Bleed stacks + drains 35% of damage dealt as HP.';
    }
    if (key.contains('valeria')) {
      return '145% ATK strike + shreds 25% Armor + grants +25 Aegis Shield to squad.';
    }
    if (key.contains('malakor')) {
      return '160% Holy DMG + inflicts 3s Solar Burn and Vulnerable.';
    }
    if (key.contains('morrigan')) {
      return '145% Nature DMG + inflicts 3 Poison stacks and Vulnerable.';
    }
    if (key.contains('void_bound') || (key.contains('sentinel') && key.contains('obsidian'))) {
      return '135% ATK slam + converts 20% incoming damage into retaliatory arcane shockwave.';
    }
    if (key.contains('shadow_flayer') || key.contains('void_ripper') || key.contains('ripper')) {
      return '165% Critical strike from stealth + blinks behind lowest EHP foe (+40% Crit chance).';
    }
    if (key.contains('acolyte_slinger') || key.contains('void_ray')) {
      return '150% Void Beam piercing 50% Armor + ramps damage consecutively by +10%.';
    }
    if (key.contains('cultist_apprentice') || key.contains('arch_warlock')) {
      return '145% Gravity Singularity pulling opposing foes into concentrated row cluster.';
    }
    if (key.contains('chanter') || key.contains('dark_gate')) {
      return 'Dimensional Anchor granting +3,000 AP and +35 Aegis to the lowest-AP ally.';
    }
    if (key.contains('iron_footman') || key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut') || key.contains('dreadnought')) {
      return '145% ATK bash + 1.5s Stun, heavy Boss Stagger break, and +40 Aegis to self & Sculptor.';
    }
    if (key.contains('sanguine_blade') || key.contains('duelist') || key.contains('flayer')) {
      return '185% ATK high-crit strike + detonates active Bleeds and channels +12 Cinders.';
    }
    if (key.contains('arbalest') || key.contains('marksman') || key.contains('archer')) {
      return '160% ATK row-piercing bolt + shreds 35% Armor, heavy Stagger, and Vulnerable (3s).';
    }
    if (key.contains('hound') || key.contains('cerberus') || key.contains('warhound')) {
      return '165% ATK lunging execute (+35% vs <50% HP) + 3 Bleed stacks and Haste (3s).';
    }
    if (key.contains('sun_smith') || key.contains('cleric') || key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      return '130% Holy burst + heals squad for 45 HP and grants +30 Aegis Barrier.';
    }
    if (key.contains('cinder_witch') || key.contains('scribe') || key.contains('sorcerer') || key.contains('archon') || key.contains('occultist') || key.contains('blood_initiate')) {
      return '155% Sanguine siphon + 2 Bleed, heals lowest ally for 45 HP, and channels +8 Cinders.';
    }
    return 'Unleashes a 150% power signature skill (3-turn cooldown).';
  }

  /// Human-readable Grafted Trait label for Crucible-bred lineages
  String? get graftedTraitDisplayName {
    final trait = graftedTraitId;
    if (trait == null || trait.isEmpty) return null;
    final t = trait.toLowerCase();
    if (t.contains('vampiric') || t.contains('siphon') || t.contains('leech')) {
      return 'Vampiric Conduit (+25% Lifesteal)';
    }
    if (t.contains('rabid') || t.contains('serrated') || t.contains('bleed') || t.contains('hemorrhage')) {
      return 'Serrated Lineage (+1 Bleed & Haste)';
    }
    if (t.contains('bastion') || t.contains('carapace') || t.contains('bulwark') || t.contains('iron') || t.contains('shield')) {
      return 'Iron Bastion (+20 Aegis on Hit)';
    }
    if (t.contains('solar') || t.contains('cinder') || t.contains('pyre') || t.contains('burn') || t.contains('flame')) {
      return 'Solar Ignition (+2s Burn on Hit)';
    }
    if (t.contains('miasma') || t.contains('venom') || t.contains('blight') || t.contains('poison') || t.contains('spore')) {
      return 'Miasmic Spores (+2 Poison on Hit)';
    }
    if (t.contains('keen') || t.contains('predator') || t.contains('pack') || t.contains('execution')) {
      return 'Predator Instinct (+20% DMG & +1,200 AP)';
    }
    // Format snake_case ID nicely
    final formatted = trait
        .replaceAll('trait_', '')
        .split('_')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
    return '$formatted (+15% DMG & +15 Aegis)';
  }

  /// Ultimate Skill Display Title
  /// Character Dark Fantasy War Cry / Battle Chant
  String get battleChant {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('valeria')) return 'By the Holy Ash of the Dawnbound, shatter and yield!';
    if (key.contains('void') || key.contains('rift') || key.contains('shadow_flayer') || key.contains('obsidian')) {
      return 'The rift shivers... reality bows to the abyssal fold!';
    }
    if (key.contains('vladislav')) return 'The blood of our ancestors hungers... tithe is due!';
    if (key.contains('malakor')) return 'Purge the blight! No ash shall outlive our righteous pyre!';
    if (key.contains('sanguine_blade')) return 'Let flesh rend, let their veins weep crimson.';
    if (key.contains('iron_footman')) return 'Stand firm behind the iron wall! None shall pass!';
    if (key.contains('sun_smith')) return 'From the kiln of dawn, solar fury is unleashed!';
    if (key.contains('arbalest')) return 'Target marked. Release the iron bolt!';
    if (key.contains('cinder_witch')) return 'Cinders dance, cinders consume!';
    return 'For the Order! No mercy to the fallen!';
  }

  String get ultimateTitle {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('valeria')) return 'Wrath of the Dawnbound';
    if (key.contains('iron_footman')) return 'Unbreakable Phalanx';
    if (key.contains('sanguine_blade')) return 'Crimson Evisceration';
    if (key.contains('sun_smith')) return 'Solar Crucible Ignition';
    if (key.contains('vladislav')) return 'Crimson Dread Cleave';
    if (key.contains('arbalest')) return 'Siege-Breaker Volley';
    if (key.contains('duelist')) return 'Phantom Riposte';
    if (key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) return 'Aegis Resurgence';
    
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Sovereign Cleave';
      case UnitArchetype.reachMidline:
        return 'Deadeye Execution';
      case UnitArchetype.backlineCaster:
        return 'Celestial Surge';
      case UnitArchetype.colossusBehemoth:
        return 'Cataclysmic Quake';
    }
  }

  /// Ultimate Skill Description
  String get ultimateDescription {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('valeria')) {
      return 'Calls down a solar pillar for 240 Holy DMG, shatters Carapace, and fortifies Frontline with +30 Armor.';
    }
    if (key.contains('iron_footman')) {
      return 'Slams tower shield into earth, granting +60 Aegis Barrier to all Frontline allies.';
    }
    if (key.contains('sanguine_blade')) {
      return 'Strikes target for 280 DMG & detonates all active Bleed stacks into an immediate kinetic burst!';
    }
    if (key.contains('sun_smith')) {
      return 'Calls down an alchemical solar beam dealing 180 Fire DMG and leaving a 3s burning hazard zone.';
    }
    if (key.contains('vladislav')) {
      return 'Sunders enemy line with vampiric force, dealing 240 DMG and bolstering frontline allies.';
    }
    if (key.contains('arbalest')) {
      return 'Fires a piercing heavy ballista bolt through the entire target column dealing 250 DMG and 3 Bleed.';
    }
    if (key.contains('duelist')) {
      return 'Executes a lethal pinpoint thrust dealing 260 DMG with guaranteed critical impact and 3 Bleed.';
    }
    if (key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      return 'Restores 60 HP to all squad allies and purges lingering afflictions.';
    }

    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return 'Sovereign Cleave: Strikes for heavy physical damage and fortifies Frontline allies.';
      case UnitArchetype.reachMidline:
        return 'Deadeye Execution: Concentrated armor-piercing strike applying critical bleed.';
      case UnitArchetype.backlineCaster:
        return 'Celestial Surge: Cosmic magic burst across target zone and restores squad vitality.';
      case UnitArchetype.colossusBehemoth:
        return 'Cataclysmic Quake: Shakes the entire battlefield, staggering all adversaries.';
    }
  }

  /// Target Pattern for Ultimate Skill
  TargetPattern get ultimatePattern {
    final key = '${id.toLowerCase()}_${templateId.toLowerCase()}';
    if (key.contains('valeria') || key.contains('arbalest')) {
      return TargetPattern.piercingColumnSkewer;
    }
    if (key.contains('iron_footman')) {
      return TargetPattern.horizontalRowScythe;
    }
    if (key.contains('sanguine_blade') || key.contains('duelist')) {
      return TargetPattern.singleTarget;
    }
    if (key.contains('sun_smith') || key.contains('vladislav')) {
      return TargetPattern.stAshlarCross;
    }
    
    switch (archetype) {
      case UnitArchetype.vanguardMelee:
        return TargetPattern.horizontalRowScythe;
      case UnitArchetype.reachMidline:
        return TargetPattern.singleTarget;
      case UnitArchetype.backlineCaster:
        return TargetPattern.stAshlarCross;
      case UnitArchetype.colossusBehemoth:
        return TargetPattern.tShapedCleave;
    }
  }

  /// Physical Damage Reduction Ratio based on Armor
  double get physicalReductionRatio {
    if (armor <= 0) return 0.0;
    return (armor / (armor + 105.0)).clamp(0.0, 0.85);
  }

  /// Check if unit occupies a specific grid node
  bool occupies(int col, int row) {
    return occupiedNodes.any((n) => n.column == col && n.row == row);
  }

  /// Inflicts damage taking Slag Carapace, Aegis Shield, Armor, Vulnerable, and Freeze Shatter into account
  int takeDamage(int rawDamage, {bool ignoreArmor = false, bool isPhysical = true, double armorPenetration = 0.0}) {
    if (isInvulnerable || isDowned) return 0;

    double finalDmg = rawDamage.toDouble();

    // Vulnerable Debuff: +25% incoming damage (GDD §4 / §6.1)
    if (isVulnerable) {
      finalDmg *= 1.25;
    }

    // Staggered Core Exposed: +50% incoming damage bonus vulnerability
    if (isStaggered) {
      finalDmg *= 1.50;
    }

    // Freeze Shatter: Physical hits shatter freeze for +15% Max HP bonus damage and end freeze (GDD §4)
    if (isFrozen && isPhysical) {
      final shatterBonus = (maxHp * 0.15).round();
      finalDmg += shatterBonus;
      freezeDuration = 0; // Shattered
    }

    if (isSlagCarapaceActive && armor > 0) {
      finalDmg *= 0.50; // -50% damage while Slag Carapace armor holds
    }
    if (damageReductionMultiplier < 1.0) {
      finalDmg *= damageReductionMultiplier.clamp(0.10, 1.0);
    }
    if (!ignoreArmor) {
      final effectiveReduction = (physicalReductionRatio * (1.0 - armorPenetration.clamp(0.0, 1.0))).clamp(0.0, 0.90);
      finalDmg *= (1.0 - effectiveReduction);
    }
    int applied = max(1, finalDmg.round());

    // Aegis Shield absorbs incoming damage first
    if (aegisShield > 0) {
      if (aegisShield >= applied) {
        aegisShield -= applied;
        return applied;
      } else {
        applied -= aegisShield;
        aegisShield = 0;
      }
    }

    hp = max(0, hp - applied);
    if (hp == 0) {
      // Transitioning into Petrified Plinth State (Rank & Rite Spec Sec 5)
      // Solid stone obstacle with 3 durability hits blocking passage & LoS
      isPetrifiedPlinth = true;
      plinthDurability = 3;
      isShattered = false;
      currentAp = 0;
      pendingIntent = null;
      hasStanceBonusReady = false;
      consecutiveTurnsStationary = 0;
      aegisShield = 0;
      bleedStacks = 0;
      poisonStacks = 0;
      burnDuration = 0;
      freezeDuration = 0;
      stunDuration = 0;
      vulnerableDuration = 0;
      hasteDuration = 0;
    }
    return applied;
  }

  /// Reduces break bar / stagger health by given amount.
  /// When stagger reaches 0, triggers Staggered Core Exposed phase!
  bool damageStagger(int amount) {
    if (maxStagger <= 0 || isStaggered || isDowned) return false;
    stagger = (stagger - amount).clamp(0, maxStagger);
    if (stagger == 0) {
      isStaggered = true;
      staggerDurationTicks = 60; // 2.0s in 30Hz loop (staggered vulnerability window)
      stunDuration = 60;
      pendingIntent = null; // Interrupt channeled apocalyptic intent!
      return true; // Break bar shattered!
    }
    return false;
  }

  /// Sunders armor by percentage
  void sunderArmor(double ratio) {
    final int shred = (armor * ratio).round();
    armor = max(0, armor - shred);
    if (armor <= 0) {
      isSlagCarapaceActive = false;
    }
  }
  /// Damages a petrified stone plinth (1 hit decrement). Shatters at 0 durability.
  bool strikePlinth() {
    if (!isPetrifiedPlinth || isShattered) return false;
    plinthDurability = max(0, plinthDurability - 1);
    if (plinthDurability == 0) {
      isShattered = true;
      occupiedNodes.clear(); // Clears obstruction from grid
      return true; // Shattered
    }
    return false;
  }
}

/// Per-unit post-battle telemetry breakdown (Damage, Healing, Shielding & Cinder).
class CombatUnitPerformance {
  final String unitId;
  final String unitName;
  final int damageDealt;
  final int damageTaken;
  final int healingDone;
  final int shieldingDone;
  final int cinderGenerated;
  final int hpRemaining;
  final int maxHp;
  final bool isCommander;

  const CombatUnitPerformance({
    required this.unitId,
    required this.unitName,
    required this.damageDealt,
    required this.damageTaken,
    required this.healingDone,
    required this.shieldingDone,
    required this.cinderGenerated,
    required this.hpRemaining,
    required this.maxHp,
    required this.isCommander,
  });

  int get supportTotal => healingDone + shieldingDone;
}

/// Aggregated post-battle summary passed from SpatialBattleScreen to AppShell victory modal.
class BattlePerformanceSummary {
  final int totalDamageDealt;
  final int totalDamageTaken;
  final int totalHealingDone;
  final int totalShieldingDone;
  final int totalCinderGenerated;
  final double durationSeconds;
  final int casualties;
  final List<CombatUnitPerformance> unitStats;

  const BattlePerformanceSummary({
    required this.totalDamageDealt,
    required this.totalDamageTaken,
    required this.totalHealingDone,
    required this.totalShieldingDone,
    required this.totalCinderGenerated,
    required this.durationSeconds,
    required this.casualties,
    required this.unitStats,
  });
}

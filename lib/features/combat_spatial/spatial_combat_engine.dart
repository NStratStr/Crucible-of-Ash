import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/spatial_combat_models.dart';
import 'models/crucible_skill_tree_models.dart';
import '../../shared/models/unit_entity.dart';
import '../../shared/data/starter_brigades.dart';
import '../../core/combat_math.dart';
import '../relics/relic_service.dart';
import '../generals/general_command_service.dart';
import '../plinths/plinth_service.dart';
import '../summoning/familiar_service.dart';

/// GDD Sec 7.1: Operational Dynamics & The Ashen Reckoning Pacing Phases
enum EncounterPhase {
  standard,           // 0:00 - Normal combat pacing
  warningChime,       // Ominous bell toll, timer turns amber
  ashenReckoning,     // 2.0x Damage dealt, -50% Healing received
  terminalCollapse,   // 15/s environmental true damage, Revives permanently disabled
  hardCapWipe,        // Encounter concludes: Highest EHP wins (Skirmish/Elite) or Titan wipes squad
}

/// Deterministic 30 Hz Spatial Combat Engine simulating the 3-Row x 5-Col Grid Plane
class SpatialCombatEngine extends ChangeNotifier {
  static const int tickThreshold = 10000;
  static const int ticksPerSecond = 30;
  static const String _savedFormationPrefsKey = 'saved_player_formation_v1';

  /// Remembers player's preferred pre-battle (column, row) per unitId across battles.
  static final Map<String, ({int col, int row})> savedPlayerFormation = {};

  /// When true (set by AppShell at app startup), pre-battle moves persist to SharedPreferences.
  static bool persistFormationToDisk = false;

  static Future<void> loadSavedFormation() async {
    persistFormationToDisk = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_savedFormationPrefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        savedPlayerFormation.clear();
        for (final entry in decoded.entries) {
          final v = entry.value;
          if (v is List && v.length == 2 && v[0] is num && v[1] is num) {
            final col = (v[0] as num).toInt();
            final row = (v[1] as num).toInt();
            if (col >= 0 && col <= 2 && row >= 0 && row <= 2) {
              savedPlayerFormation[entry.key.toString()] = (col: col, row: row);
            }
          }
        }
      }
    } catch (_) {}
  }

  static Future<void> clearSavedFormation() async {
    savedPlayerFormation.clear();
    if (!persistFormationToDisk) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_savedFormationPrefsKey);
    } catch (_) {}
  }

  void _saveCurrentPreBattleFormation() {
    if (!isPreBattlePhase) return;
    for (final u in playerUnits) {
      if (u.isAlive && u.occupiedNodes.isNotEmpty) {
        final n = u.occupiedNodes.first;
        if (n.column >= 0 && n.column <= 2 && n.row >= 0 && n.row <= 2) {
          savedPlayerFormation[u.id] = (col: n.column, row: n.row);
        }
      }
    }
    if (!persistFormationToDisk) return;
    try {
      final payload = jsonEncode(
        savedPlayerFormation.map((k, v) => MapEntry(k, [v.col, v.row])),
      );
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString(_savedFormationPrefsKey, payload);
      });
    } catch (_) {}
  }

  final List<CombatUnitState> playerUnits = [];
  final List<CombatUnitState> enemyUnits = [];

  // Multi-Wave Encounter State
  final List<List<UnitEntity>> _allEnemyWaves = [];
  int currentWaveIndex = 1;
  int totalWaves = 1;
  bool isBossEncounterFlag = false;
  final Set<GridNode> necroticMireNodes = {};
  final Set<String> _enragedBossIds = {};
  int worldBossRageStacks = 0;

  // Active Commander & Grimoire Service
  GeneralCommandService? commandService;
  PlinthService? plinthService;
  AshenFamiliarType? activeFamiliar;
  int familiarRank = 1;
  int _familiarActionCounter = 0;

  void setActiveFamiliar(AshenFamiliarType? familiar, {int rank = 1}) {
    activeFamiliar = familiar;
    familiarRank = rank.clamp(1, 5);
  }

  void triggerFamiliarSkillForTesting(CombatUnitState actingAlly) =>
      _triggerFamiliarSkill(actingAlly);

  // Commander Focus Economy (Rank & Rite Spec Sec 6: Sculptor Tray / Shared Team Vitae pool max 7)
  int focus = 3;
  int maxFocus = 7;
  int get teamVitae => focus;
  set teamVitae(int val) => focus = val.clamp(0, maxFocus);

  // Crucible Skill Tree & 5-Slot Loadout State
  late final CrucibleSkillTreeState skillTreeState;

  /// Rank & Rite Spec Sec 2 & Sec 6: Active Unit awaiting turn execution during pause
  CombatUnitState? activeActingUnit;
  bool isTurnExecutionPaused = false;
  bool hasCastTuningSlipThisTurn = false;
  String? focusedEnemyUnitId;
  int _lastPlagueFeastTick = -999;

  // Deck & Hand Management
  final List<SpatialCombatCard> drawPile = [];
  final List<SpatialCombatCard> hand = [];
  final List<SpatialCombatCard> burnPit = [];

  int currentTick = 0;
  bool isRunning = false; // Starts paused in pre-battle deployment phase
  bool isPreBattlePhase = true; // Tactical Deployment Phase
  double simulationSpeed = 1.0;
  bool isBulletTime = false;

  // Recent Event Logs & Popups
  final List<String> combatLogs = [];
  String? lastBannerMessage;
  SpatialActionEvent? activeActionEvent;
  bool isActionPauseEnabled = false;

  /// Rank & Rite Spec Sec 2: Turn Loop Mode
  /// When false (default), execution pauses at 10,000 TM on ally turns for tactical decisions.
  /// When true, acts as continuous autobattler.
  bool isAutoBattleMode = false;
  bool autoCastCommanderSkills = false;

  void toggleAutoBattleMode() {
    isAutoBattleMode = !isAutoBattleMode;
    if (isAutoBattleMode && isTurnExecutionPaused && activeActingUnit != null) {
      // Auto-execute current paused unit's action and resume simulation
      final u = activeActingUnit!;
      executeUnitAction(u, isReposition: false);
      isRunning = true;
    }
    notifyListeners();
  }

  void toggleAutoCastCommanderSkills() {
    autoCastCommanderSkills = !autoCastCommanderSkills;
    notifyListeners();
  }

  bool isSuddenDeathVictory = false;
  bool isSuddenDeathDefeat = false;

  bool get isVictory =>
      isSuddenDeathVictory ||
      (currentWaveIndex >= totalWaves &&
          enemyUnits.isNotEmpty &&
          enemyUnits.every((u) => !u.isAlive));
  bool get isDefeat =>
      isSuddenDeathDefeat ||
      (playerUnits.isNotEmpty && playerUnits.every((u) => !u.isAlive));

  /// Active Commander Aura Summary for HUD display
  String get activeCommanderAuraLabel {
    final gen = commandService?.activeGeneralType;
    if (gen == null) return valeriaStance;
    switch (gen) {
      case GeneralType.vladislav:
        return 'Crimson Tithe (+10% Vampiric Siphon vs Wounded)';
      case GeneralType.valeria:
        return 'Iron Aegis (+25% Frontline Armor)';
      case GeneralType.malakor:
        return 'Carrion Miasma (Blight Detonation on Death)';
      case GeneralType.morrigan:
        return 'Temporal Threads (+10% Squad Speed)';
    }
  }

  /// Active General Type accessor
  GeneralType get activeGeneralType => commandService?.activeGeneralType ?? GeneralType.malakor;

  /// GDD Section 4.2: Positional Commander Stance Aura for Lady Valeria
  /// Row 0 = Frontline ("Bastion of Cold Iron": Frontline allies gain +25 Armor)
  /// Row 1 or 2 = Rearguard ("Aegis Rearguard": Mid/Backline allies gain +20% Shield/Ward potency)
  String get valeriaStance {
    final valeria = playerUnits.where((u) => u.id == 'lady_valeria' && u.isAlive).firstOrNull;
    if (valeria == null) return 'Severed Resonance';
    final row = valeria.occupiedNodes.isNotEmpty ? valeria.occupiedNodes.first.row : 0;
    return row == 0 ? 'Bastion of Cold Iron (Frontline)' : 'Aegis Rearguard (Backline)';
  }

  bool get isValeriaInFrontline {
    final valeria = playerUnits.where((u) => u.id == 'lady_valeria' && u.isAlive).firstOrNull;
    if (valeria == null) return false;
    return valeria.occupiedNodes.isNotEmpty && valeria.occupiedNodes.first.row == 0;
  }

  /// GDD Section 7.3: Star Rating & Extraction
  /// 3 Stars: Flawless Clear (0 casualties) -> Permanently unlocks Instant Sweep / Extraction
  /// 2 Stars: Encounter Cleared with 1 casualty
  /// 1 Star: Encounter Cleared with >= 2 casualties
  int get casualtiesCount => playerUnits.where((u) => u.isDowned).length;
  int get starRating {
    if (!isVictory) return 0;
    if (casualtiesCount == 0) return 3;
    if (casualtiesCount == 1) return 2;
    return 1;
  }

  bool get isFlawlessClear => isVictory && casualtiesCount == 0;

  // GDD §7.1: Crypt Currencies & Reagents (tuned for steady Chapter 1+ progression)
  int get rewardUnboundAsh => isVictory ? (60 + (starRating * 30) + (isBossEncounterFlag ? 120 : 0)) : 20;
  int get rewardDistilledVitae => isVictory ? (6 + (starRating * 3) + (isBossEncounterFlag ? 12 : 0)) : 1;
  int get rewardPetrifiedPlinths => isVictory ? (isBossEncounterFlag ? 3 : 1) : 0;
  String? get rewardBossReagent {
    if (!isVictory) return null;
    final boss = enemyUnits.where((u) => u.footprint != UnitFootprint.single1x1 || u.id.contains('boss')).firstOrNull;
    if (boss == null) return null;
    if (boss.id.contains('malakor') || boss.templateId.contains('malakor')) {
      return 'Kinetic Bastion Plate (Titan Alloy Core)';
    } else if (boss.id.contains('morvath') || boss.templateId.contains('morvath')) {
      return 'Putrid Phylactery of Morvath (Plague Core)';
    } else {
      return 'Calcified Heart of Gorgoroth (G1 Titan Core)';
    }
  }

  // ==========================================
  // RETINUE PASSIVES & CRYPT WALLET SYSTEM
  // ==========================================
  bool _matchesLivingCompanion(List<String> keywords) {
    return playerUnits.any((u) {
      if (!u.isAlive || u.isAshSculptor) return false;
      final key = '${u.id.toLowerCase()}_${u.templateId.toLowerCase()}_${u.name.toLowerCase()}';
      return keywords.any((kw) => key.contains(kw));
    });
  }

  bool get isBulwarkOathActive => _matchesLivingCompanion(const ['footman', 'sentinel', 'juggernaut', 'dreadnought', 'valeria', 'ossuary_golem', 'golem']);
  bool get isStalkerKeenEdgeActive => _matchesLivingCompanion(const ['duelist', 'sanguine_blade', 'flayer']);
  bool get isReaverFerocityActive => _matchesLivingCompanion(const ['reaver']);
  bool get isGraveCarapaceActive => _matchesLivingCompanion(const ['sentinel', 'juggernaut', 'dreadnought', 'ossuary_golem', 'golem']);
  bool get isStonewardBastionActive => _matchesLivingCompanion(const ['ossuary_golem', 'golem']);
  bool get isAshenMomentumActive => _matchesLivingCompanion(const ['pyre_lancer', 'lancer']);
  bool get isVitaeBondActive => _matchesLivingCompanion(const ['scribe', 'sorcerer', 'archon', 'blood_initiate', 'cinder_witch']);
  bool get isTemporalWeftActive => _matchesLivingCompanion(const ['chanter']);
  bool get isAuraOfVitalityActive => _matchesLivingCompanion(const ['medicus', 'cleric', 'alchemist', 'priestess', 'sun_smith', 'plague_apothecary', 'apothecary']);
  bool get isSiegeResonatorActive => _matchesLivingCompanion(const ['arbalest', 'marksman', 'archer']);
  bool get isBloodhoundFrenzyActive => _matchesLivingCompanion(const ['warhound', 'hound', 'cerberus', 'reaver']);

  double get retinueHealShieldMultiplier {
    final double base = isAuraOfVitalityActive ? 1.20 : 1.0;
    final double relicBonus = playerUnits
        .where((u) => u.isAlive)
        .fold<double>(0.0, (acc, u) => max(acc, u.bonusHealShieldPotency));
    return base + relicBonus;
  }

  List<String> get activeRetinuePassiveLabels {
    final labels = <String>[];
    if (isBulwarkOathActive) labels.add('BULWARK OATH');
    if (isStonewardBastionActive) labels.add('STONEWARD BASTION');
    if (isAshenMomentumActive) labels.add('ASHEN MOMENTUM');
    if (isStalkerKeenEdgeActive) labels.add("STALKER'S EDGE");
    if (isSiegeResonatorActive) labels.add('SIEGE RESONATOR');
    if (isAuraOfVitalityActive) labels.add('SANCTIFIED CENSER');
    if (isBloodhoundFrenzyActive) labels.add('BLOODHOUND FRENZY');
    if (isVitaeBondActive) labels.add('VITAE CONDUIT');
    return labels;
  }

  void _applySanctifiedCenserTurnHeal(CombatUnitState caster) {
    if (!caster.isPlayer || !isAuraOfVitalityActive) return;
    final key = '${caster.id.toLowerCase()}_${caster.templateId.toLowerCase()}_${caster.name.toLowerCase()}';
    final isSupportHealer = key.contains('cleric') ||
        key.contains('alchemist') ||
        key.contains('medicus') ||
        key.contains('priestess') ||
        key.contains('sun_smith') ||
        key.contains('apothecary');
    if (!isSupportHealer) return;

    final allies = playerUnits.where((u) => u.isAlive).toList()
      ..sort((a, b) => (a.hp / max(1, a.maxHp)).compareTo(b.hp / max(1, b.maxHp)));
    final lowestAlly = allies.firstOrNull;
    if (lowestAlly == null) return;

    final int healAmt = max(14, (lowestAlly.maxHp * 0.08 * retinueHealShieldMultiplier).round());
    final int beforeHp = lowestAlly.hp;
    lowestAlly.hp = min(lowestAlly.maxHp, lowestAlly.hp + healAmt);
    final int restored = lowestAlly.hp - beforeHp;
    if (restored > 0) {
      _recordUnitHealing(caster.id, restored);
      addLog('  ✨ [SANCTIFIED CENSER] ${caster.name} mends ${lowestAlly.name} for +$restored HP (${lowestAlly.hp}/${lowestAlly.maxHp}).');
    } else {
      lowestAlly.aegisShield += 12;
      lowestAlly.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      _recordUnitShielding(caster.id, 12);
    }
  }

  void _triggerFontOfRebirth(int cindersSpent) {
    if (!skillTreeState.isFontOfRebirthActive || cindersSpent <= 0) return;
    final String sculptorId = _primarySculptorId;
    for (final ally in playerUnits.where((u) => u.isAlive)) {
      final healAmt = max(20, (ally.maxHp * 0.12).round());
      final missingHp = ally.maxHp - ally.hp;
      if (healAmt <= missingHp) {
        ally.hp += healAmt;
        _recordUnitHealing(sculptorId, healAmt);
      } else {
        if (missingHp > 0) {
          _recordUnitHealing(sculptorId, missingHp);
        }
        ally.hp = ally.maxHp;
        final overheal = healAmt - missingHp;
        ally.aegisShield += overheal;
        ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(sculptorId, overheal);
      }
    }
    addLog('✨ [FONT OF REBIRTH] Holy ash radiates! Squad healed for 12% Max HP (Overheal -> Aegis Shield)!');
  }

  void _checkSeismicCataclysm(int enemiesHit) {
    if (!skillTreeState.isSeismicCataclysmActive || enemiesHit < 3) return;
    final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
    if (sculptor != null) {
      _grantSculptorCinders(sculptor, 20);
      sculptor.currentAp = min(10000, sculptor.currentAp + 2000);
      addLog('🌋 [SEISMIC CATACLYSM] $enemiesHit foes blasted! Ash Sculptor refunds +20 Cinders & +2,000 AP tempo!');
    }
  }


  int unboundAshWallet;
  int distilledVitaeWallet;
  int petrifiedPlinthsWallet;
  final bool awardStandaloneSkillPoint;
  final int campaignDifficultyTier;
  int _spentSkillGold = 0;
  int _spentSkillOre = 0;
  final void Function(int goldDelta, int oreDelta)? onSpendCurrencies;
  final void Function(
    String unitId, {
    required int hpBonus,
    required int atkBonus,
    required int defBonus,
    required int levelBonus,
  })? onUnitStatUpgraded;
  bool hasClaimedEncounterVictoryLoot = false;

  void claimVictoryRewards() {
    if (!isVictory || hasClaimedEncounterVictoryLoot) return;
    unboundAshWallet += rewardUnboundAsh;
    distilledVitaeWallet += rewardDistilledVitae;
    petrifiedPlinthsWallet += rewardPetrifiedPlinths;
    if (awardStandaloneSkillPoint) {
      skillTreeState.availableSkillPoints += 1;
    }
    hasClaimedEncounterVictoryLoot = true;
    addLog(
      awardStandaloneSkillPoint
          ? '💎 VICTORY SPOILS CLAIMED: +$rewardUnboundAsh Gold, +$rewardDistilledVitae Cursed Ore, +1★ Skill Point!'
          : '💎 VICTORY SPOILS CLAIMED: +$rewardUnboundAsh Gold, +$rewardDistilledVitae Cursed Ore!',
    );
    notifyListeners();
  }

  double _skillTierCostMultiplier(CrucibleSkillNode skill) {
    if (skill.branch == CrucibleSkillBranch.apex || skill.tier >= 4) return 2.2;
    if (skill.tier == 3) return 1.75;
    if (skill.tier == 2) return 1.35;
    return 1.0;
  }

  /// Gold cost required alongside 1★ SP to unlock or rank up a Commander Skill
  int getSkillGoldCost(CrucibleSkillNode skill) {
    final unlockedCount = skillTreeState.allSkills.values.where((s) => s.isUnlocked).length;
    if (!skill.isUnlocked && unlockedCount <= 1) {
      return 25; // Accessible starter tutorial unlock
    }
    if (!skill.isUnlocked) {
      if (skill.branch == CrucibleSkillBranch.apex || skill.tier >= 4) return 280;
      if (skill.tier == 3) return 175;
      if (skill.tier == 2) return 95;
      return 45;
    }
    final int targetRank = skill.rank + 1;
    final int baseGold = switch (targetRank) {
      2 => 65,
      3 => 120,
      4 => 185,
      _ => 260,
    };
    return (baseGold * _skillTierCostMultiplier(skill)).round();
  }

  /// Cursed Ore cost required alongside 1★ SP to unlock or rank up a Commander Skill
  int getSkillOreCost(CrucibleSkillNode skill) {
    final unlockedCount = skillTreeState.allSkills.values.where((s) => s.isUnlocked).length;
    if (!skill.isUnlocked && unlockedCount <= 1) {
      return 0; // First skill unlock only requires 1★ SP + 25 Gold
    }
    if (!skill.isUnlocked) {
      if (skill.branch == CrucibleSkillBranch.apex || skill.tier >= 4) return 45;
      if (skill.tier == 3) return 28;
      if (skill.tier == 2) return 14;
      return 6;
    }
    final int targetRank = skill.rank + 1;
    final int baseOre = switch (targetRank) {
      2 => 10,
      3 => 18,
      4 => 28,
      _ => 40,
    };
    return (baseOre * _skillTierCostMultiplier(skill)).round();
  }

  bool canAffordSkillWithResources(String skillId) {
    final skill = skillTreeState.allSkills[skillId];
    if (skill == null) return false;
    if (!skillTreeState.canUpgradeSkill(skillId)) return false;
    return unboundAshWallet >= getSkillGoldCost(skill) &&
        distilledVitaeWallet >= getSkillOreCost(skill);
  }

  bool upgradeSkillWithResources(String skillId) {
    final skill = skillTreeState.allSkills[skillId];
    if (skill == null || !canAffordSkillWithResources(skillId)) return false;
    final int goldCost = getSkillGoldCost(skill);
    final int oreCost = getSkillOreCost(skill);
    if (!skillTreeState.upgradeSkill(skillId)) return false;

    unboundAshWallet -= goldCost;
    distilledVitaeWallet -= oreCost;
    _spentSkillGold += goldCost;
    _spentSkillOre += oreCost;
    onSpendCurrencies?.call(-goldCost, -oreCost);
    addLog('✨ SKILL FORGED: ${skill.name} upgraded to Rank ${skill.rank} (-1★ SP, -$goldCost Gold${oreCost > 0 ? ", -$oreCost Ore" : ""})!');
    notifyListeners();
    return true;
  }

  static const int fullRespecGoldFee = 150;
  static const int statResetGoldFee = 50;

  bool respecSkillsWithRefund({int respecFeeGold = 0}) {
    if (respecFeeGold > 0 && unboundAshWallet < respecFeeGold) {
      return false;
    }
    skillTreeState.respecAllPoints();
    final int refundGold = _spentSkillGold;
    final int refundOre = _spentSkillOre;
    final int netGoldDelta = refundGold - respecFeeGold;
    unboundAshWallet = max(0, unboundAshWallet + netGoldDelta);
    distilledVitaeWallet += refundOre;
    _spentSkillGold = 0;
    _spentSkillOre = 0;
    if (netGoldDelta != 0 || refundOre != 0) {
      onSpendCurrencies?.call(netGoldDelta, refundOre);
    }
    notifyListeners();
    return true;
  }

  bool resetAttributeStatsForGold({int feeGold = statResetGoldFee}) {
    if (skillTreeState.totalAllocatedStatPoints <= 0) return false;
    if (feeGold > 0 && unboundAshWallet < feeGold) return false;
    if (feeGold > 0) {
      unboundAshWallet -= feeGold;
      onSpendCurrencies?.call(-feeGold, 0);
    }
    skillTreeState.resetStatPoints();
    notifyListeners();
    return true;
  }

  static const int minionUpgradeGoldCost = 120;
  static const int minionUpgradeOreCost = 8;

  bool upgradeMinion(String minionId) {
    if (unboundAshWallet < minionUpgradeGoldCost || distilledVitaeWallet < minionUpgradeOreCost) {
      return false;
    }
    final unit = playerUnits.where((u) => u.id == minionId).firstOrNull;
    if (unit == null) return false;

    unboundAshWallet -= minionUpgradeGoldCost;
    distilledVitaeWallet -= minionUpgradeOreCost;
    unit.level += 1;
    unit.maxHp += 150;
    unit.hp = min(unit.maxHp, unit.hp + 150);
    unit.attack += 25;
    unit.maxArmor += 10;
    unit.armor += 10;
    onSpendCurrencies?.call(-minionUpgradeGoldCost, -minionUpgradeOreCost);
    onUnitStatUpgraded?.call(
      unit.id,
      hpBonus: 150,
      atkBonus: 25,
      defBonus: 10,
      levelBonus: 1,
    );
    addLog('⚒️ RETINUE REFORGED: ${unit.name} upgraded to Lv.${unit.level} (+150 HP, +25 ATK, +10 Armor)!');
    notifyListeners();
    return true;
  }

  static const int sculptorAscendGoldCost = 200;
  static const int sculptorAscendOreCost = 20;

  bool upgradeSculptorFurnace() {
    if (unboundAshWallet < sculptorAscendGoldCost || distilledVitaeWallet < sculptorAscendOreCost) {
      return false;
    }
    final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
    if (sculptor == null) return false;

    unboundAshWallet -= sculptorAscendGoldCost;
    distilledVitaeWallet -= sculptorAscendOreCost;
    sculptor.attack += 30;
    sculptor.maxHp += 200;
    sculptor.hp = min(sculptor.maxHp, sculptor.hp + 200);
    onSpendCurrencies?.call(-sculptorAscendGoldCost, -sculptorAscendOreCost);
    onUnitStatUpgraded?.call(
      sculptor.id,
      hpBonus: 200,
      atkBonus: 30,
      defBonus: 0,
      levelBonus: 0,
    );
    addLog('🔥 FORGE CRUCIBLE ASCENSION: The Ash Sculptor ascended (+30 ATK, +200 HP)!');
    notifyListeners();
    return true;
  }

  bool upgradeCommanderSkill(String skillId) {
    return upgradeSkillWithResources(skillId);
  }

  /// GDD Section 7.1 & 7.2: The Ashen Reckoning & Pacing Enrage Engine
  int phaseElapsedTicks = 0;
  final Set<double> _triggeredBossHpThresholds = {};
  final Set<String> _slainEnemyIds = {};

  bool get isEliteEncounter =>
      encounterTitle.toLowerCase().contains('elite') ||
      encounterTitle.toLowerCase().contains('champion') ||
      enemyUnits.any((u) => u.footprint != UnitFootprint.single1x1 && !isBossEncounterFlag);

  int get warningChimeTicks => isBossEncounterFlag ? 4500 : (isEliteEncounter ? 3150 : 2250);
  int get ashenReckoningTicks => isBossEncounterFlag ? 5400 : (isEliteEncounter ? 3600 : 2700);
  int get terminalCollapseTicks => isBossEncounterFlag ? 6300 : (isEliteEncounter ? 4050 : 3150);
  int get hardCapWipeTicks => isBossEncounterFlag ? 7200 : (isEliteEncounter ? 4500 : 3600);

  EncounterPhase get currentPhase {
    if (phaseElapsedTicks >= hardCapWipeTicks) return EncounterPhase.hardCapWipe;
    if (phaseElapsedTicks >= terminalCollapseTicks) return EncounterPhase.terminalCollapse;
    if (phaseElapsedTicks >= ashenReckoningTicks) return EncounterPhase.ashenReckoning;
    if (phaseElapsedTicks >= warningChimeTicks) return EncounterPhase.warningChime;
    return EncounterPhase.standard;
  }

  bool get isAshenReckoning => isAshenReckoningActive;
  bool get isAshenReckoningActive =>
      currentPhase == EncounterPhase.ashenReckoning ||
      currentPhase == EncounterPhase.terminalCollapse ||
      currentPhase == EncounterPhase.hardCapWipe;

  bool get isTerminalCollapseActive =>
      currentPhase == EncounterPhase.terminalCollapse ||
      currentPhase == EncounterPhase.hardCapWipe;

  double get reckoningDamageMultiplier => isAshenReckoningActive ? 2.0 : 1.0;
  double get reckoningHealingMultiplier => isAshenReckoningActive ? 0.50 : 1.0;

  String get phaseFormattedTime {
    final totalSeconds = phaseElapsedTicks ~/ 30;
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  /// GDD Sec 7.2: Multi-Phase Boss Timer Resets
  /// Stagger Break Bar shattering or crossing major health thresholds resets the phase clock to 0:00!
  void resetPhaseTimer(String reason) {
    phaseElapsedTicks = 0;
    lastBannerMessage = '⏱️ PHASE RESET ($reason) • ASHEN RECKONING AVERTED!';
    addLog('⏱️ [PHASE RESET] $reason resets the phase clock to 0:00! Reckoning penalties cleared.');
    notifyListeners();
  }

  /// Returns all grid nodes currently telegraphed by any enemy intent
  List<GridNode> get activeTelegraphedNodes {
    final List<GridNode> nodes = [];
    for (final enemy in enemyUnits) {
      if (enemy.isAlive && enemy.pendingIntent != null) {
        nodes.addAll(enemy.pendingIntent!.targetNodes);
      }
    }
    return nodes;
  }

  String encounterTitle;
  String encounterDescription;
  // Combat Statistics & Performance Tracking
  final Map<String, int> unitDamageDealt = {};
  final Map<String, int> unitDamageTaken = {};
  final Map<String, int> unitHealingDone = {};
  final Map<String, int> unitShieldingDone = {};
  final Map<String, int> unitCinderGenerated = {};
  int totalDamageDealt = 0;
  int totalDamageTaken = 0;
  int totalHealingDone = 0;
  int totalShieldingDone = 0;
  int totalCinderGenerated = 0;

  String get _primarySculptorId =>
      playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull?.id ?? 'ash_sculptor';

  void _recordUnitHealing(String sourceUnitId, int amount) {
    if (amount <= 0) return;
    totalHealingDone += amount;
    unitHealingDone[sourceUnitId] = (unitHealingDone[sourceUnitId] ?? 0) + amount;
  }

  void _recordUnitShielding(String sourceUnitId, int amount) {
    if (amount <= 0) return;
    totalShieldingDone += amount;
    unitShieldingDone[sourceUnitId] = (unitShieldingDone[sourceUnitId] ?? 0) + amount;
  }

  void _grantSculptorCinders(CombatUnitState sculptor, int amount, {String? sourceUnitId}) {
    sculptor.crucibleCinders = min(100, sculptor.crucibleCinders + amount);
    if (amount <= 0) return;
    totalCinderGenerated += amount;
    final String key = sourceUnitId ?? sculptor.id;
    unitCinderGenerated[key] = (unitCinderGenerated[key] ?? 0) + amount;
  }

  BattlePerformanceSummary buildPerformanceSummary() {
    final sortedUnits = List<CombatUnitState>.from(playerUnits)
      ..sort((a, b) {
        if (a.isAshSculptor != b.isAshSculptor) {
          return a.isAshSculptor ? -1 : 1;
        }
        final int scoreA = (unitDamageDealt[a.id] ?? 0) +
            (unitHealingDone[a.id] ?? 0) +
            (unitShieldingDone[a.id] ?? 0);
        final int scoreB = (unitDamageDealt[b.id] ?? 0) +
            (unitHealingDone[b.id] ?? 0) +
            (unitShieldingDone[b.id] ?? 0);
        return scoreB.compareTo(scoreA);
      });
    return BattlePerformanceSummary(
      totalDamageDealt: totalDamageDealt,
      totalDamageTaken: totalDamageTaken,
      totalHealingDone: totalHealingDone,
      totalShieldingDone: totalShieldingDone,
      totalCinderGenerated: totalCinderGenerated,
      durationSeconds: currentTick / 30.0,
      casualties: casualtiesCount,
      unitStats: sortedUnits
          .map(
            (u) => CombatUnitPerformance(
              unitId: u.id,
              unitName: u.name,
              damageDealt: unitDamageDealt[u.id] ?? 0,
              damageTaken: unitDamageTaken[u.id] ?? 0,
              healingDone: unitHealingDone[u.id] ?? 0,
              shieldingDone: unitShieldingDone[u.id] ?? 0,
              cinderGenerated: unitCinderGenerated[u.id] ?? 0,
              hpRemaining: u.hp,
              maxHp: u.maxHp,
              isCommander: u.isAshSculptor,
            ),
          )
          .toList(),
    );
  }
  int bleedDetonationsCount = 0;
  int solarIgnitionsCount = 0;
  int interruptsCount = 0;
  int knockbacksCount = 0;
  int wallSplatsCount = 0;
  int collisionsCount = 0;
  int chainAssistsCount = 0;
  int totalActionsCount = 0; // Total attacks/skills/ultimates resolved in battle
  int playerTurnDecisionsCount = 0; // Total tactical player decision rounds completed
  int maxDeployableUnits;
  int spindleTier;

  SpatialCombatEngine({
    List<UnitEntity>? initialPlayerEntities,
    List<UnitEntity>? initialEnemyEntities,
    List<List<UnitEntity>>? enemyWaves,
    String? title,
    String? description,
    bool isBossEncounter = false,
    RelicService? relicService,
    this.commandService,
    this.plinthService,
    CrucibleSkillTreeState? skillTreeState,
    this.maxDeployableUnits = 2,
    this.spindleTier = 1,
    int? initialGold,
    int? initialOre,
    int? initialSigils,
    this.awardStandaloneSkillPoint = true,
    this.campaignDifficultyTier = 0,
    this.onSpendCurrencies,
    this.onUnitStatUpgraded,
  })  : unboundAshWallet = initialGold ?? 150,
        distilledVitaeWallet = initialOre ?? 50,
        petrifiedPlinthsWallet = initialSigils ?? 0,
        skillTreeState = skillTreeState ?? CrucibleSkillTreeState(),
        encounterTitle = title ?? 'The Sunder at Ashen Gate',
        encounterDescription = description ?? 'Encounter 4: Tabletop Colossus Battle' {
    final waves = (enemyWaves != null && enemyWaves.isNotEmpty)
        ? enemyWaves
        : (initialEnemyEntities != null && initialEnemyEntities.isNotEmpty ? [initialEnemyEntities] : null);
    if (waves != null && waves.isNotEmpty) {
      setupCampaignEncounter(
        playerEntities: initialPlayerEntities,
        enemyEntities: waves.first,
        enemyWaves: waves,
        isBoss: isBossEncounter,
        title: title,
        description: description,
        relicService: relicService,
        activeCommandService: commandService,
        activePlinthService: plinthService,
      );
    } else {
      setupSunderAtAshenGate();
    }
  }

  /// Maps a GeneralOrderDefinition from the active Commander's Grimoire into a SpatialCombatCard
  static SpatialCombatCard mapGeneralOrderToSpatialCard(GeneralOrderDefinition order) {
    TargetPattern pattern = TargetPattern.singleTarget;
    double dmgMult = 1.4;
    int armorShred = 0;
    int bleed = 0;

    switch (order.id) {
      case 'feast_of_ruin':
      case 'retributive_stride':
      case 'corpse_burst':
      case 'virulent_cascade':
      case 'disrupting_cleave':
      case 'blood_boil':
        pattern = TargetPattern.horizontalRowScythe;
        dmgMult = 1.6;
        break;
      case 'smite_the_wicked':
        pattern = TargetPattern.piercingColumnSkewer;
        dmgMult = 2.4;
        armorShred = 40;
        break;
      case 'siphon_vitality':
      case 'rend_flesh':
      case 'exsanguinating_strike':
        pattern = TargetPattern.singleTarget;
        dmgMult = 1.5;
        bleed = 3;
        break;
      case 'sanguine_ward':
      case 'stand_resolute':
      case 'rebind_flesh':
      case 'quicken':
      case 'echoing_hourglass':
      case 'iron_bulwark':
      case 'sanguine_revival':
        pattern = TargetPattern.singleTarget;
        dmgMult = 1.0;
        break;
      case 'unravel_hex':
        pattern = TargetPattern.stAshlarCross;
        dmgMult = 1.5;
        armorShred = 30;
        break;
    }

    return SpatialCombatCard(
      id: order.id,
      name: order.name,
      focusCost: order.focusCost,
      description: order.description,
      pattern: pattern,
      damageMultiplier: dmgMult,
      armorShredPercent: armorShred,
      bleedStacks: bleed,
    );
  }

  /// Spawns an enemy wave onto the 3x5 enemy spatial grid
  void _spawnEnemyWaveEntities(List<UnitEntity> waveEntities, {required bool isBossWave}) {
    enemyUnits.clear();
    if (waveEntities.isEmpty) return;

    if (isBossWave) {
      final bossEntity = waveEntities.first;
      final bool isWorldTitan = bossEntity.id.startsWith('world_boss_') ||
          bossEntity.speciesId == 'ashen_world_titan';
      final bossFootprint =
          isWorldTitan ? UnitFootprint.worldTitan3x2 : UnitFootprint.quadColossus2x2;
      final bossOccupiedNodes = isWorldTitan
          ? [
              GridNode(column: 0, row: 0, occupantUnitId: bossEntity.id),
              GridNode(column: 1, row: 0, occupantUnitId: bossEntity.id),
              GridNode(column: 2, row: 0, occupantUnitId: bossEntity.id),
              GridNode(column: 0, row: 1, occupantUnitId: bossEntity.id),
              GridNode(column: 1, row: 1, occupantUnitId: bossEntity.id),
              GridNode(column: 2, row: 1, occupantUnitId: bossEntity.id),
            ]
          : [
              GridNode(column: 1, row: 0, occupantUnitId: bossEntity.id),
              GridNode(column: 2, row: 0, occupantUnitId: bossEntity.id),
              GridNode(column: 1, row: 1, occupantUnitId: bossEntity.id),
              GridNode(column: 2, row: 1, occupantUnitId: bossEntity.id),
            ];
      final bossUnit = CombatUnitState(
        id: bossEntity.id,
        name: bossEntity.name,
        templateId: bossEntity.speciesId,
        isPlayer: false,
        footprint: bossFootprint,
        archetype: UnitArchetype.colossusBehemoth,
        occupiedNodes: bossOccupiedNodes,
        isDisplacementImmune: true,
        maxHp: bossEntity.maxHp,
        hp: bossEntity.currentHp,
        maxArmor: bossEntity.defense,
        armor: bossEntity.defense,
        attack: (bossEntity.attack * 1.15).round(),
        speed: bossEntity.speed,
        armorPenetrationBonus: 0.25,
        apRateMultiplier: 1.15,
        isSlagCarapaceActive: (bossEntity.speciesId.toLowerCase().contains('gorgoroth') || bossEntity.name.toLowerCase().contains('gorgoroth') || bossEntity.id.toLowerCase().contains('gorgoroth')),
        customAssetPath: bossEntity.customAvatarAsset,
        maxStagger: (bossEntity.speciesId.toLowerCase().contains('gorgoroth') || bossEntity.name.toLowerCase().contains('gorgoroth') || bossEntity.id.toLowerCase().contains('gorgoroth')) ? 180 : 0,
        stagger: (bossEntity.speciesId.toLowerCase().contains('gorgoroth') || bossEntity.name.toLowerCase().contains('gorgoroth') || bossEntity.id.toLowerCase().contains('gorgoroth')) ? 180 : 0,
        isKineticBastionActive: (bossEntity.speciesId.toLowerCase().contains('malakor') || bossEntity.name.toLowerCase().contains('malakor') || bossEntity.id.toLowerCase().contains('malakor')),
        kineticBastionCharges: 0,
        maxKineticBastionCharges: 5,
        isNecroticMireActive: (bossEntity.speciesId.toLowerCase().contains('morvath') || bossEntity.name.toLowerCase().contains('morvath') || bossEntity.id.toLowerCase().contains('morvath')),
      );

      if (bossUnit.isNecroticMireActive) {
        necroticMireNodes.clear();
        necroticMireNodes.addAll([
          const GridNode(column: 0, row: 0),
          const GridNode(column: 2, row: 1),
        ]);
      }
      enemyUnits.add(bossUnit);

      // Allocate minions to vacant nodes outside the boss's multi-node footprint
      final bossOccupied = bossUnit.occupiedNodes;
      final vacantCandidates = [
        const GridNode(column: 0, row: 2), // Backline top (Cinder Witch / Arcanum)
        const GridNode(column: 0, row: 0), // Frontline top (Pyre Zealot / Flanker)
        const GridNode(column: 0, row: 1), // Midline top
        const GridNode(column: 1, row: 2), // Backline mid
        const GridNode(column: 2, row: 2), // Backline bottom
      ].where((n) => !bossOccupied.any((b) => b.column == n.column && b.row == n.row)).toList();

      for (int i = 1; i < waveEntities.length; i++) {
        final minion = waveEntities[i];
        final node = (i - 1 < vacantCandidates.length)
            ? vacantCandidates[i - 1]
            : GridNode(column: 0, row: (i - 1) % 3);

        enemyUnits.add(CombatUnitState(
          id: minion.id,
          name: minion.name,
          templateId: minion.speciesId,
          isPlayer: false,
          footprint: UnitFootprint.single1x1,
          archetype: mapArchetypeToSpatial(minion.archetype),
          occupiedNodes: [GridNode(column: node.column, row: node.row, occupantUnitId: minion.id)],
          level: minion.level,
          maxHp: minion.maxHp,
          hp: minion.currentHp,
          maxArmor: minion.defense,
          armor: minion.defense,
          attack: (minion.attack * 1.15).round(),
          speed: minion.speed,
          armorPenetrationBonus: 0.25,
          apRateMultiplier: 1.15,
          customAssetPath: minion.customAvatarAsset,
        ));
      }
    } else {
      for (int i = 0; i < min(5, waveEntities.length); i++) {
        final e = waveEntities[i];
        final bool isVanguard = e.isFrontlineOverride ??
            (e.slot == FormationSlot.front1 || e.slot == FormationSlot.front2 || e.slot == FormationSlot.front3);
        final int targetRow = isVanguard ? 0 : (e.archetype == Archetype.support || e.archetype == Archetype.occultist ? 2 : 1);
        final int targetCol = i % 3;

        enemyUnits.add(CombatUnitState(
          id: e.id,
          name: e.name,
          templateId: e.speciesId,
          isPlayer: false,
          footprint: e.isBoss ? UnitFootprint.quadColossus2x2 : UnitFootprint.single1x1,
          archetype: mapArchetypeToSpatial(e.archetype, isBoss: e.isBoss),
          occupiedNodes: e.isBoss
              ? [
                  GridNode(column: 1, row: 0, occupantUnitId: e.id),
                  GridNode(column: 2, row: 0, occupantUnitId: e.id),
                  GridNode(column: 1, row: 1, occupantUnitId: e.id),
                  GridNode(column: 2, row: 1, occupantUnitId: e.id),
                ]
              : [GridNode(column: targetCol, row: targetRow, occupantUnitId: e.id)],
          isDisplacementImmune: e.isBoss,
          isSlagCarapaceActive: e.isBoss,
          level: e.level,
          maxHp: e.maxHp,
          hp: e.currentHp,
          maxArmor: e.defense,
          armor: e.defense,
          attack: (e.attack * 1.15).round(),
          speed: e.speed,
          armorPenetrationBonus: 0.25,
          apRateMultiplier: 1.15,
          customAssetPath: e.customAvatarAsset,
        ));
      }
    }
  }

  /// Advances the encounter to the next enemy wave when all current enemies are defeated
  bool advanceToNextWaveIfPending() {
    if (enemyUnits.isEmpty || enemyUnits.any((u) => u.isAlive)) return false;
    if (currentWaveIndex >= totalWaves || currentWaveIndex >= _allEnemyWaves.length) return false;

    final nextWaveEntities = _allEnemyWaves[currentWaveIndex];
    currentWaveIndex++;
    final isFinalBossWave = isBossEncounterFlag && currentWaveIndex == totalWaves;
    _spawnEnemyWaveEntities(nextWaveEntities, isBossWave: isFinalBossWave);

    // Recover surviving player squad (+20% Max HP & +15 Aegis Shield & +1 Focus)
    for (final ally in playerUnits.where((u) => u.isAlive)) {
      final healAmt = max(25, (ally.maxHp * 0.20).round());
      ally.hp = min(ally.maxHp, ally.hp + healAmt);
      ally.aegisShield += 15; ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      _recordUnitHealing(ally.id, healAmt);
      _recordUnitShielding(ally.id, 15);
    }
    focus = min(maxFocus, focus + 1);

    lastBannerMessage = '⚔️ WAVE $currentWaveIndex/$totalWaves: ENEMY REINFORCEMENTS APPROACHING! (+20% Squad HP & +1 Focus)';
    addLog('=== WAVE $currentWaveIndex/$totalWaves ENGAGED: ${enemyUnits.length} hostile vessels entered the arena! Surviving allies restored +20% HP & +1 Focus. ===');
    notifyListeners();
    return true;
  }

  /// Maps an Archetype to a tactical UnitArchetype for 2.5D spatial combat
  static UnitArchetype mapArchetypeToSpatial(Archetype arc, {bool isBoss = false}) {
    if (isBoss) return UnitArchetype.colossusBehemoth;
    switch (arc) {
      case Archetype.juggernaut:
        return UnitArchetype.vanguardMelee;
      case Archetype.assassin:
      case Archetype.skirmisher:
      case Archetype.marksman:
        return UnitArchetype.reachMidline;
      case Archetype.occultist:
      case Archetype.support:
        return UnitArchetype.backlineCaster;
    }
  }

  /// Configures a dynamic 2.5D spatial encounter from Campaign Map entities
  void setupCampaignEncounter({
    List<UnitEntity>? playerEntities,
    required List<UnitEntity> enemyEntities,
    List<List<UnitEntity>>? enemyWaves,
    bool isBoss = false,
    String? title,
    String? description,
    RelicService? relicService,
    GeneralCommandService? activeCommandService,
    PlinthService? activePlinthService,
  }) {
    if (title != null) encounterTitle = title;
    if (description != null) encounterDescription = description;
    if (activeCommandService != null) commandService = activeCommandService;
    if (activePlinthService != null) plinthService = activePlinthService;
    isBossEncounterFlag = isBoss;

    playerUnits.clear();
    enemyUnits.clear();
    _allEnemyWaves.clear();
    if (enemyWaves != null && enemyWaves.isNotEmpty) {
      _allEnemyWaves.addAll(enemyWaves);
    } else {
      _allEnemyWaves.add(enemyEntities);
    }
    currentWaveIndex = 1;
    totalWaves = _allEnemyWaves.length;

    drawPile.clear();
    hand.clear();
    burnPit.clear();
    combatLogs.clear();
    _enragedBossIds.clear();
    worldBossRageStacks = 0;
    unitDamageDealt.clear();
    unitDamageTaken.clear();
    unitHealingDone.clear();
    unitShieldingDone.clear();
    unitCinderGenerated.clear();
    totalDamageDealt = 0;
    totalDamageTaken = 0;
    totalHealingDone = 0;
    totalShieldingDone = 0;
    totalCinderGenerated = 0;
    bleedDetonationsCount = 0;
    solarIgnitionsCount = 0;
    interruptsCount = 0;
    totalActionsCount = 0;
    playerTurnDecisionsCount = 0;
    currentTick = 0;
    phaseElapsedTicks = 0;
    isSuddenDeathVictory = false;
    isSuddenDeathDefeat = false;
    _triggeredBossHpThresholds.clear();
    _slainEnemyIds.clear();
    isRunning = false;
    isPreBattlePhase = true;
    focus = isBoss ? 5 : 3;
    maxFocus = isBoss ? 8 : 7;
    isBulletTime = false;
    hasClaimedEncounterVictoryLoot = false;
    skillTreeState.resetAllCooldowns();

    // --- POPULATE ENEMY UNITS ONTO SPATIAL GRID ---
    _spawnEnemyWaveEntities(
      _allEnemyWaves.first,
      isBossWave: isBoss && totalWaves == 1,
    );

    // --- POPULATE PLAYER SQUAD ONTO SPATIAL GRID ---
    if (playerEntities != null && playerEntities.isNotEmpty) {
      final activeGen = commandService?.activeGeneralType;
      final double morriganSpeedMult = activeGen == GeneralType.morrigan ? 1.10 : 1.0;
      final double valeriaArmorMult = activeGen == GeneralType.valeria ? 1.25 : 1.0;

      // Tactical 3-Unit Formation (Ash Sculptor Commander + 2 Minions)
      final autoFormationNodes = [
        const GridNode(column: 1, row: 0), // Slot 0: Ash Sculptor (Frontline Mid)
        const GridNode(column: 0, row: 0), // Slot 1: Vanguard Minion (Frontline Top)
        const GridNode(column: 1, row: 2), // Slot 2: Caster Minion (Backline Mid)
      ];
      final Set<String> usedSpawnTiles = {};

      final int squadCount = min(3, playerEntities.length);
      for (int i = 0; i < squadCount; i++) {
        final p = playerEntities[i];

        // Apply Equipped Relic Bonuses, Plinth Material Passives, & Active Commander Aura
        final relicBonuses = relicService?.calculateBonuses(p.id) ?? const UnitRelicBonuses();
        final double plinthAllMult = p.plinthMaterial == PlinthMaterial.gold ? 1.10 : 1.0;
        final double plinthAtkMult = p.plinthMaterial == PlinthMaterial.obsidian ? 1.10 : plinthAllMult;
        final double plinthDefMult = (p.plinthMaterial == PlinthMaterial.iron ? 1.15 : plinthAllMult) * valeriaArmorMult;

        final effectiveAtk = ((p.attack + relicBonuses.bonusAttack) * plinthAtkMult).round();
        final effectiveDef = ((p.defense + relicBonuses.bonusDefense) * plinthDefMult).round();
        final effectiveMaxHp = ((p.maxHp + relicBonuses.bonusHp) * plinthAllMult).round();
        final effectiveHp = ((p.currentHp + relicBonuses.bonusHp) * plinthAllMult).round();
        final effectiveSpd = ((p.speed + relicBonuses.bonusSpeed) * plinthAllMult * morriganSpeedMult).round();
        final effectiveGraftId = p.graftedTraitId ?? (p.plinthMaterial == PlinthMaterial.bone ? 'plinth_vampiric_bone' : null);

        // Enforce: Slot 0 = Commander Sculptor, Slot 1 & 2 = Player's chosen Retinue Minions
        final bool isCommanderLead = (i == 0);
        final bool isCorruptedCompanion = (i > 0) &&
            (p.speciesId.contains('ash_sculptor') ||
             p.speciesId.contains('vladislav') ||
             p.name.contains('Sculptor') ||
             p.id.contains('sculptor') ||
             p.id.contains('vladislav'));

        // The protagonist commander is ALWAYS The Ash Sculptor (original knight)
        const String commanderName = 'The Ash Sculptor';
        final String commanderAsset = skillTreeState.activePortraitAsset;
        const String commanderTemplate = 'ash_sculptor';

        final String unitId = isCommanderLead
            ? 'ash_sculptor'
            : (isCorruptedCompanion ? (i == 1 ? 'iron_footman' : 'grave_duelist') : p.id);
        GridNode autoNode = autoFormationNodes[i];
        final savedPos = savedPlayerFormation[unitId];
        if (savedPos != null &&
            savedPos.col >= 0 &&
            savedPos.col <= 2 &&
            savedPos.row >= 0 &&
            savedPos.row <= 2 &&
            !usedSpawnTiles.contains('${savedPos.col},${savedPos.row}')) {
          autoNode = GridNode(column: savedPos.col, row: savedPos.row);
        } else if (usedSpawnTiles.contains('${autoNode.column},${autoNode.row}')) {
          GridNode? fallbackNode;
          for (final candidate in autoFormationNodes) {
            if (!usedSpawnTiles.contains('${candidate.column},${candidate.row}')) {
              fallbackNode = candidate;
              break;
            }
          }
          if (fallbackNode == null) {
            for (int r = 0; r <= 2 && fallbackNode == null; r++) {
              for (int c = 0; c <= 2; c++) {
                if (!usedSpawnTiles.contains('$c,$r')) {
                  fallbackNode = GridNode(column: c, row: r);
                  break;
                }
              }
            }
          }
          if (fallbackNode != null) autoNode = fallbackNode;
        }
        if (i < maxDeployableUnits) {
          usedSpawnTiles.add('${autoNode.column},${autoNode.row}');
        }

        // Stagger unit starting AP so turns and incoming hits occur asynchronously
        final int finalSpeed = isCommanderLead
            ? 115
            : (isCorruptedCompanion ? (i == 1 ? 95 : 125) : effectiveSpd);
        final int initialAp = isCommanderLead
            ? 0
            : (i == 1 ? 2500 : 5000);

        final String unitName = isCommanderLead
            ? commanderName
            : (isCorruptedCompanion ? (i == 1 ? 'Iron Footman' : 'Grave Duelist') : p.name);
        final String unitTemplate = isCommanderLead
            ? commanderTemplate
            : (isCorruptedCompanion ? (i == 1 ? 'iron_footman' : 'grave_duelist') : p.speciesId);
        final String? unitAsset = isCommanderLead
            ? commanderAsset
            : (isCorruptedCompanion
                ? (i == 1 ? 'assets/images/iron_footman_idle.png' : 'assets/images/grave_duelist.png')
                : p.customAvatarAsset);
        final UnitArchetype unitArchetype = isCommanderLead
            ? UnitArchetype.vanguardMelee
            : (isCorruptedCompanion
                ? (i == 1 ? UnitArchetype.vanguardMelee : UnitArchetype.reachMidline)
                : mapArchetypeToSpatial(p.archetype));

        final int sculptorMaxHp = isCommanderLead
            ? (effectiveMaxHp * skillTreeState.sculptorHpMultiplier * skillTreeState.passiveHpMultiplier).round() + skillTreeState.allocatedBonusHp
            : effectiveMaxHp;
        final int sculptorHp = isCommanderLead
            ? (effectiveHp * skillTreeState.sculptorHpMultiplier * skillTreeState.passiveHpMultiplier).round() + skillTreeState.allocatedBonusHp
            : effectiveHp;
        final int sculptorArmor = isCommanderLead
            ? (effectiveDef * skillTreeState.sculptorDefMultiplier).round() + skillTreeState.passiveBonusArmor + skillTreeState.allocatedBonusDef
            : effectiveDef;
        final int sculptorAtk = isCommanderLead
            ? (effectiveAtk * skillTreeState.sculptorAtkMultiplier * skillTreeState.passiveAtkMultiplier).round() + skillTreeState.allocatedBonusAtk
            : effectiveAtk;
        final int sculptorSpd = isCommanderLead
            ? finalSpeed + skillTreeState.passiveBonusSpeed + skillTreeState.allocatedBonusSpeed
            : finalSpeed;

        final int spindleApBonus = spindleTier >= 3 ? 1500 : (spindleTier == 2 ? 500 : 0);
        final int spindleCinderBonus = spindleTier >= 3 ? 25 : (spindleTier == 2 ? 10 : 0);
        final int bonusStartingCinders = isCommanderLead
            ? (spindleCinderBonus + skillTreeState.passiveStartingCinders + relicBonuses.bonusStartingCinders)
            : 0;
        if (bonusStartingCinders > 0) {
          totalCinderGenerated += bonusStartingCinders;
          unitCinderGenerated[unitId] = (unitCinderGenerated[unitId] ?? 0) + bonusStartingCinders;
        }
        final double spindleApRateBonus = spindleTier >= 3 ? 0.10 : 0.0;

        playerUnits.add(CombatUnitState(
          id: unitId,
          name: unitName,
          templateId: unitTemplate,
          isPlayer: true,
          isAshSculptor: isCommanderLead,
          crucibleCinders: isCommanderLead ? min(100, 5 + spindleCinderBonus + skillTreeState.passiveStartingCinders + relicBonuses.bonusStartingCinders) : 0,
          customAssetPath: unitAsset,
          footprint: UnitFootprint.single1x1,
          archetype: unitArchetype,
          occupiedNodes: i < maxDeployableUnits
              ? [
                  GridNode(column: autoNode.column, row: autoNode.row, occupantUnitId: unitId),
                ]
              : [],
          level: p.level,
          maxHp: sculptorMaxHp,
          hp: sculptorHp,
          maxArmor: sculptorArmor,
          armor: sculptorArmor,
          attack: sculptorAtk,
          speed: sculptorSpd,
          currentAp: initialAp + spindleApBonus,
          nativeTraitId: p.nativeTraitId,
          graftedTraitId: effectiveGraftId,
          chiseledTraitIds: p.chiseledTraitIds,
          critRateBonus: relicBonuses.bonusCritRate +
              (isCommanderLead
                  ? (skillTreeState.passiveCritRateBonus + skillTreeState.allocatedBonusCritRate)
                  : 0.0),
          critDamageBonus: relicBonuses.bonusCritDamage + (isCommanderLead ? skillTreeState.passiveCritDamageBonus : 0.0),
          armorPenetrationBonus: relicBonuses.bonusArmorPenetration,
          apRateMultiplier: 1.0 + spindleApRateBonus + (relicBonuses.bonusUltimateCharge * 0.4),
          ultimateChargeBonus: relicBonuses.bonusUltimateCharge,
          lifestealBonus: relicBonuses.bonusLifesteal + (isCommanderLead ? skillTreeState.passiveLifestealBonus : 0.0),
          bonusCinderPerAttack: relicBonuses.bonusCinderPerAttack,
          bonusAoeDamage: relicBonuses.bonusAoeDamage,
          bonusHealShieldPotency: relicBonuses.bonusHealShieldPotency,
        ));
      }
    } else {
      // Default fallback player squad (Ash & Stone Order)
      setupSunderAtAshenGate();
      return;
    }

    // --- APPLY MASTER PLINTH BLESSINGS & SOCKETED TITAN CORE RESONANCE ---
    if (plinthService != null) {
      final master = plinthService!.activeMasterPlinth;
      final tier = plinthService!.getTier(master.id);
      final core = plinthService!.activeSocketedCore;

      if (master.id == 'obsidian_bulwark') {
        final bonusAegis = 25 * tier;
        for (final ally in playerUnits.where((u) => u.archetype == UnitArchetype.vanguardMelee)) {
          ally.maxArmor = (ally.maxArmor * (1.0 + 0.15 * tier)).round();
          ally.armor = ally.maxArmor;
          ally.aegisShield += bonusAegis;
          ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitShielding(ally.id, bonusAegis);
        }
        addLog('🛡️ PLINTH BLESSING: Obsidian Bulwark (Tier $tier) grants +$bonusAegis Aegis Shield to Vanguards!');
      } else if (master.id == 'cinder_spire') {
        focus = min(maxFocus, focus + tier);
        for (final caster in playerUnits.where((u) => u.archetype == UnitArchetype.backlineCaster)) {
          caster.attack = (caster.attack * (1.0 + 0.15 * tier)).round();
        }
        addLog('🔥 PLINTH BLESSING: Cinder Spire (Tier $tier) grants +$tier Initial Focus & +${15 * tier}% Spell Power!');
      } else if (master.id == 'strigoi_runestone') {
        for (final mid in playerUnits.where((u) => u.archetype == UnitArchetype.reachMidline)) {
          mid.speed += 15 * tier;
        }
        addLog('🩸 PLINTH BLESSING: Strigoi Runestone (Tier $tier) infuses Midliners with +${15 * tier} Speed!');
      } else if (master.id == 'titans_foundation') {
        addLog('🗿 PLINTH BLESSING: Titan\'s Foundation (Tier $tier) empowers squad with Colossus Posture!');
      }

      if (core != null) {
        addLog('⚡ CORE RESONANCE: ${core.name} (${core.passiveTitle}) active on pedestal!');
      }
    }

    // --- APPLY PLINTH CHISELED SOUL-TRAITS (GDD Sec 6.1) ---
    for (final ally in playerUnits) {
      if (ally.chiseledTraitIds.contains('solar_resonance')) {
        ally.aegisShield += 35;
        ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(ally.id, 35);
        addLog('✨ PLINTH CHISEL: ${ally.name} resonates with Solar Filigree (+35 Aegis Shield)!');
      }
      if (ally.chiseledTraitIds.contains('colossus_sinew')) {
        ally.maxHp += 150;
        ally.hp += 150;
        ally.maxStagger = (ally.maxStagger * 1.30).round();
        addLog('🗿 PLINTH CHISEL: ${ally.name} fortified with Colossus Sinew (+150 HP)!');
      }
    }

    // Cards Setup: Deal Commander's Custom Grimoire Orders alongside Sovereign Tactics!
    final customGrimoireCards = commandService
            ?.getActiveGrimoireDeck()
            .map(mapGeneralOrderToSpatialCard)
            .toList() ??
        const <SpatialCombatCard>[];

    if (customGrimoireCards.isNotEmpty) {
      // Deal up to 2 equipped Commander Grimoire spells directly into opening hand + 1 Sovereign card
      hand.add(customGrimoireCards.first);
      if (customGrimoireCards.length > 1) {
        hand.add(customGrimoireCards[1]);
      } else {
        hand.add(const SpatialCombatCard(
          id: 'phalanx_intercept',
          name: 'Phalanx Intercept',
          focusCost: 2,
          description: 'Fortifies ally in Frontline with +35 Armor & taunt barrier.',
          pattern: TargetPattern.singleTarget,
        ));
      }
      hand.add(const SpatialCombatCard(
        id: 'stoke_the_embers',
        name: 'Stoke the Embers',
        focusCost: 1,
        description: 'Exhaust or burn to generate immediate +1 Focus & draw sovereign cards.',
        pattern: TargetPattern.singleTarget,
      ));
      for (int i = 2; i < customGrimoireCards.length; i++) {
        drawPile.add(customGrimoireCards[i]);
      }
      drawPile.add(const SpatialCombatCard(
        id: 'phalanx_intercept',
        name: 'Phalanx Intercept',
        focusCost: 2,
        description: 'Fortifies ally in Frontline with +35 Armor & taunt barrier.',
        pattern: TargetPattern.singleTarget,
      ));
      drawPile.add(const SpatialCombatCard(
        id: 'searing_brand',
        name: 'Searing Brand',
        focusCost: 2,
        description: 'Strikes enemy node and ignites cross pattern for 90 radiant damage.',
        pattern: TargetPattern.stAshlarCross,
        damageMultiplier: 1.2,
      ));
    } else {
      hand.addAll([
        const SpatialCombatCard(
          id: 'phalanx_intercept',
          name: 'Phalanx Intercept',
          focusCost: 2,
          description: 'Fortifies ally in Frontline with +35 Armor & taunt barrier.',
          pattern: TargetPattern.singleTarget,
        ),
        const SpatialCombatCard(
          id: 'searing_brand',
          name: 'Searing Brand',
          focusCost: 2,
          description: 'Strikes enemy node and ignites cross pattern for 90 radiant damage.',
          pattern: TargetPattern.stAshlarCross,
          damageMultiplier: 1.2,
        ),
        const SpatialCombatCard(
          id: 'stoke_the_embers',
          name: 'Stoke the Embers',
          focusCost: 1,
          description: 'Exhaust or burn to generate immediate +1 Focus & draw sovereign cards.',
          pattern: TargetPattern.singleTarget,
        ),
      ]);
    }

    if (isBoss || enemyUnits.any((u) => u.hasBreakBar)) {
      if (!hand.any((c) => c.id == 'smite_the_calcified')) {
        hand.add(const SpatialCombatCard(
          id: 'smite_the_calcified',
          name: 'Smite the Calcified',
          focusCost: 3,
          description: 'Kinetic strike (2.5x ATK). Deals +50 Break Bar Stagger damage & shatters Carapace!',
          pattern: TargetPattern.singleTarget,
          damageMultiplier: 2.5,
          armorShredPercent: 50,
        ));
      }
    }

    drawPile.addAll([
      const SpatialCombatCard(
        id: 'smite_the_calcified',
        name: 'Smite the Calcified',
        focusCost: 4,
        description: 'Kinetic strike (2.5x ATK). If target PRR > 40%, shatters armor by 50%!',
        pattern: TargetPattern.singleTarget,
        damageMultiplier: 2.5,
        armorShredPercent: 50,
      ),
      const SpatialCombatCard(
        id: 'sun_ashlar_wrath',
        name: 'Wrath of Ashlar',
        focusCost: 3,
        description: 'Radiant cross beam hitting North, South, East, West.',
        pattern: TargetPattern.stAshlarCross,
        damageMultiplier: 1.8,
      ),
      const SpatialCombatCard(
        id: 'sun_king_cataclysm',
        name: 'Cataclysm of the Sun-King',
        focusCost: 5,
        description: 'APEX RITE: Unleashes solar pillar incinerating enemy column for 260 DMG & dispelling intents!',
        pattern: TargetPattern.piercingColumnSkewer,
        damageMultiplier: 3.2,
      ),
      const SpatialCombatCard(
        id: 'revive_vitae',
        name: 'Infused Vitae Resurgence',
        focusCost: 3,
        description: 'SOVEREIGN SLIP: Resurrects downed plinth with 50% HP & 6-tick invulnerability (-20% max HP Soul Fracture).',
        pattern: TargetPattern.singleTarget,
      ),
    ]);

    if (commandService != null) {
      addLog('Active Commander Aura: $activeCommanderAuraLabel (${commandService!.currentProfile.name}).');
    }
    addLog('Encounter Initialized: $encounterTitle (Wave $currentWaveIndex/$totalWaves).');
    notifyListeners();
  }

  void dispatchAction(SpatialActionEvent event) {
    totalActionsCount++;
    activeActionEvent = event;
    if (event.damage > 0) {
      if (event.isPlayerAttacker) {
        totalDamageDealt += event.damage;
        unitDamageDealt[event.attackerId] = (unitDamageDealt[event.attackerId] ?? 0) + event.damage;
      } else {
        totalDamageTaken += event.damage;
        unitDamageTaken[event.targetId] = (unitDamageTaken[event.targetId] ?? 0) + event.damage;
      }
    }
    // Also record secondary target damage
    if (event.secondaryTargetHits.isNotEmpty) {
      event.secondaryTargetHits.forEach((secId, secDmg) {
        if (event.isPlayerAttacker) {
          totalDamageDealt += secDmg;
          unitDamageDealt[event.attackerId] = (unitDamageDealt[event.attackerId] ?? 0) + secDmg;
        } else {
          totalDamageTaken += secDmg;
          unitDamageTaken[secId] = (unitDamageTaken[secId] ?? 0) + secDmg;
        }
      });
    }
    if (event.isHeal && !event.isPlayerAttacker) {
      final int amt = event.healAmount > 0 ? event.healAmount : (event.damage > 0 ? event.damage : 100);
      totalHealingDone += amt;
    }
    if (event.skillName.contains('Vitae Eruption') || event.skillName.contains('Bloodnova')) {
      bleedDetonationsCount++;
    }
    notifyListeners();
  }

  void clearActiveAction() {
    activeActionEvent = null;
    notifyListeners();
  }

  /// Sets up Encounter 4: "The Sunder at Ashen Gate" per GDD v3.2 Spec
  void setupSunderAtAshenGate() {
    playerUnits.clear();
    enemyUnits.clear();
    drawPile.clear();
    hand.clear();
    burnPit.clear();
    combatLogs.clear();
    _enragedBossIds.clear();
    worldBossRageStacks = 0;
    unitDamageDealt.clear();
    unitDamageTaken.clear();
    unitHealingDone.clear();
    unitShieldingDone.clear();
    unitCinderGenerated.clear();
    totalDamageDealt = 0;
    totalDamageTaken = 0;
    totalHealingDone = 0;
    totalShieldingDone = 0;
    totalCinderGenerated = 0;
    bleedDetonationsCount = 0;
    currentTick = 0;
    isRunning = false;
    isPreBattlePhase = true;
    focus = 3;
    maxFocus = 7;
    isBulletTime = false;
    hasClaimedEncounterVictoryLoot = false;
    focusedEnemyUnitId = null;
    _lastPlagueFeastTick = -999;
    skillTreeState.resetAllCooldowns();

    // --- ENEMY SQUAD: PYRE SYNOD COHORT ---
    // Gorgoroth the Flayed: 2x2 Quad-Colossus Behemoth Boss occupying 4 tiles (Cols 1-2, Rows 0-1)
    final gorgoroth = CombatUnitState(
      id: 'gorgoroth_boss',
      name: 'Gorgoroth the Flayed',
      templateId: 'gorgoroth_boss',
      isPlayer: false,
      footprint: UnitFootprint.quadColossus2x2,
      occupiedNodes: [
        const GridNode(column: 1, row: 0, occupantUnitId: 'gorgoroth_boss'), // Col 2 Front (Anchor)
        const GridNode(column: 2, row: 0, occupantUnitId: 'gorgoroth_boss'), // Col 3 Front
        const GridNode(column: 1, row: 1, occupantUnitId: 'gorgoroth_boss'), // Col 2 Mid
        const GridNode(column: 2, row: 1, occupantUnitId: 'gorgoroth_boss'), // Col 3 Mid
      ],
      isDisplacementImmune: true,
      maxHp: 2400,
      hp: 2400,
      maxArmor: 75,
      armor: 75,
      attack: 110,
      speed: 70,
      isSlagCarapaceActive: true,
      maxStagger: 180,
      stagger: 180,
    );

    // Cinder Witch: 1x1 Arcanum in Col 1 Backline (Col index 0, Row 2)
    final cinderWitch = CombatUnitState(
      id: 'cinder_witch',
      name: 'Cinder Witch',
      templateId: 'cinder_witch',
      isPlayer: false,
      archetype: UnitArchetype.backlineCaster,
      footprint: UnitFootprint.single1x1,
      occupiedNodes: [
        const GridNode(column: 0, row: 2, occupantUnitId: 'cinder_witch'),
      ],
      maxHp: 320,
      hp: 320,
      maxArmor: 15,
      armor: 15,
      attack: 65,
      speed: 110,
    );

    // Pyre Zealot: 1x1 Flanker in Col 0 Frontline (Top Lane)
    final pyreZealot = CombatUnitState(
      id: 'pyre_zealot',
      name: 'Pyre Zealot',
      templateId: 'pyre_zealot',
      isPlayer: false,
      archetype: UnitArchetype.vanguardMelee,
      footprint: UnitFootprint.single1x1,
      occupiedNodes: [
        const GridNode(column: 2, row: 2, occupantUnitId: 'pyre_zealot'),
      ],
      maxHp: 410,
      hp: 410,
      maxArmor: 25,
      armor: 25,
      attack: 85,
      speed: 125,
    );

    enemyUnits.addAll([gorgoroth, cinderWitch, pyreZealot]);
    skillTreeState.configureDefaultsForGeneral(commandService?.activeGeneralType ?? GeneralType.malakor);

    // --- PLAYER SQUAD: ASH & STONE ORDER ---
    // --- PLAYER SQUAD: THE ASH SCULPTOR & SCULPTED RETINUE ---
    // 1. The Ash Sculptor: Commander protagonist (Grave Warden Archetype)
    final ashSculptor = CombatUnitState(
      id: 'ash_sculptor',
      name: 'The Ash Sculptor',
      templateId: 'ash_sculptor',
      isPlayer: true,
      isAshSculptor: true,
      crucibleCinders: 15,
      archetype: UnitArchetype.vanguardMelee,
      footprint: UnitFootprint.single1x1,
      occupiedNodes: [
        const GridNode(column: 1, row: 0, occupantUnitId: 'ash_sculptor'),
      ],
      maxHp: 640,
      hp: 640,
      maxArmor: 60,
      armor: 60,
      attack: 88,
      speed: 115,
      currentAp: 0,
      ultimateGauge: 100,
      ultimateCooldown: 0,
    );

    // 2. Iron Footman: Frontline Protector Retinue (Living Rampart)
    final tombstoneSentinel = CombatUnitState(
      id: 'iron_footman',
      name: 'Iron Footman',
      templateId: 'iron_footman',
      customAssetPath: 'assets/images/iron_footman_idle.png',
      isPlayer: true,
      archetype: UnitArchetype.vanguardMelee,
      footprint: UnitFootprint.single1x1,
      occupiedNodes: [
        const GridNode(column: 0, row: 0, occupantUnitId: 'iron_footman'),
      ],
      maxHp: 520,
      hp: 520,
      maxArmor: 55,
      armor: 55,
      attack: 58,
      speed: 95,
      currentAp: 2500,
      ultimateGauge: 100,
      ultimateCooldown: 0,
    );

    // 3. Grave Duelist: Opportunist Flanker Retinue (Shadow Ambush on Brands/Crits)
    final cryptStalker = CombatUnitState(
      id: 'grave_duelist',
      name: 'Grave Duelist',
      templateId: 'grave_duelist',
      customAssetPath: 'assets/images/grave_duelist.png',
      isPlayer: true,
      archetype: UnitArchetype.reachMidline,
      footprint: UnitFootprint.single1x1,
      occupiedNodes: [
        const GridNode(column: 0, row: 1, occupantUnitId: 'grave_duelist'),
      ],
      moveRange: 2,
      maxHp: 340,
      hp: 340,
      maxArmor: 25,
      armor: 25,
      attack: 82,
      speed: 125,
      currentAp: 5000,
      ultimateGauge: 100,
      ultimateCooldown: 0,
    );

    // 1 Commander + 2 Minions Formation
    playerUnits.addAll([ashSculptor, tombstoneSentinel, cryptStalker]);

    // Cards Setup
    hand.addAll([
      const SpatialCombatCard(
        id: 'phalanx_intercept',
        name: 'Phalanx Intercept',
        focusCost: 2,
        description: 'Fortifies ally in Frontline with +35 Armor & taunt barrier.',
        pattern: TargetPattern.singleTarget,
      ),
      const SpatialCombatCard(
        id: 'searing_brand',
        name: 'Searing Brand',
        focusCost: 2,
        description: 'Strikes enemy node and ignites cross pattern for 90 radiant damage.',
        pattern: TargetPattern.stAshlarCross,
        damageMultiplier: 1.2,
      ),
      const SpatialCombatCard(
        id: 'stoke_the_embers',
        name: 'Stoke the Embers',
        focusCost: 1,
        description: 'Exhaust or burn to generate immediate +1 Focus & draw sovereign cards.',
        pattern: TargetPattern.singleTarget,
      ),
    ]);

    drawPile.addAll([
      const SpatialCombatCard(
        id: 'smite_the_calcified',
        name: 'Smite the Calcified',
        focusCost: 4,
        description: 'Kinetic strike (2.5x ATK). If target PRR > 40%, shatters armor by 50%!',
        pattern: TargetPattern.singleTarget,
        damageMultiplier: 2.5,
        armorShredPercent: 50,
      ),
      const SpatialCombatCard(
        id: 'sun_ashlar_wrath',
        name: 'Wrath of Ashlar',
        focusCost: 3,
        description: 'Radiant cross beam hitting North, South, East, West.',
        pattern: TargetPattern.stAshlarCross,
        damageMultiplier: 1.8,
      ),
      const SpatialCombatCard(
        id: 'sun_king_cataclysm',
        name: 'Cataclysm of the Sun-King',
        focusCost: 5,
        description: 'APEX RITE: Unleashes solar pillar incinerating enemy column for 260 DMG & dispelling intents!',
        pattern: TargetPattern.piercingColumnSkewer,
        damageMultiplier: 3.2,
      ),
      const SpatialCombatCard(
        id: 'revive_vitae',
        name: 'Infused Vitae Resurgence',
        focusCost: 3,
        description: 'SOVEREIGN SLIP: Resurrects downed plinth with 50% HP & 6-tick invulnerability (-20% max HP Soul Fracture).',
        pattern: TargetPattern.singleTarget,
      ),
      const SpatialCombatCard(
        id: 'sanguine_siphon',
        name: 'Sanguine Siphon',
        focusCost: 2,
        description: 'Drains 85 HP from enemy, applies 3 Bleed stacks, and heals lowest ally for 100% of damage dealt.',
        pattern: TargetPattern.singleTarget,
        damageMultiplier: 1.4,
        bleedStacks: 3,
      ),
      const SpatialCombatCard(
        id: 'vitae_eruption',
        name: 'Vitae Eruption',
        focusCost: 3,
        description: 'Bloodnova across entire enemy frontline row: deals 120 DMG and detonates +20 bonus damage per bleed stack!',
        pattern: TargetPattern.horizontalRowScythe,
        damageMultiplier: 1.6,
      ),
    ]);

    addLog('Encounter Initialized: The Sunder at Ashen Gate.');
    notifyListeners();
  }

  void addLog(String message) {
    combatLogs.insert(0, '[Tick $currentTick] $message');
    if (combatLogs.length > 50) {
      combatLogs.removeLast();
    }
    notifyListeners();
  }

  double combatPacingSpeed = 1.0; // 1.0 = 1.0x, 1.5 = 1.5x, 2.0 = 2.0x, 3.0 = 3.0x

  void cycleCombatSpeed() {
    if (combatPacingSpeed == 1.0) {
      combatPacingSpeed = 1.5;
    } else if (combatPacingSpeed == 1.5) {
      combatPacingSpeed = 2.0;
    } else if (combatPacingSpeed == 2.0) {
      combatPacingSpeed = 3.0;
    } else {
      combatPacingSpeed = 1.0;
    }
    if (!isBulletTime) {
      simulationSpeed = combatPacingSpeed;
    }
    notifyListeners();
  }

  void setBulletTime(bool active) {
    isBulletTime = active;
    simulationSpeed = active ? 0.30 : combatPacingSpeed;
    notifyListeners();
  }

  /// 30 Hz Discrete Tick Execution
  void stepTick() {
    // If encounter is already decided, halt simulation immediately!
    if (isVictory || isDefeat) {
      if (isVictory && !hasClaimedEncounterVictoryLoot) {
        claimVictoryRewards();
      }
      isRunning = false;
      return;
    }

    // Rank & Rite Spec Sec 2: If execution is paused awaiting player tactical decision, pause simulation!
    if (isTurnExecutionPaused && activeActingUnit != null && !isAutoBattleMode) {
      isRunning = false;
      return;
    }

    // Advance Commander Skill Cooldowns (30 ticks = 1 second)
    // Cooldown timers continue ticking uninterrupted during active combat!
    skillTreeState.updateCooldowns(1.0 / 30.0);

    // If a skill or attack cut-in is currently resolving on screen, pause other unit attacks
    // so other units only attack cleanly when it is their turn in turn order!
    if (isActionPauseEnabled && activeActionEvent != null) {
      return;
    }

    currentTick++;

    // World Boss escalating rage: every 15s (450 ticks), the World Boss gains
    // a permanent Rage stack (+35% ATK, +15% Armor, +12% SPD) so stalling is
    // punished and the raid steadily escalates toward a lethal frenzy.
    final int targetRageStacks = currentTick ~/ 450;
    if (targetRageStacks > worldBossRageStacks) {
      final wb = enemyUnits.where((u) => u.isAlive && u.id.startsWith('world_boss_')).firstOrNull;
      if (wb != null) {
        while (worldBossRageStacks < targetRageStacks) {
          worldBossRageStacks++;
          wb.attack = (wb.attack * 1.35).round();
          wb.armor = (wb.armor * 1.15).round();
          wb.speed = (wb.speed * 1.12).round();
        }
        final atkPct = ((pow(1.35, worldBossRageStacks) - 1) * 100).round();
        final spdPct = ((pow(1.12, worldBossRageStacks) - 1) * 100).round();
        lastBannerMessage = '🔥 WORLD BOSS RAGE x$worldBossRageStacks! (+$atkPct% ATK, +$spdPct% SPD)';
        addLog('🔥 WORLD BOSS RAGE x$worldBossRageStacks: ${wb.name} grows deadlier (+$atkPct% ATK, +$spdPct% SPD)!');
      }
    }

    if (isDebugInfiniteCinders) {
      final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
      if (sculptor != null) sculptor.crucibleCinders = 100;
    }

    // Quality of Life: Auto-cast highest-priority ready Commander skill when enabled
    if (autoCastCommanderSkills &&
        isRunning &&
        !isPreBattlePhase &&
        !isVictory &&
        !isDefeat &&
        activeActionEvent == null &&
        currentTick % 10 == 0 &&
        enemyUnits.any((e) => e.isAlive)) {
      final sculptor = playerUnits
          .where((u) => (u.isAshSculptor || u.id == 'ash_sculptor') && u.isAlive && !u.isStunned && !u.isFrozen)
          .firstOrNull;
      if (sculptor != null) {
        CrucibleSkillNode? bestSkill;
        for (int i = 0; i < 5; i++) {
          final candidate = skillTreeState.getSkillInSlot(i);
          if (candidate == null || !candidate.isUnlocked) continue;
          if (skillTreeState.getCooldownRemaining(candidate.id) > 0.0) continue;
          if (candidate.cinderCost > 0 && sculptor.crucibleCinders < candidate.cinderCost) continue;
          if (bestSkill == null || candidate.cinderCost > bestSkill.cinderCost) {
            bestSkill = candidate;
          }
        }
        if (bestSkill != null) {
          executeUnitAction(
            sculptor,
            isReposition: false,
            actionType: bestSkill.actionType,
          );
          return;
        }
      }
    }

    // Apply Active Minion Retinue Passives (Bulwark Oath: -15% Squad DMG Taken) & Keystone: Slag Fortress
    final bool hasLivingMinion = playerUnits.any((u) => !u.isAshSculptor && u.isAlive);
    final bool isSlagFortress = skillTreeState.isSlagFortressActive && hasLivingMinion;
    final double bulwarkMult = isBulwarkOathActive ? 0.85 : 1.0;
    final double fortressMult = isSlagFortress ? 0.80 : 1.0;
    for (final p in playerUnits.where((u) => u.isAlive)) {
      p.damageReductionMultiplier = bulwarkMult * fortressMult;
    }

    // Keystone: Molten Overdrive (+15 Cinders & +2,500 AP when enemy is slain)
    for (final enemy in enemyUnits.where((e) => !e.isAlive)) {
      if (!_slainEnemyIds.contains(enemy.id)) {
        _slainEnemyIds.add(enemy.id);
        if (skillTreeState.isMoltenOverdriveActive) {
          final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
          if (sculptor != null) {
            _grantSculptorCinders(sculptor, 15);
            sculptor.currentAp = min(SpatialCombatEngine.tickThreshold, sculptor.currentAp + 2500);
            addLog('🔥 [MOLTEN OVERDRIVE] ${enemy.name} slain! Ash Sculptor gains +15 Cinders (-> ${sculptor.crucibleCinders}/100) & +2,500 AP!');
          }
        }
      }
    }

    // Advance GDD Sec 7.1 Pacing Clock during active battle
    if (isRunning && !isPreBattlePhase && !isVictory && !isDefeat) {
      phaseElapsedTicks++;

      // Phase milestone alerts
      if (phaseElapsedTicks == warningChimeTicks) {
        lastBannerMessage = '⚠️ WARNING CHIME: 15s TO ASHEN RECKONING!';
        addLog('🔔 [WARNING CHIME] A deep tolling bell reverberates across the plains! Ashen Reckoning imminent.');
      } else if (phaseElapsedTicks == ashenReckoningTicks) {
        lastBannerMessage = '🔥 THE ASHEN RECKONING HAS BEGUN! (2.0x Dmg / -50% Heals)';
        addLog('🔥 [ASHEN RECKONING] Caustic white rain tears open the sky! 2.0x Damage dealt, -50% Healing received.');
      } else if (phaseElapsedTicks == terminalCollapseTicks) {
        lastBannerMessage = '💀 TERMINAL COLLAPSE! (15/s True Damage • Revives Disabled)';
        addLog('💀 [TERMINAL COLLAPSE] Ground fissures erupt! 15 true damage every second. Revives permanently disabled.');
      }

      // Terminal collapse miasma tick (every 30 ticks = 1 second)
      if (isTerminalCollapseActive && phaseElapsedTicks % 30 == 0) {
        final allLiving = [...playerUnits, ...enemyUnits].where((u) => u.isAlive).toList();
        for (final unit in allLiving) {
          unit.takeDamage(15, ignoreArmor: true, isPhysical: false);
        }
        addLog('⚡ [COLLAPSE MIASMA] Environmental necrotic pressure deals 15 true damage to all standing units!');
      }

      // Hard Cap Sudden Death / Titan Enrage Wipe
      if (currentPhase == EncounterPhase.hardCapWipe) {
        if (isBossEncounterFlag) {
          lastBannerMessage = '☠️ TITAN ENRAGE WIPE: The Colossus unleashes terminal extinction!';
          addLog('☠️ [ENRAGE WIPE] World Titan unleashes terminal extinction wave! Squad wiped.');
          for (final ally in playerUnits) {
            ally.hp = 0;
          }
          isSuddenDeathDefeat = true;
          isRunning = false;
        } else {
          // Skirmish / Elite: Highest Total Remaining EHP Wins!
          final double playerEhp = playerUnits.where((u) => u.isAlive).fold(0.0, (sum, u) => sum + u.ehp);
          final double enemyEhp = enemyUnits.where((u) => u.isAlive).fold(0.0, (sum, u) => sum + u.ehp);
          if (playerEhp >= enemyEhp) {
            lastBannerMessage = '🏆 SUDDEN DEATH VICTORY! Squad held higher remaining EHP!';
            addLog('🏆 [SUDDEN DEATH] Time limit reached! Player squad holds higher vitality ($playerEhp vs $enemyEhp EHP). Victory awarded!');
            isSuddenDeathVictory = true;
            isRunning = false;
          } else {
            lastBannerMessage = '☠️ SUDDEN DEATH DEFEAT! Opponents held higher vitality.';
            addLog('☠️ [SUDDEN DEATH] Time limit reached! Opposing forces held higher vitality ($enemyEhp vs $playerEhp EHP). Defeat.');
            isSuddenDeathDefeat = true;
            isRunning = false;
          }
        }
      }

      // GDD Sec 7.2: Monitor Boss Health thresholds (66% and 33%) for Phase Clock Resets
      final boss = enemyUnits.where((u) => u.footprint != UnitFootprint.single1x1 || u.id.contains('boss')).firstOrNull;
      if (boss != null && boss.maxHp > 0) {
        final hpRatio = boss.hp / boss.maxHp;
        if (hpRatio <= 0.66 && !_triggeredBossHpThresholds.contains(0.66)) {
          _triggeredBossHpThresholds.add(0.66);
          resetPhaseTimer('Boss 66% HP Phase Shift');
        } else if (hpRatio <= 0.33 && !_triggeredBossHpThresholds.contains(0.33)) {
          _triggeredBossHpThresholds.add(0.33);
          resetPhaseTimer('Boss 33% HP Phase Shift');
        }
      }
    }

    // Grimoire Card Draw: Draw 1 card every 90 ticks (~3.0 seconds) if hand has room (< 4 cards)
    if (currentTick % 90 == 0 && hand.length < 4) {
      if (drawPile.isEmpty && burnPit.isNotEmpty) {
        drawPile.addAll(burnPit);
        burnPit.clear();
        drawPile.shuffle();
        addLog('Grimoire reshuffled: ${drawPile.length} cards returned to draw pile.');
      }
      if (drawPile.isNotEmpty) {
        final drawn = drawPile.removeAt(0);
        hand.add(drawn);
        addLog('Grimoire: Drew sovereign card "${drawn.name}".');
        notifyListeners();
      }
    }

    // Focus Passive Accumulation: Lady Valeria fills 1 Focus per 40 ticks (~1.33 seconds).
    // GDD §4.3: If Commander is in downed state ("Severed Resonance"), Focus generation is throttled by 50% (80 ticks).
    final isCommanderDowned = playerUnits.any((u) => u.id == 'lady_valeria' && u.isDowned);
    final focusInterval = isCommanderDowned ? 80 : 40;
    if (currentTick % focusInterval == 0 && focus < maxFocus) {
      focus++;
      notifyListeners();
    }

    // Process Invulnerability Window Decay (e.g. 6 ticks = 0.2s after revive)
    for (final unit in [...playerUnits, ...enemyUnits]) {
      if (unit.invulnerabilityTicks > 0) {
        unit.invulnerabilityTicks--;
      }
    }

    // Bleed & Poison Ticks (Every 30 ticks = 1 second)
    if (currentTick % 30 == 0) {
      for (final unit in [...playerUnits, ...enemyUnits]) {
        if (unit.isAlive && unit.bleedStacks > 0) {
          final bleedDmg = (unit.bleedStacks * 18 * reckoningDamageMultiplier).round();
          unit.takeDamage(bleedDmg, ignoreArmor: true, isPhysical: true);
          addLog('${unit.name} suffers $bleedDmg Bleed damage (${unit.hp}/${unit.maxHp} HP).');
          if (!unit.isPlayer && isVitaeBondActive) {
            final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
            if (sculptor != null) {
              _grantSculptorCinders(sculptor, 3);
            }
          }
          dispatchAction(SpatialActionEvent(
            id: 'bleed_${currentTick}_${unit.id}',
            attackerId: 'status_bleed',
            attackerName: 'BLEED',
            skillName: 'Hemorrhage',
            targetId: unit.id,
            targetName: unit.name,
            damage: bleedDmg,
            isPlayerAttacker: false,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }

        // Poison Ticks (DoT Nature: true damage per second, GDD §6.1)
        if (unit.isAlive && unit.poisonStacks > 0) {
          final poisonDmg = (unit.poisonStacks * 14 * reckoningDamageMultiplier).round();
          unit.takeDamage(poisonDmg, ignoreArmor: true, isPhysical: false);
          addLog('${unit.name} suffers $poisonDmg Poison true damage (${unit.hp}/${unit.maxHp} HP, -${unit.poisonStacks * 2}% ATK/SPD).');
          dispatchAction(SpatialActionEvent(
            id: 'poison_${currentTick}_${unit.id}',
            attackerId: 'status_poison',
            attackerName: 'POISON',
            skillName: 'Caustic Toxin',
            targetId: unit.id,
            targetName: unit.name,
            damage: poisonDmg,
            isPlayerAttacker: false,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }

        // Burn Ticks (Every 30 ticks = 1 second)
        if (unit.isAlive && unit.burnDuration > 0) {
          unit.burnDuration = max(0, unit.burnDuration - 30);
          final burnDmg = (24 * reckoningDamageMultiplier).round();
          unit.takeDamage(burnDmg, ignoreArmor: false, isPhysical: false);
          addLog('${unit.name} burns for $burnDmg Fire damage (${unit.burnDuration ~/ 30}s remaining).');
          dispatchAction(SpatialActionEvent(
            id: 'burn_${currentTick}_${unit.id}',
            attackerId: 'status_burn',
            attackerName: 'BURNING',
            skillName: 'Ignition',
            targetId: unit.id,
            targetName: unit.name,
            damage: burnDmg,
            isPlayerAttacker: false,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }

        // Stun countdown
        if (unit.isAlive && unit.stunDuration > 0) {
          unit.stunDuration = max(0, unit.stunDuration - 30);
        }

        // Freeze countdown (Hard CC: cannot act or gain AP)
        if (unit.isAlive && unit.freezeDuration > 0) {
          unit.freezeDuration = max(0, unit.freezeDuration - 30);
        }

        // Vulnerable countdown
        if (unit.isAlive && unit.vulnerableDuration > 0) {
          unit.vulnerableDuration = max(0, unit.vulnerableDuration - 30);
        }

        // Haste countdown
        if (unit.isAlive && unit.hasteDuration > 0) {
          unit.hasteDuration = max(0, unit.hasteDuration - 30);
        }

        // Boss Stagger / Break Bar recovery countdown
        if (unit.isAlive && unit.isStaggered) {
          unit.staggerDurationTicks = max(0, unit.staggerDurationTicks - 30);
          if (unit.staggerDurationTicks <= 0) {
            unit.isStaggered = false;
            unit.stagger = unit.maxStagger;
            lastBannerMessage = '🛡️ ${unit.name.toUpperCase()} RECOVERS — SLAG CARAPACE HARDENED!';
            addLog('${unit.name} recovers from Stagger! Break Bar restored to ${unit.maxStagger}.');
          }
        }
      }
    }

    // Step AP Accumulation for all living units (Stun & Freeze pause AP accumulation per GDD §4 / §6.1)
    final allUnits = [...enemyUnits, ...playerUnits].where((u) => u.isAlive).toList();
    for (final unit in allUnits) {
      if (!unit.isStunned && !unit.isFrozen) {
        unit.currentAp += unit.effectiveSpeed;
      }
    }

    // Check impending Boss Intents (Gorgoroth or any Campaign/Gauntlet Colossus Boss winds up on tick 135, and cycles every 160 ticks)
    // GDD §6.2: Under 50% HP, Boss enters Phase 2 Enkindled: winds up room-wide "Hearth Cataclysm"
    // Necrotic Mire Ticking Miasma Check (Every 15 ticks / 0.5s)
    if (necroticMireNodes.isNotEmpty && currentTick % 15 == 0) {
      for (final ally in playerUnits.where((u) => u.isAlive && u.occupiedNodes.isNotEmpty)) {
        if (necroticMireNodes.any((n) => ally.occupies(n.column, n.row))) {
          final dmg = ally.takeDamage(15, ignoreArmor: true, isPhysical: false);
          addLog('☣️ MIASMA: ${ally.name} suffers $dmg true damage from Necrotic Mire!');
          lastBannerMessage = '☣️ MIASMA CORROSION: Move off corrupted ground!';
        }
      }
    }

    final bossUnit = enemyUnits
        .where((u) =>
            (u.id.contains('boss') ||
                u.templateId.contains('gorgoroth') ||
                u.templateId.contains('malakor') ||
                u.templateId.contains('morvath') ||
                u.footprint != UnitFootprint.single1x1) &&
            u.isAlive)
        .firstOrNull;

    if (bossUnit != null && !bossUnit.isStaggered) {
      final bool isWorldBossUnit = bossUnit.id.startsWith('world_boss_');
      final bool isGorg = !isWorldBossUnit && (bossUnit.id.contains('gorgoroth') || bossUnit.templateId.contains('gorgoroth'));
      final bool isMalakor = !isWorldBossUnit && (bossUnit.id.contains('malakor') || bossUnit.templateId.contains('malakor') || bossUnit.hasKineticBastion);
      final bool isMorvath = !isWorldBossUnit && (bossUnit.id.contains('morvath') || bossUnit.templateId.contains('morvath') || bossUnit.isNecroticMireActive);

      if (isGorg) {
        final bool isPhase2Enkindled = bossUnit.hp <= (bossUnit.maxHp * 0.50);

        if ((currentTick == 135 || (currentTick > 150 && currentTick % 160 == 0)) && bossUnit.pendingIntent == null) {
          if (isPhase2Enkindled) {
            final cataclysmNodes = [
              for (int col = 0; col < 3; col++) ...[
                GridNode(column: col, row: 0),
                GridNode(column: col, row: 1),
              ],
            ];
            bossUnit.pendingIntent = SpatialTelegraphIntent(
              id: 'hearth_cataclysm_$currentTick',
              skillName: 'Hearth Cataclysm',
              pattern: TargetPattern.horizontalRowScythe,
              originCol: 1,
              originRow: 0,
              targetNodes: cataclysmNodes,
              triggerTick: currentTick + 60,
              totalWindupTicks: 60,
              rawDamage: max(220, (bossUnit.attack * 2.8).round()),
            );
            lastBannerMessage = '🔥 ENKINDLED APEX: HEARTH CATACLYSM WINDING UP (2.0s)!';
            addLog('BOSS APEX: ${bossUnit.name} initiates HEARTH CATACLYSM incinerating Frontline and Midline in 2.0s (60 ticks)! Break with Smite or Retreat to Backline!');
          } else {
            final telegraphNodes = [
              const GridNode(column: 1, row: 0),
              const GridNode(column: 2, row: 0),
              const GridNode(column: 1, row: 1),
            ];
            bossUnit.pendingIntent = SpatialTelegraphIntent(
              id: 'cleave_intent_$currentTick',
              skillName: 'Molten Great-Cleaver',
              pattern: TargetPattern.tShapedCleave,
              originCol: 1,
              originRow: 0,
              targetNodes: telegraphNodes,
              triggerTick: currentTick + 54,
              totalWindupTicks: 54,
              rawDamage: bossUnit.id == 'gorgoroth_boss' ? 280 : max(180, (bossUnit.attack * 2.4).round()),
            );
            lastBannerMessage = '⚠️ ${bossUnit.name.toUpperCase()} WINDS UP: MOLTEN GREAT-CLEAVER (1.8s)!';
            addLog('TELEGRAPH: ${bossUnit.name} prepares Molten Great-Cleaver striking Col 2 T-Cleave in 1.8s (54 ticks)!');
          }
        }
      } else if (isMalakor) {
        // Malakor Sunder telegraph periodically every 120 ticks
        if ((currentTick >= 120 && currentTick % 120 == 0) && bossUnit.pendingIntent == null) {
          final sunderNodes = [
            const GridNode(column: 1, row: 0),
            const GridNode(column: 1, row: 1),
            const GridNode(column: 1, row: 2),
          ];
          bossUnit.pendingIntent = SpatialTelegraphIntent(
            id: 'iron_sunder_$currentTick',
            skillName: 'Iron Sunder',
            pattern: TargetPattern.piercingColumnSkewer,
            originCol: 1,
            originRow: 0,
            targetNodes: sunderNodes,
            triggerTick: currentTick + 54,
            totalWindupTicks: 54,
            rawDamage: max(200, (bossUnit.attack * 2.2).round()),
          );
          lastBannerMessage = '⚠️ MALAKOR WINDS UP: IRON SUNDER (CENTER COLUMN, 1.8s)!';
          addLog('TELEGRAPH: Malakor the Unbroken prepares Iron Sunder striking Center Column in 1.8s (54 ticks)!');
        }
      } else if (isMorvath) {
        // Morvath periodic ground corruption
        if ((currentTick == 60 || currentTick == 150 || currentTick == 240) && necroticMireNodes.length < 5) {
          final nextCol = (currentTick * 3) % 3;
          final nextRow = (currentTick ~/ 60) % 2;
          necroticMireNodes.add(GridNode(column: nextCol, row: nextRow));
          addLog('☣️ NECROTIC CORRUPTION: Morvath taints Col ${nextCol + 1}, Row ${nextRow + 1} with poisonous mire!');
          lastBannerMessage = '☣️ NECROTIC CORRUPTION: New Ground fouled with Toxic Mire!';
        }

        final bool isLowHp = bossUnit.hp <= (bossUnit.maxHp * 0.50);
        if (((isLowHp && (currentTick - _lastPlagueFeastTick) >= 180) || currentTick == 140 || currentTick == 280) &&
            bossUnit.pendingIntent == null &&
            !bossUnit.isChannelingPlagueFeast) {
          _lastPlagueFeastTick = currentTick;
          bossUnit.isChannelingPlagueFeast = true;
          bossUnit.pendingIntent = SpatialTelegraphIntent(
            id: 'plague_feast_$currentTick',
            skillName: 'Plague Feast',
            pattern: TargetPattern.horizontalRowScythe,
            originCol: 1,
            originRow: 0,
            targetNodes: necroticMireNodes.isNotEmpty ? necroticMireNodes.toList() : [const GridNode(column: 1, row: 0)],
            triggerTick: currentTick + 75,
            totalWindupTicks: 75,
            rawDamage: 50,
          );
          lastBannerMessage = '☣️ PLAGUE FEAST: MORVATH SIPHONS FOUL SOULS (2.5s)! EVACUATE MIRE!';
          addLog('BOSS APEX: Morvath channels Plague Feast! Step off corrupted tiles within 2.5s or take siphon damage!');
        }
      }

      // Check Intent Trigger for Boss Apex skills
      if (bossUnit.pendingIntent != null && currentTick >= bossUnit.pendingIntent!.triggerTick) {
        _resolveBossIntent(bossUnit, bossUnit.pendingIntent!);
        bossUnit.pendingIntent = null;
      }
    }

    // Tactical Interrupt Counterplay: Stunning, Freezing, or Staggering any enemy with an active windup
    // shatters their cast, inflicts 4.0s Vulnerable (+25% DMG Taken), and channels +12 Cinders to the Sculptor!
    for (final enemy in enemyUnits.where((u) => u.isAlive && u.pendingIntent != null)) {
      if (enemy.stunDuration > 0 || enemy.freezeDuration > 0 || enemy.isStaggered) {
        final String shatteredSkill = enemy.pendingIntent!.skillName;
        enemy.pendingIntent = null;
        enemy.isChannelingPlagueFeast = false;
        enemy.vulnerableDuration = max(enemy.vulnerableDuration, 120);
        interruptsCount++;
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 12);
        }
        lastBannerMessage = '⚡ INTERRUPTED: ${shatteredSkill.toUpperCase()} SHATTERED (+12🔥 & VULNERABLE)!';
        addLog('⚡ TACTICAL INTERRUPT: ${enemy.name}\'s $shatteredSkill shattered! Inflicted 4s Vulnerable & +12 Cinders.');
        dispatchAction(SpatialActionEvent(
          id: 'interrupt_${currentTick}_${enemy.id}',
          attackerId: sculptor?.id ?? 'ash_sculptor',
          attackerName: sculptor?.name ?? 'The Ash Sculptor',
          skillName: 'Tactical Interrupt',
          targetId: enemy.id,
          targetName: enemy.name,
          damage: 0,
          isPlayerAttacker: true,
          isInterrupt: true,
          interruptedSkillName: shatteredSkill,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    }

    // Check Intent Triggers for all non-boss enemy units (2-second / 60-tick telegraphed attacks)
    for (final enemy in enemyUnits.where((u) => u.isAlive && u.id != bossUnit?.id)) {
      if (enemy.pendingIntent != null && currentTick >= enemy.pendingIntent!.triggerTick) {
        _resolveEnemyTelegraphedAttack(enemy, enemy.pendingIntent!);
        enemy.pendingIntent = null;
      }
    }

    // Resolve Ready Units crossing AP Threshold
    final readyUnits = allUnits.where((u) => u.currentAp >= tickThreshold).toList();
    // Sort by AP overflow then speed
    readyUnits.sort((a, b) {
      final apComp = b.currentAp.compareTo(a.currentAp);
      if (apComp != 0) return apComp;
      return b.speed.compareTo(a.speed);
    });

    for (final unit in readyUnits) {
      if (!unit.isAlive || unit.currentAp < tickThreshold) continue;

      // Crucible Commander Interval Loop:
      // The Ash Sculptor, retinue companions, and enemies all attack automatically at intervals
      // when reaching 10,000 TM. The Ash Sculptor's interval basic attack grants +15 Cinders,
      // and retinue companions channel +10 Cinders, while the player strategically decides
      // when to spend Cinders on active Commander skills or wait for interval attacks!
      final bool isSculptorCommander = unit.isAshSculptor || unit.id == 'ash_sculptor';

      unit.currentAp -= tickThreshold; // Consume interval turn
      if (unit.isPlayer && !isSculptorCommander) {
        _channelRetinueCinders(unit);
      }
      final CombatUnitState? focusedTarget = (unit.isPlayer && focusedEnemyUnitId != null)
          ? enemyUnits.where((u) => u.id == focusedEnemyUnitId && u.isAlive).firstOrNull
          : null;
      _executeUnitTurn(
        unit,
        explicitTarget: focusedTarget,
        actionType: isSculptorCommander ? 'cinder_strike' : 'auto',
      );
      if (isActionPauseEnabled) {
        break;
      }
    }

    // If all current wave enemies are defeated and remaining waves exist, transition to next wave!
    advanceToNextWaveIfPending();

    notifyListeners();
  }

  void _resolveBossIntent(CombatUnitState boss, SpatialTelegraphIntent intent) {
    if (intent.skillName == 'Plague Feast') {
      int siphonedTotal = 0;
      CombatUnitState? primaryTarget;
      int primaryDmg = 0;
      final Map<String, int> secondaryHits = {};
      for (final node in intent.targetNodes) {
        final occupant = playerUnits.where((u) => u.isAlive && u.occupies(node.column, node.row)).firstOrNull;
        if (occupant != null) {
          final dmg = applyDamageToTarget(
            occupant,
            intent.rawDamage,
            attacker: boss,
            trajectory: AttackTrajectory.lobbedMagic,
            ignoreArmor: true,
            isPhysical: false,
          );
          siphonedTotal += dmg;
          if (primaryTarget == null) {
            primaryTarget = occupant;
            primaryDmg = dmg;
          } else {
            secondaryHits[occupant.id] = (secondaryHits[occupant.id] ?? 0) + dmg;
          }
          addLog('☣️ SIPHON HIT: ${occupant.name} lost $dmg HP to Plague Feast!');
        }
      }
      if (siphonedTotal > 0 && primaryTarget != null) {
        final healAmt = siphonedTotal * 2;
        boss.hp = min(boss.maxHp, boss.hp + healAmt);
        lastBannerMessage = '☣️ MORVATH HEALED +$healAmt HP FROM PLAGUE FEAST!';
        addLog('BOSS HEAL: Morvath siphoned and regenerated +$healAmt HP!');
        dispatchAction(SpatialActionEvent(
          id: 'plague_feast_impact_$currentTick',
          attackerId: boss.id,
          attackerName: boss.name,
          skillName: 'Plague Feast',
          targetId: primaryTarget.id,
          targetName: primaryTarget.name,
          damage: primaryDmg,
          secondaryTargetHits: secondaryHits,
          isHeal: true,
          healAmount: healAmt,
          healTargetId: boss.id,
          isPlayerAttacker: false,
          pattern: intent.pattern,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        lastBannerMessage = '🛡️ EVADED! Zero allies caught in Plague Feast mire!';
        addLog('FEAST EVADED: All allies moved off corrupted tiles in time!');
      }
      boss.isChannelingPlagueFeast = false;
      return;
    }

    addLog('${boss.name} releases ${intent.skillName} across ${intent.pattern.name} zone!');
    int hitCount = 0;
    CombatUnitState? primaryTarget;
    int primaryDmg = 0;
    final Map<String, int> secondaryHits = {};

    for (final node in intent.targetNodes) {
      final occupant = playerUnits.where((u) => u.isAlive && u.occupies(node.column, node.row)).firstOrNull;
      if (occupant != null) {
        final dmg = applyDamageToTarget(
          occupant,
          intent.rawDamage,
          attacker: boss,
          trajectory: AttackTrajectory.directPhysical,
          isPhysical: true,
        );
        if (primaryTarget == null) {
          primaryTarget = occupant;
          primaryDmg = dmg;
        } else if (occupant.id != primaryTarget.id) {
          secondaryHits[occupant.id] = (secondaryHits[occupant.id] ?? 0) + dmg;
        } else {
          primaryDmg += dmg;
        }
        addLog('CRITICAL HIT: ${occupant.name} struck for $dmg DMG by ${intent.skillName}!');
        hitCount++;
      }
    }

    if (hitCount == 0) {
      addLog('CLANG! ${intent.skillName} crashed onto barren flagstone—MISS!');
      lastBannerMessage = '🛡️ DODGE! ${intent.skillName} struck empty tiles!';
    } else if (primaryTarget != null) {
      dispatchAction(SpatialActionEvent(
        id: 'intent_impact_$currentTick',
        attackerId: boss.id,
        attackerName: boss.name,
        skillName: intent.skillName,
        targetId: primaryTarget.id,
        targetName: primaryTarget.name,
        damage: primaryDmg,
        secondaryTargetHits: secondaryHits,
        isCrit: true,
        isPlayerAttacker: false,
        pattern: intent.pattern,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }
  }

  void _resolveEnemyTelegraphedAttack(CombatUnitState enemy, SpatialTelegraphIntent intent) {
    addLog('${enemy.name} fires ${intent.skillName} across telegraphed grid nodes!');
    CombatUnitState? struckTarget;
    int primaryDmg = 0;
    final Map<String, int> secondaryHits = {};
    final bool isCasterAttack = enemy.archetype == UnitArchetype.backlineCaster;

    for (final node in intent.targetNodes) {
      final occupant = playerUnits.where((u) => u.isAlive && u.occupies(node.column, node.row)).firstOrNull;
      if (occupant != null && occupant.id != struckTarget?.id && !secondaryHits.containsKey(occupant.id)) {
        final dmg = applyDamageToTarget(
          occupant,
          intent.rawDamage,
          attacker: enemy,
          trajectory: isCasterAttack ? AttackTrajectory.lobbedMagic : AttackTrajectory.directPhysical,
          isPhysical: !isCasterAttack,
        );
        if (struckTarget == null) {
          struckTarget = occupant;
          primaryDmg = dmg;
        } else {
          secondaryHits[occupant.id] = dmg;
        }

        if (enemy.id == 'cinder_witch') {
          occupant.burnDuration = max(occupant.burnDuration, 60); // 2s Burn
        }

        addLog('HIT: ${occupant.name} struck for $dmg DMG by ${intent.skillName} at (Col ${node.column + 1}, Row ${node.row})!');
        if (intent.pattern == TargetPattern.singleTarget) {
          break;
        }
      }
    }

    if (struckTarget == null) {
      addLog('MISS! ${intent.skillName} struck empty flagstones—allied unit dodged in time!');
      lastBannerMessage = '🛡️ DODGE! ${enemy.name}\'s ${intent.skillName} missed!';
    } else {
      dispatchAction(SpatialActionEvent(
        id: 'act_${currentTick}_${enemy.id}',
        attackerId: enemy.id,
        attackerName: enemy.name,
        skillName: intent.skillName,
        targetId: struckTarget.id,
        targetName: struckTarget.name,
        damage: primaryDmg,
        secondaryTargetHits: secondaryHits,
        isPlayerAttacker: false,
        pattern: intent.pattern,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }
  }

  /// --- RANK & RITE COMBAT SPECIFICATION METHODS ---

  /// Rank & Rite Spec Sec 3: Vanguard Cover Rule
  /// If an ally sits in the direct vertical column behind a living Vanguard:
  /// - Ally gains Cover: -25% damage from direct frontal attacks.
  /// - Vanguard takes 0 redirected damage (Passive Deflection).
  /// - Attacks originating from the same row ignore Cover (Flanking).
    /// Applies damage factoring Vanguard Cover (-25% from direct frontal attacks if behind living Vanguard).
  int applyDamageToTarget(
    CombatUnitState target,
    int rawDamage, {
    CombatUnitState? attacker,
    AttackTrajectory trajectory = AttackTrajectory.directPhysical,
    int? attackerRow,
    bool ignoreArmor = false,
    bool isPhysical = true,
    bool isAoe = false,
    double armorPenetration = 0.0,
  }) {
    if (target.isPlayer && isDebugGodModeEnabled) {
      addLog('🛡️ [DEV GOD MODE] ${target.name} absorbed all incoming damage.');
      return 0;
    }
    double finalDmg = rawDamage.toDouble();

    // Vanguard Cover Rule: -25% damage from direct frontal attacks when shielded by a Row 0 Vanguard
    if (isCoveredByVanguard(target, trajectory: trajectory, attackerRow: attackerRow)) {
      finalDmg *= 0.75;
    }

    // Retinue Passive: Bulwark Oath (+25 Squad Armor mitigation vs physical/non-piercing hits)
    if (target.isPlayer && isBulwarkOathActive && !ignoreArmor) {
      finalDmg *= (100.0 / 125.0);
    }

    // Retinue Passive: Siege Resonator (+20% Sculptor Skill/Strike DMG & Arbalest Armor Shred)
    if (attacker != null && attacker.isPlayer && isSiegeResonatorActive) {
      if (attacker.isAshSculptor) {
        finalDmg *= 1.20;
      } else {
        final aKey = '${attacker.id.toLowerCase()}_${attacker.templateId.toLowerCase()}_${attacker.name.toLowerCase()}';
        if (aKey.contains('arbalest') || aKey.contains('marksman') || aKey.contains('archer')) {
          target.armor = max(0, target.armor - 12);
        }
      }
    }

    // Retinue Passive: Bloodhound Frenzy (+25% DMG to foes <50% HP & Warhound applies +1 Bleed)
    if (attacker != null && attacker.isPlayer && isBloodhoundFrenzyActive) {
      if (target.maxHp > 0 && (target.hp / target.maxHp) < 0.50) {
        finalDmg *= 1.25;
      }
      final aKey = '${attacker.id.toLowerCase()}_${attacker.templateId.toLowerCase()}_${attacker.name.toLowerCase()}';
      if (aKey.contains('warhound') || aKey.contains('hound') || aKey.contains('cerberus')) {
        target.bleedStacks += 1;
      }
    }

    // Retinue Passive: Ashen Momentum (+3 Cinders to Sculptor when hitting burning foes)
    if (attacker != null && attacker.isPlayer && isAshenMomentumActive && target.burnDuration > 0) {
      final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
      if (sculptor != null) {
        _grantSculptorCinders(sculptor, 3, sourceUnitId: attacker.id);
      }
    }

    if (attacker != null && attacker.armorPenetrationBonus > 0 && !ignoreArmor && target.armor > 0) {
      finalDmg *= (1.0 + attacker.armorPenetrationBonus * 0.5);
    }
    // Pyrebound AoE & Multi-Target Set/Sub-stat Scaling (+Burn at 4-Piece >= +45%)
    if (attacker != null &&
        attacker.bonusAoeDamage > 0 &&
        (isAoe || trajectory == AttackTrajectory.lobbedMagic || trajectory == AttackTrajectory.flanking)) {
      finalDmg *= (1.0 + attacker.bonusAoeDamage);
      if (attacker.bonusAoeDamage >= 0.45) {
        target.burnDuration = max(target.burnDuration, 60);
      }
    }
    // GDD Sec 7.1: Ashen Reckoning 2.0x Damage Multiplier
    if (isAshenReckoningActive) {
      finalDmg *= reckoningDamageMultiplier;
    }
    if (target.hasBreakBar && !target.isStaggered) {
      int staggerChip = max(10, (finalDmg * 0.18).round());
      if (isPhysical) staggerChip = (staggerChip * 1.35).round();
      if (ignoreArmor) staggerChip += 15;
      final bool broke = target.damageStagger(staggerChip);
      if (broke) {
        lastBannerMessage = '⚡ ${target.name.toUpperCase()} STAGGERED! CORE EXPOSED — +50% VULNERABILITY!';
        addLog('💥 BREAK BAR SHATTERED! ${target.name} staggered for 2.0s — takes guaranteed crits and +50% damage!');
        resetPhaseTimer('Boss Stagger Break');
      }
    }

    if (target.hasKineticBastion) {
      if (ignoreArmor || !isPhysical || trajectory == AttackTrajectory.lobbedMagic) {
        target.dischargeKineticCharges();
        addLog('⚡ KINETIC DISCHARGE: Piercing/magical strike grounded ${target.name}\'s kinetic charges!');
        lastBannerMessage = '⚡ KINETIC DISCHARGE! ${target.name.toUpperCase()}\'S CHARGES GROUNDED!';
      } else {
        target.addKineticCharge(1);
        addLog('⚡ KINETIC CHARGE: ${target.name} absorbs kinetic force! (${target.kineticBastionCharges}/${target.maxKineticBastionCharges})');
        lastBannerMessage = '⚡ KINETIC CHARGE: ${target.name.toUpperCase()} AT ${target.kineticBastionCharges}/${target.maxKineticBastionCharges}!';
        if (target.kineticBastionCharges >= target.maxKineticBastionCharges && target.pendingIntent == null) {
          _triggerMalakorCounterTremor(target);
        }
      }
    }
    final applied = target.takeDamage(
      finalDmg.round(),
      ignoreArmor: ignoreArmor,
      isPhysical: isPhysical,
      armorPenetration: armorPenetration,
    );
    if (!target.isPlayer &&
        target.isAlive &&
        (target.hasBreakBar ||
            target.footprint == UnitFootprint.quadColossus2x2 ||
            target.footprint == UnitFootprint.worldTitan3x2) &&
        target.maxHp > 0 &&
        (target.hp / target.maxHp) < 0.50 &&
        !_enragedBossIds.contains(target.id)) {
      _enragedBossIds.add(target.id);
      target.attack = (target.attack * 1.15).round();
      target.speed = (target.speed * 1.10).round();
      lastBannerMessage = '🔥 BOSS ENRAGE: ${target.name.toUpperCase()} ENTERS BLOOD FRENZY (+15% ATK, +10% SPD)!';
      addLog('🔥 BOSS ENRAGE: ${target.name} enters Blood Frenzy (+15% ATK, +10% SPD)!');
    }
    final double effectiveLifesteal = (attacker != null && attacker.isAlive)
        ? attacker.lifestealBonus + ((attacker.isAshSculptor && isVitaeBondActive) ? 0.18 : 0.0)
        : 0.0;
    if (attacker != null && attacker.isAlive && effectiveLifesteal > 0 && applied > 0) {
      final int lsHeal = max(1, (applied * effectiveLifesteal * retinueHealShieldMultiplier).round());
      attacker.hp = min(attacker.maxHp, attacker.hp + lsHeal);
      if (attacker.isPlayer) _recordUnitHealing(attacker.id, lsHeal);
    }
    if (target.isPlayer && (target.id.contains('footman') || target.templateId.contains('footman')) && applied > 0) {
      final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
      if (sculptor != null && sculptor.isAlive) {
        _grantSculptorCinders(sculptor, 3, sourceUnitId: target.id);
        addLog('  🛡️ [TEMPERED ANVIL] ${target.name} weathered attack: +3 Cinders to Sculptor (${sculptor.crucibleCinders}/100)!');
      }
    }
    if (target.chiseledTraitIds.contains('iron_thorns') && isPhysical && applied > 0) {
      final enemiesOrAllies = target.isPlayer ? enemyUnits : playerUnits;
      final livingAttackers = enemiesOrAllies.where((u) => u.isAlive).toList();
      final CombatUnitState? reflectAttacker = (attacker != null && attacker.isAlive)
          ? attacker
          : livingAttackers.firstOrNull;
      if (reflectAttacker != null) {
        final reflectDmg = max(5, (applied * 0.25).round());
        reflectAttacker.takeDamage(reflectDmg, ignoreArmor: true, isPhysical: true);
        addLog('  ⚡ [CHISEL: IRON THORNS] ${target.name} reflects $reflectDmg true damage to ${reflectAttacker.name}!');
      }
    }
    return applied;
  }

  bool isCoveredByVanguard(CombatUnitState target, {required AttackTrajectory trajectory, int? attackerRow}) {
    if (trajectory == AttackTrajectory.lobbedMagic) return false;
    if (trajectory == AttackTrajectory.flanking) return false;
    if (target.occupiedNodes.isEmpty) return false;
    final tCol = target.occupiedNodes.first.column;
    final tRow = target.occupiedNodes.first.row;

    // Attacks originating from the same row ignore Cover (Flanking)
    if (attackerRow != null && attackerRow == tRow) return false;

    // Check if target is behind Row 0 (i.e. Row 1 Midline or Row 2 Backline)
    if (tRow <= 0) return false;

    // Check if a living Vanguard exists in Row 0 of the exact same column
    final squad = target.isPlayer ? playerUnits : enemyUnits;
    final vanguard = squad.where((u) =>
        u.isAlive &&
        u.archetype == UnitArchetype.vanguardMelee &&
        u.occupies(tCol, 0)).firstOrNull;

    return vanguard != null;
  }

  int get coveredAlliesCount {
    return playerUnits
        .where((u) => u.isAlive && u.occupiedNodes.isNotEmpty && isCoveredByVanguard(u, trajectory: AttackTrajectory.directPhysical))
        .length;
  }

  int get flankingAlliesCount {
    int count = 0;
    for (final u in playerUnits.where((u) => u.isAlive && u.occupiedNodes.isNotEmpty)) {
      if (u.archetype == UnitArchetype.reachMidline) {
        final target = resolveProjectedTarget(u);
        if (target != null && !isCoveredByVanguard(target, trajectory: AttackTrajectory.flanking)) {
          count++;
        }
      }
    }
    return count;
  }

  void applyFormationPreset(String presetType) {
    if (!isPreBattlePhase) return;
    final allAlive = playerUnits.where((u) => u.isAlive).toList();
    if (allAlive.isEmpty) return;

    for (final u in allAlive) {
      u.occupiedNodes.clear();
    }

    final aliveAllies = allAlive.take(maxDeployableUnits).toList();

    final vanguards = aliveAllies.where((u) => u.archetype == UnitArchetype.vanguardMelee).toList();
    final midliners = aliveAllies.where((u) => u.archetype == UnitArchetype.reachMidline).toList();
    final casters = aliveAllies.where((u) => u.archetype == UnitArchetype.backlineCaster).toList();
    final others = aliveAllies.where((u) => !vanguards.contains(u) && !midliners.contains(u) && !casters.contains(u)).toList();

    if (presetType == 'bastion') {
      final vCols = [1, 0, 2];
      for (int i = 0; i < vanguards.length; i++) {
        vanguards[i].occupiedNodes.add(GridNode(column: vCols[i % vCols.length], row: 0, occupantUnitId: vanguards[i].id));
      }
      final mCols = [1, 0, 2];
      for (int i = 0; i < midliners.length; i++) {
        midliners[i].occupiedNodes.add(GridNode(column: mCols[i % mCols.length], row: 1, occupantUnitId: midliners[i].id));
      }
      final cCols = [1, 0, 2];
      for (int i = 0; i < casters.length; i++) {
        casters[i].occupiedNodes.add(GridNode(column: cCols[i % cCols.length], row: 2, occupantUnitId: casters[i].id));
      }
      _fillRemainingAllies(others);
      lastBannerMessage = '🛡️ FORMATION: BASTION WALL DEPLOYED (Vanguards Frontline, Casters Backline)';
      addLog('FORMATION: Bastion Wall applied. Frontline Vanguards provide -25% Cover.');
    } else if (presetType == 'flank') {
      if (vanguards.isNotEmpty) {
        vanguards[0].occupiedNodes.add(GridNode(column: 1, row: 0, occupantUnitId: vanguards[0].id));
      }
      final flankCols = [0, 2, 1];
      for (int i = 0; i < midliners.length; i++) {
        midliners[i].occupiedNodes.add(GridNode(column: flankCols[i % flankCols.length], row: 1, occupantUnitId: midliners[i].id));
      }
      for (int i = 0; i < casters.length; i++) {
        casters[i].occupiedNodes.add(GridNode(column: (i % 2 == 0) ? 0 : 2, row: 2, occupantUnitId: casters[i].id));
      }
      final remaining = [...vanguards.skip(1), ...others];
      _fillRemainingAllies(remaining);
      lastBannerMessage = '⚔️ FORMATION: FLANK SPREAD DEPLOYED (Skirmishers angled for Flank Crits)';
      addLog('FORMATION: Flank Spread applied. Skirmishers positioned to bypass enemy cover.');
    } else if (presetType == 'punch') {
      final priorityList = [...vanguards, ...midliners, ...casters, ...others];
      int placed = 0;
      for (final u in priorityList) {
        if (placed == 0) {
          u.occupiedNodes.add(GridNode(column: 1, row: 0, occupantUnitId: u.id));
        } else if (placed == 1) {
          u.occupiedNodes.add(GridNode(column: 1, row: 1, occupantUnitId: u.id));
        } else if (placed == 2) {
          u.occupiedNodes.add(GridNode(column: 1, row: 2, occupantUnitId: u.id));
        } else {
          final col = (placed % 2 == 0) ? 0 : 2;
          final row = (placed ~/ 2 == 1) ? 0 : 1;
          u.occupiedNodes.add(GridNode(column: col, row: row, occupantUnitId: u.id));
        }
        placed++;
      }
      lastBannerMessage = '💥 FORMATION: CENTER PUNCH DEPLOYED (Focused Col 2 penetration)';
      addLog('FORMATION: Center Punch applied. Concentrated heavy attack down center column.');
    }
    notifyListeners();
  }

  void _fillRemainingAllies(List<CombatUnitState> units) {
    for (final u in units) {
      if (u.occupiedNodes.isNotEmpty) continue;
      bool placed = false;
      for (int r = 0; r <= 2 && !placed; r++) {
        for (int c = 0; c <= 2 && !placed; c++) {
          if (!playerUnits.any((other) => other.isAlive && other.occupies(c, r))) {
            u.occupiedNodes.add(GridNode(column: c, row: r, occupantUnitId: u.id));
            placed = true;
          }
        }
      }
    }
  }

  void _triggerMalakorCounterTremor(CombatUnitState boss) {
    boss.dischargeKineticCharges();
    final telegraphNodes = [
      for (int c = 0; c < 3; c++) ...[
        GridNode(column: c, row: 0),
        GridNode(column: c, row: 1),
      ],
    ];
    boss.pendingIntent = SpatialTelegraphIntent(
      id: 'malakor_counter_tremor_$currentTick',
      skillName: 'Cataclysmic Counter-Tremor',
      pattern: TargetPattern.horizontalRowScythe,
      originCol: 1,
      originRow: 0,
      targetNodes: telegraphNodes,
      triggerTick: currentTick + 20,
      totalWindupTicks: 20,
      rawDamage: max(200, (boss.attack * 2.5).round()),
    );
    lastBannerMessage = '⚠️ KINETIC SURGE: ${boss.name.toUpperCase()} RELEASES COUNTER-TREMOR (2.0s)!';
    addLog('BOSS APEX: ${boss.name} reaches maximum kinetic storage and unleashes Cataclysmic Counter-Tremor!');
  }

  void switchBossTrial(String bossId) {
    necroticMireNodes.clear();
    List<UnitEntity> bossEntities;
    String bTitle;
    String bDesc;
    if (bossId == 'malakor') {
      bossEntities = StarterBrigades.createMalakorBossEnemies();
      bTitle = 'Boss Arena: Malakor the Unbroken';
      bDesc = 'Malakor the Unbroken — Kinetic Bastion & Counter-Tremor';
    } else if (bossId == 'morvath') {
      bossEntities = StarterBrigades.createMorvathBossEnemies();
      bTitle = 'Boss Arena: Morvath the Defiler';
      bDesc = 'Morvath the Defiler — Necrotic Mire & Plague Feast';
    } else {
      bossEntities = StarterBrigades.createGorgorothBossEnemies();
      bTitle = 'Boss Arena: Gorgoroth the Flayed';
      bDesc = 'Gorgoroth the Flayed — Stagger & Break Bar Mechanics';
    }

    encounterTitle = bTitle;
    encounterDescription = bDesc;
    _allEnemyWaves.clear();
    _allEnemyWaves.add(bossEntities);
    currentWaveIndex = 1;
    totalWaves = 1;
    isBossEncounterFlag = true;

    currentTick = 0;
    isRunning = false;
    isTurnExecutionPaused = false;
    activeActingUnit = null;
    isPreBattlePhase = true;
    focusedEnemyUnitId = null;
    _lastPlagueFeastTick = -999;
    lastBannerMessage = '⚔️ TRIAL ENGAGED: $bTitle';
    _spawnEnemyWaveEntities(bossEntities, isBossWave: true);

    for (final ally in playerUnits) {
      ally.hp = ally.maxHp;
      ally.armor = ally.maxArmor;
      ally.aegisShield = 0;
      ally.bleedStacks = 0;
      ally.poisonStacks = 0;
      ally.stunDuration = 0;
      ally.freezeDuration = 0;
      ally.burnDuration = 0;
      ally.isPetrifiedPlinth = false;
      ally.isShattered = false;
      ally.plinthDurability = 3;
    }
    notifyListeners();
  }

  /// Line of sight check (Rank & Rite Spec Sec 1 & 5)
  /// Checks whether a direct physical attack can reach target or is blocked by Frontline / Petrified Plinth.
  bool hasLineOfSight(CombatUnitState attacker, CombatUnitState target, {required AttackTrajectory trajectory}) {
    if (trajectory == AttackTrajectory.lobbedMagic) return true;
    if (attacker.occupiedNodes.isEmpty || target.occupiedNodes.isEmpty) return true;
    final tCol = target.occupiedNodes.first.column;
    final tRow = target.occupiedNodes.first.row;
    final opposingSquad = target.isPlayer ? playerUnits : enemyUnits;

    // Check for any solid stone plinths or frontline units between clash line and target
    for (int r = 0; r < tRow; r++) {
      final blocking = opposingSquad.where((u) => (u.isAlive || u.isSolidObstacle) && u.occupies(tCol, r)).firstOrNull;
      if (blocking != null) return false;
    }
    return true;
  }

  /// Rank & Rite Spec Sec 4: Displacement & Collision Physics (Knockback & Kinetic Splat)
  /// Knockback displaces a unit backward along their column lane (increasing row index).
  /// If path is blocked by ally, enemy, stone plinth, or back wall:
  /// - Unit stops immediately before the obstacle.
  /// - Kinetic Splat: Moving unit and stationary obstacle both take 50% bonus collision damage.
  void applyKnockback(CombatUnitState unit, int distanceRows, {int baseImpactDamage = 50}) {
    if (unit.isDisplacementImmune || unit.occupiedNodes.isEmpty) return;
    final uCol = unit.occupiedNodes.first.column;
    final startRow = unit.occupiedNodes.first.row;
    final allObstacles = [...playerUnits, ...enemyUnits].where((u) => u.id != unit.id && (u.isAlive || u.isSolidObstacle)).toList();

    int currentRow = startRow;
    bool hadCollision = false;
    CombatUnitState? hitObstacle;

    for (int step = 1; step <= distanceRows; step++) {
      final nextRow = currentRow + 1;
      if (nextRow > 2) {
        // Back Wall Collision!
        hadCollision = true;
        break;
      }
      final blocking = allObstacles.where((o) => o.occupies(uCol, nextRow)).firstOrNull;
      if (blocking != null) {
        hadCollision = true;
        hitObstacle = blocking;
        break;
      }
      currentRow = nextRow;
    }

    // Move unit up to collision point
    if (currentRow != startRow) {
      unit.occupiedNodes.clear();
      unit.occupiedNodes.add(GridNode(column: uCol, row: currentRow, occupantUnitId: unit.id));
      addLog('${unit.name} knocked back along Col ${uCol + 1} to Row $currentRow.');
    }

    // Kinetic Splat Resolution
    if (hadCollision) {
      final collisionDmg = max(10, (baseImpactDamage * 0.50).round());
      final splatVictimDmg = unit.takeDamage(collisionDmg, ignoreArmor: true, isPhysical: true);
      addLog('💥 KINETIC SPLAT: ${unit.name} collided! Suffers $splatVictimDmg true impact damage.');

      if (hitObstacle != null) {
        if (hitObstacle.isSolidObstacle) {
          final shattered = hitObstacle.strikePlinth();
          addLog('💥 KINETIC SPLAT: Petrified Plinth ${hitObstacle.name} struck! (Durability: ${hitObstacle.plinthDurability}/3)${shattered ? " - SHATTERED TO DUST!" : ""}');
        } else {
          final obstDmg = hitObstacle.takeDamage(collisionDmg, ignoreArmor: true, isPhysical: true);
          addLog('💥 KINETIC SPLAT: Obstacle ${hitObstacle.name} struck for $obstDmg collision damage!');
        }
      } else {
        addLog('💥 KINETIC SPLAT: ${unit.name} crashed violently into the Citadel Back Wall!');
      }
    }
  }

  /// Rank & Rite Spec Sec 6: Cast 1 Tuning Slip from hand during active ally turn
  bool castTuningSlip(String cardId, {CombatUnitState? targetUnit, int? targetCol, int? targetRow}) {
    if (hasCastTuningSlipThisTurn) {
      addLog('Tuning Slip limit reached! Only 1 Tuning Slip can be cast per active ally turn.');
      lastBannerMessage = '⚠️ 1 TUNING SLIP PER TURN: Select unit action or end turn!';
      return false;
    }
    final success = castCard(cardId, targetUnit: targetUnit, targetCol: targetCol, targetRow: targetRow);
    if (success) {
      hasCastTuningSlipThisTurn = true;
      addLog('TUNING SLIP: Cast slip from Sculptor Tray (Vitae Remaining: $focus/7).');
      if (isTurnExecutionPaused) {
        isRunning = false;
      }
    }
    return success;
  }

  /// Rank & Rite Spec Sec 2: Turn Meter Action Cost Resolution
  /// - Skill / Attack: TM resets to 0.
  /// - Reposition (1 tile shift): TM resets to 7,500 (25% cost). Unit acts again soon.
  void executeUnitAction(
    CombatUnitState unit, {
    bool isReposition = false,
    int? shiftCol,
    int? shiftRow,
    CombatUnitState? explicitTarget,
    String actionType = 'auto',
  }) {
    if (!unit.isAlive || unit.isDowned) return;
    if (isReposition && shiftCol != null && shiftRow != null) {
      movePlayerUnit(unit.id, shiftCol, shiftRow);
      unit.currentAp = CombatUnitState.moveRetainedTm; // 7,500 TM (25% cost per Spec Sec 2)
      addLog('TACTICAL SHIFT: ${unit.name} repositioned (TM retained: 7,500 / 25% cost).');
    } else if (actionType == 'ultimate') {
      castUltimate(unit.id, targetUnit: explicitTarget);
      unit.currentAp = 0;
    } else {
      _executeUnitTurn(unit, explicitTarget: explicitTarget, actionType: actionType);
      final bool isCinderCommanderSkill = (unit.isAshSculptor && actionType != 'auto') ||
          skillTreeState.findSkillForAction(actionType) != null;
      if (!isCinderCommanderSkill) {
        unit.currentAp = 0;
      }
    }
    playerTurnDecisionsCount++;
    hasCastTuningSlipThisTurn = false;
    activeActingUnit = null;
    isTurnExecutionPaused = false;
    isRunning = true; // Resume simulation
    advanceToNextWaveIfPending();
    notifyListeners();
  }

  void _triggerFamiliarSkill(CombatUnitState actingAlly) {
    final fam = activeFamiliar;
    if (fam == null) return;
    final double scale = 1.0 + (familiarRank - 1) * 0.25;
    final livingEnemies = enemyUnits.where((u) => u.isAlive).toList();
    final livingAllies = playerUnits.where((u) => u.isAlive).toList();
    if (livingEnemies.isEmpty || livingAllies.isEmpty) return;

    final sculptor = playerUnits.where((u) => u.isAshSculptor).firstOrNull ?? livingAllies.first;
    final target = livingEnemies.first;

    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    switch (fam) {
      case AshenFamiliarType.cinderHound:
        final dmg = applyDamageToTarget(target, (actingAlly.effectiveAttack * 0.85 * scale).round(), attacker: sculptor, isPhysical: false);
        target.burnDuration = max(target.burnDuration, 90);
        lastBannerMessage = '🐾 ${fam.displayName.toUpperCase()}: Ember Pounce scorches ${target.name} ($dmg DMG)';
        addLog('FAMILIAR (Cinder Hound): Ember Pounce scorches ${target.name} for $dmg DMG + Burn!');
        dispatchAction(SpatialActionEvent(
          id: 'fam_${nowMs}_cinder',
          attackerId: sculptor.id,
          attackerName: fam.displayName,
          skillName: 'Ember Pounce',
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          isPlayerAttacker: true,
          timestampMs: nowMs,
          isHolyOrMagic: true,
        ));
        break;
      case AshenFamiliarType.boneRaven:
        final dmg = applyDamageToTarget(target, (actingAlly.effectiveAttack * 0.75 * scale).round(), attacker: sculptor, isPhysical: true);
        target.armor = max(0, target.armor - (20 * scale).round());
        sculptor.crucibleCinders = min(100, sculptor.crucibleCinders + 8);
        lastBannerMessage = '🐾 ${fam.displayName.toUpperCase()}: Gale Peck hits ${target.name} ($dmg DMG • +8🔥)';
        addLog('FAMILIAR (Bone Raven): Gale Peck strikes ${target.name} for $dmg DMG (-20 Armor, +8 Cinders)!');
        dispatchAction(SpatialActionEvent(
          id: 'fam_${nowMs}_raven',
          attackerId: sculptor.id,
          attackerName: fam.displayName,
          skillName: 'Gale Peck',
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          isPlayerAttacker: true,
          timestampMs: nowMs,
        ));
        break;
      case AshenFamiliarType.mireToad:
        final dmg = applyDamageToTarget(target, (actingAlly.effectiveAttack * 0.70 * scale).round(), attacker: sculptor, isPhysical: false);
        target.poisonStacks += 3;
        lastBannerMessage = '🐾 ${fam.displayName.toUpperCase()}: Venom Spit blights ${target.name} ($dmg DMG • +3 Poison)';
        addLog('FAMILIAR (Mire Toad): Venom Spit hits ${target.name} for $dmg DMG (+3 Poison)!');
        dispatchAction(SpatialActionEvent(
          id: 'fam_${nowMs}_toad',
          attackerId: sculptor.id,
          attackerName: fam.displayName,
          skillName: 'Venom Spit',
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          isPlayerAttacker: true,
          timestampMs: nowMs,
          isHolyOrMagic: true,
        ));
        break;
      case AshenFamiliarType.sanctuaryOwl:
        livingAllies.sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        final lowest = livingAllies.first;
        final heal = (120 * scale).round();
        final shield = (35 * scale).round();
        lowest.hp = min(lowest.maxHp, lowest.hp + heal);
        lowest.aegisShield += shield;
        lastBannerMessage = '🐾 ${fam.displayName.toUpperCase()}: Ward Chirp mends ${lowest.name} (+$heal HP • +$shield Aegis)';
        addLog('FAMILIAR (Sanctuary Owl): Ward Chirp mends ${lowest.name} (+$heal HP, +$shield Aegis)!');
        dispatchAction(SpatialActionEvent(
          id: 'fam_${nowMs}_owl',
          attackerId: sculptor.id,
          attackerName: fam.displayName,
          skillName: 'Ward Chirp',
          targetId: lowest.id,
          targetName: lowest.name,
          damage: 0,
          isHeal: true,
          healAmount: heal,
          healTargetId: lowest.id,
          isPlayerAttacker: true,
          timestampMs: nowMs,
          isHolyOrMagic: true,
        ));
        break;
      case AshenFamiliarType.abyssalDrake:
        int totalDmg = 0;
        final Map<String, int> secondaryHits = {};
        for (int i = 0; i < livingEnemies.length; i++) {
          final e = livingEnemies[i];
          final hit = applyDamageToTarget(e, (actingAlly.effectiveAttack * 0.95 * scale).round(), attacker: sculptor, isPhysical: false);
          totalDmg += hit;
          if (i > 0) secondaryHits[e.id] = hit;
        }
        sculptor.crucibleCinders = min(100, sculptor.crucibleCinders + 6);
        lastBannerMessage = '🐾 ${fam.displayName.toUpperCase()}: Ashen Breath scorches all foes ($totalDmg DMG • +6🔥)';
        addLog('FAMILIAR (Abyssal Drake): Ashen Breath engulfs all foes for $totalDmg DMG (+6 Cinders)!');
        dispatchAction(SpatialActionEvent(
          id: 'fam_${nowMs}_drake',
          attackerId: sculptor.id,
          attackerName: fam.displayName,
          skillName: 'Ashen Breath',
          targetId: target.id,
          targetName: target.name,
          damage: totalDmg,
          secondaryTargetHits: secondaryHits,
          isPlayerAttacker: true,
          timestampMs: nowMs,
          isHolyOrMagic: true,
        ));
        break;
    }
  }

  void _executeUnitTurn(CombatUnitState unit, {CombatUnitState? explicitTarget, String actionType = 'auto'}) {
    if (unit.isPlayer && activeFamiliar != null) {
      _familiarActionCounter++;
      if (_familiarActionCounter >= 4) {
        _familiarActionCounter = 0;
        _triggerFamiliarSkill(unit);
      }
    }
    // --- Ash Sculptor Commander Action System ---
    if (unit.isAshSculptor || unit.id == 'ash_sculptor') {
      _executeAshSculptorTurn(unit, explicitTarget: explicitTarget, actionType: actionType);
      return;
    }
    if (unit.id == 'pyre_zealot') {
      // Pyre Zealot: Winds up 60-tick (2.0s) telegraphed piercing skewer down its column
      // Highlights target nodes with a red tinge, giving 2s to reposition (50% AP) or shield
      final zCol = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.column : 4;
      final zRow = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.row : 2;
      final target = _resolveColumnTarget(unitCol: zCol, targetingPlayers: true);
      final targetNode = target?.occupiedNodes.firstOrNull ?? GridNode(column: zCol, row: 0);
      unit.pendingIntent = SpatialTelegraphIntent(
        id: 'skewer_${currentTick}_${unit.id}',
        skillName: 'Pyre Skewer',
        pattern: TargetPattern.piercingColumnSkewer,
        originCol: zCol,
        originRow: zRow,
        targetNodes: [
          GridNode(column: zCol, row: targetNode.row),
          if (targetNode.row != 0) GridNode(column: zCol, row: 0),
        ],
        triggerTick: currentTick + 60, // 2.0 seconds windup (60 ticks)
        totalWindupTicks: 60,
        rawDamage: unit.attack,
      );
      lastBannerMessage = '⚠️ PYRE ZEALOT WINDS UP: PYRE SKEWER (2.0s)!';
      addLog('${unit.name} begins 2s windup for Pyre Skewer targeting Col ${zCol + 1}!');
    } else if (unit.id == 'cinder_witch') {
      // Cinder Witch: Winds up 60-tick (2.0s) telegraphed Cinder Orb down her column
      final wCol = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.column : 1;
      final wRow = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.row : 2;
      final target = _resolveColumnTarget(unitCol: wCol, targetingPlayers: true);
      final targetNode = target?.occupiedNodes.firstOrNull ?? GridNode(column: wCol, row: 0);
      unit.pendingIntent = SpatialTelegraphIntent(
        id: 'cinder_${currentTick}_${unit.id}',
        skillName: 'Cinder Orb',
        pattern: TargetPattern.singleTarget,
        originCol: wCol,
        originRow: wRow,
        targetNodes: [
          GridNode(column: wCol, row: targetNode.row),
        ],
        triggerTick: currentTick + 60, // 2.0 seconds windup (60 ticks)
        totalWindupTicks: 60,
        rawDamage: unit.attack,
      );
      lastBannerMessage = '⚠️ CINDER WITCH WINDS UP: CINDER ORB (2.0s)!';
      addLog('${unit.name} begins 2s windup for Cinder Orb targeting Col ${wCol + 1}!');
    } else if (!unit.isPlayer &&
        unit.pendingIntent == null &&
        unit.actionCycleCount % 2 == 1 &&
        (unit.archetype == UnitArchetype.backlineCaster ||
            unit.templateId.contains('arbalest') ||
            unit.templateId.contains('archer') ||
            unit.templateId.contains('marksman') ||
            unit.templateId.contains('huskarl') ||
            unit.templateId.contains('golem') ||
            unit.templateId.contains('dreadnought') ||
            unit.templateId.contains('butcher'))) {
      // Dynamic Campaign Enemy Telegraph: Every 2nd turn, enemy casters, marksmen, and heavy vanguards
      // wind up a 60-tick (2.0s) telegraphed strike so players can stun-interrupt, shield, or lane-dodge!
      unit.actionCycleCount++;
      final eCol = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.column : 2;
      final eRow = unit.occupiedNodes.isNotEmpty ? unit.occupiedNodes.first.row : 2;
      final target = _resolveColumnTarget(unitCol: eCol, targetingPlayers: true);
      final targetNode = target?.occupiedNodes.firstOrNull ?? GridNode(column: eCol, row: 0);
      final bool isHeavyVanguard = unit.archetype == UnitArchetype.vanguardMelee;
      final bool isPiercing = unit.archetype == UnitArchetype.reachMidline || unit.templateId.contains('arbalest');
      final skillLabel = isHeavyVanguard
          ? 'Sundering Slam'
          : (isPiercing ? 'Deadeye Volley' : 'Abyssal Hex Bolt');
      unit.pendingIntent = SpatialTelegraphIntent(
        id: 'telegraph_${currentTick}_${unit.id}',
        skillName: skillLabel,
        pattern: isPiercing ? TargetPattern.piercingColumnSkewer : TargetPattern.singleTarget,
        originCol: eCol,
        originRow: eRow,
        targetNodes: [
          GridNode(column: targetNode.column, row: targetNode.row),
          if (isPiercing && targetNode.row != 0) GridNode(column: targetNode.column, row: 0),
        ],
        triggerTick: currentTick + 60,
        totalWindupTicks: 60,
        rawDamage: (unit.effectiveAttack * (isHeavyVanguard ? 1.45 : 1.40)).round(),
      );
      lastBannerMessage = '⚠️ ${unit.name.toUpperCase()} WINDS UP: ${skillLabel.toUpperCase()} (2.0s — STUN TO INTERRUPT)!';
      addLog('TELEGRAPH: ${unit.name} winds up $skillLabel targeting Col ${targetNode.column + 1} in 2.0s!');
    } else if (unit.archetype == UnitArchetype.reachMidline) {
      _executeReachMidlineAction(unit, explicitTarget: explicitTarget, actionType: actionType);
    } else if (unit.archetype == UnitArchetype.vanguardMelee) {
      _executeVanguardAction(unit, explicitTarget: explicitTarget, actionType: actionType);
    } else if (unit.archetype == UnitArchetype.backlineCaster) {
      _executeCasterAction(unit, explicitTarget: explicitTarget, actionType: actionType);
    } else if (unit.id.startsWith('world_boss_')) {
      _executeWorldBossTurn(unit);
    } else if (unit.id == 'gorgoroth_boss' || unit.archetype == UnitArchetype.colossusBehemoth) {
      // Regular attack if not channeling
      if (unit.pendingIntent == null) {
        final target = _resolveColumnTarget(unitCol: 1, targetingPlayers: true) ??
            _resolveColumnTarget(unitCol: 2, targetingPlayers: true);
        if (target != null) {
          final dmg = applyDamageToTarget(target, unit.attack, attacker: unit, isPhysical: true);
          addLog('${unit.name} crushes ${target.name} for $dmg DMG.');
          dispatchAction(SpatialActionEvent(
            id: 'act_${currentTick}_${unit.id}',
            attackerId: unit.id,
            attackerName: unit.name,
            skillName: 'Titanic Crush',
            targetId: target.id,
            targetName: target.name,
            damage: dmg,
            isPlayerAttacker: false,
            pattern: TargetPattern.singleTarget,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      }
    }
  }

  /// World Boss combat turn cadence:
  /// - Attacks 1 & 2: Heavy 'World-Eater Crush' with armor penetration & % Max HP scaling.
  /// - Every 3rd Attack: Devastating squad-wide signature skill unique to each rotating boss.
  void _executeWorldBossTurn(CombatUnitState unit) {
    final livingPlayers = playerUnits.where((u) => u.isAlive).toList();
    if (livingPlayers.isEmpty) return;

    unit.actionCycleCount++;
    final bool isSignatureTurn = unit.actionCycleCount % 3 == 0;

    if (isSignatureTurn) {
      final bool isGorg = unit.id.contains('pyre') ||
          unit.id.contains('gorgoroth') ||
          unit.templateId.contains('gorgoroth');
      final bool isMorvath = unit.id.contains('marrow') ||
          unit.id.contains('morvath') ||
          unit.templateId.contains('morvath');
      final String skillName = isGorg
          ? 'Cataclysmic Pyre'
          : (isMorvath ? 'Plague Cataclysm' : 'Abyssal Soul Rift');

      CombatUnitState? primaryTarget;
      int primaryDmg = 0;
      int totalDmg = 0;
      final Map<String, int> secondaryHits = {};

      for (final ally in livingPlayers) {
        final int rawDmg = (unit.attack * 2.15).round() + (ally.maxHp * 0.12).round();
        final int dmg = applyDamageToTarget(
          ally,
          rawDmg,
          attacker: unit,
          trajectory: AttackTrajectory.lobbedMagic,
          isPhysical: false,
          isAoe: true,
          armorPenetration: 0.35,
        );
        totalDmg += dmg;
        if (isGorg) {
          ally.burnDuration = max(ally.burnDuration, 90);
          ally.armor = max(0, ally.armor - 20);
        } else if (isMorvath) {
          ally.poisonStacks += 2;
          ally.vulnerableDuration = max(ally.vulnerableDuration, 90);
        } else {
          ally.vulnerableDuration = max(ally.vulnerableDuration, 90);
        }
        if (primaryTarget == null) {
          primaryTarget = ally;
          primaryDmg = dmg;
        } else {
          secondaryHits[ally.id] = dmg;
        }
      }

      if (!isGorg && !isMorvath) {
        final sculptor = livingPlayers.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
        if (sculptor != null) {
          sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 15);
        }
      }

      lastBannerMessage = '💀 ${unit.name.toUpperCase()} UNLEASHES ${skillName.toUpperCase()}!';
      addLog('💀 WORLD BOSS SKILL: ${unit.name} unleashes $skillName for $totalDmg total squad DMG!');
      if (primaryTarget != null) {
        dispatchAction(SpatialActionEvent(
          id: 'wb_sig_${currentTick}_${unit.id}',
          attackerId: unit.id,
          attackerName: unit.name,
          skillName: skillName,
          targetId: primaryTarget.id,
          targetName: primaryTarget.name,
          damage: primaryDmg,
          secondaryTargetHits: secondaryHits,
          isCrit: true,
          isSignatureSkill: true,
          isHolyOrMagic: true,
          isPlayerAttacker: false,
          pattern: TargetPattern.horizontalRowScythe,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
      return;
    }

    final target = _resolveColumnTarget(unitCol: 1, targetingPlayers: true) ??
        _resolveColumnTarget(unitCol: 2, targetingPlayers: true) ??
        livingPlayers.first;
    final int rawDmg = (unit.attack * 1.30).round() + (target.maxHp * 0.08).round();
    final int dmg = applyDamageToTarget(
      target,
      rawDmg,
      attacker: unit,
      isPhysical: true,
      armorPenetration: 0.25,
    );
    final int cycleStep = unit.actionCycleCount % 3;
    addLog('${unit.name} crushes ${target.name} with World-Eater Crush for $dmg DMG ($cycleStep/3).');
    dispatchAction(SpatialActionEvent(
      id: 'act_${currentTick}_${unit.id}',
      attackerId: unit.id,
      attackerName: unit.name,
      skillName: 'World-Eater Crush',
      targetId: target.id,
      targetName: target.name,
      damage: dmg,
      isPlayerAttacker: false,
      pattern: TargetPattern.singleTarget,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  /// Applies Crucible Grafted Trait proc & Active Commander Aura on any attack or signature skill
  String? _applyGraftedTraitProc(CombatUnitState attacker, CombatUnitState target, int damageDealt) {
    // --- GDD Sec 6.1: Plinth Chiseled Soul-Traits On-Hit Triggers ---
    for (final chiselId in attacker.chiseledTraitIds) {
      if (chiselId == 'vampiric_sinew' && damageDealt > 0) {
        final healAmt = max(6, (damageDealt * 0.15).round());
        attacker.hp = min(attacker.maxHp, attacker.hp + healAmt);
        if (attacker.isPlayer) _recordUnitHealing(attacker.id, healAmt);
        addLog('  🩸 [CHISEL: VAMPIRIC SINEW] ${attacker.name} siphons +$healAmt HP!');
      } else if (chiselId == 'brimstone_core') {
        target.burnDuration = max(target.burnDuration, 3 * 30);
        addLog('  🔥 [CHISEL: BRIMSTONE CORE] ${target.name} ignited for 3s burn!');
      } else if (chiselId == 'porous_edge') {
        target.armor = max(0, (target.armor * 0.80).round());
        addLog('  ⚔️ [CHISEL: POROUS EDGE] ${attacker.name} shreds 20% of ${target.name}\'s Armor!');
      }
    }
    // Active Commander Aura: Lord Vladislav's Crimson Tithe (+10% Vampiric Siphon vs Wounded/Bleeding foes)
    if (attacker.isPlayer &&
        commandService?.activeGeneralType == GeneralType.vladislav &&
        damageDealt > 0 &&
        (target.bleedStacks > 0 || target.hp < target.maxHp)) {
      final titheHeal = max(5, (damageDealt * 0.12).round());
      attacker.hp = min(attacker.maxHp, attacker.hp + titheHeal);
      _recordUnitHealing(attacker.id, titheHeal);
      addLog('  🩸 [AURA: CRIMSON TITHE] ${attacker.name} siphons +$titheHeal HP from wounded ${target.name}!');
    }
    // Active Commander Aura: Arch-Lich Malakor's Carrion Miasma (If target died, spread +2 Poison to all enemies)
    if (attacker.isPlayer &&
        commandService?.activeGeneralType == GeneralType.malakor &&
        !target.isAlive) {
      for (final other in enemyUnits.where((u) => u.isAlive)) {
        other.poisonStacks += 2;
      }
      addLog('  ☠️ [AURA: CARRION MIASMA] Slain ${target.name} erupts, infecting all enemies with +2 Poison!');
    }
    final trait = attacker.graftedTraitId;
    if (trait == null || trait.isEmpty) return null;
    final t = trait.toLowerCase();

    if (t.contains('vampiric') || t.contains('siphon') || t.contains('leech')) {
      final healAmt = max(8, (damageDealt * 0.25).round());
      attacker.hp = min(attacker.maxHp, attacker.hp + healAmt);
      if (attacker.isPlayer) _recordUnitHealing(attacker.id, healAmt);
      addLog('  🧬 [GRAFT: VAMPIRIC CONDUIT] ${attacker.name} siphons +$healAmt HP!');
      return 'VAMPIRIC CONDUIT (+$healAmt HP)';
    }
    if (t.contains('rabid') || t.contains('serrated') || t.contains('bleed') || t.contains('hemorrhage')) {
      target.bleedStacks += 1;
      attacker.hasteDuration = max(attacker.hasteDuration, 60); // 2s Haste
      addLog('  🧬 [GRAFT: SERRATED LINEAGE] ${attacker.name} inflicts +1 Bleed & gains 2s Haste!');
      return 'SERRATED LINEAGE (+1 BLEED & HASTE)';
    }
    if (t.contains('bastion') || t.contains('carapace') || t.contains('bulwark') || t.contains('iron') || t.contains('shield')) {
      attacker.aegisShield += 20; attacker.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      if (attacker.isPlayer) _recordUnitShielding(attacker.id, 20);
      addLog('  🧬 [GRAFT: IRON BASTION] ${attacker.name} fortifies with +20 Aegis Shield!');
      return 'IRON BASTION (+20 AEGIS)';
    }
    if (t.contains('solar') || t.contains('cinder') || t.contains('pyre') || t.contains('burn') || t.contains('flame')) {
      target.burnDuration = max(target.burnDuration, 60); // 2s Burn
      addLog('  🧬 [GRAFT: SOLAR IGNITION] ${attacker.name} ignites ${target.name} for 2s Burn!');
      return 'SOLAR IGNITION (+2s BURN)';
    }
    if (t.contains('miasma') || t.contains('venom') || t.contains('blight') || t.contains('poison') || t.contains('spore')) {
      target.poisonStacks += 2;
      addLog('  🧬 [GRAFT: MIASMIC SPORES] ${attacker.name} infects ${target.name} with +2 Poison!');
      return 'MIASMIC SPORES (+2 POISON)';
    }
    if (t.contains('keen') || t.contains('predator') || t.contains('pack') || t.contains('execution')) {
      final bonusDmg = max(5, (damageDealt * 0.20).round());
      target.takeDamage(bonusDmg, ignoreArmor: true, isPhysical: true);
      attacker.currentAp = min(SpatialCombatEngine.tickThreshold, attacker.currentAp + 1200);
      addLog('  🧬 [GRAFT: PREDATOR INSTINCT] ${attacker.name} deals +$bonusDmg True DMG & gains +1,200 AP!');
      return 'PREDATOR INSTINCT (+$bonusDmg DMG & AP)';
    }

    // Default generic Crucible Graft proc
    final bonusDmg = max(5, (damageDealt * 0.15).round());
    target.takeDamage(bonusDmg, ignoreArmor: true, isPhysical: true);
    attacker.aegisShield += 15; attacker.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
    if (attacker.isPlayer) _recordUnitShielding(attacker.id, 15);
    final label = attacker.graftedTraitDisplayName?.split(' (').first.toUpperCase() ?? 'CRUCIBLE GRAFT';
    addLog('  🧬 [GRAFT: $label] ${attacker.name} deals +$bonusDmg True DMG & gains +15 Aegis!');
    return '$label (+$bonusDmg DMG & +15 AEGIS)';
  }

  /// Suggestion 1: Status Synergies & Elemental/Kinetic Combos
  /// - Bleed Detonation: Physical hits on targets with >= 2 Bleed consume stacks for massive kinetic burst + adjacent splash!
  /// - Solar Ignition: Holy/Fire/Magic hits on burning targets cause burn spread to rank/column + 30% bonus magic damage!
  /// - Armor Shatter / Stagger: When an attack drops enemy armor to 0, target is Staggered (-2,500 AP penalty)!
  void _applyStatusSynergies(
    CombatUnitState attacker,
    CombatUnitState target,
    int damageDealt, {
    required bool isPhysical,
    bool isHolyOrMagic = false,
  }) {
    if (!target.isAlive) return;
    final opposingSquad = target.isPlayer ? playerUnits : enemyUnits;

    // 1. Bleed Detonation
    if (isPhysical && target.bleedStacks >= 2) {
      final detonatedStacks = target.bleedStacks;
      target.bleedStacks = 0;
      bleedDetonationsCount++;
      final burstDmg = (detonatedStacks * 28 * reckoningDamageMultiplier).round();
      final directDmg = target.takeDamage(burstDmg, ignoreArmor: true, isPhysical: true);
      addLog('🩸 BLEED DETONATION! ${attacker.name} consumed $detonatedStacks bleed on ${target.name} for $directDmg kinetic burst!');

      final tCol = target.occupiedNodes.firstOrNull?.column ?? 0;
      final tRow = target.occupiedNodes.firstOrNull?.row ?? 0;
      for (final neighbor in opposingSquad.where((u) => u.isAlive && u.id != target.id && u.occupiedNodes.any((n) => (n.column - tCol).abs() <= 1 && (n.row - tRow).abs() <= 1))) {
        final splashDmg = neighbor.takeDamage((burstDmg * 0.50).round(), ignoreArmor: true, isPhysical: true);
        addLog('  🩸 Splash Detonation: ${neighbor.name} took $splashDmg burst damage!');
      }
      lastBannerMessage = '🩸 BLEED DETONATION: ${target.name} shattered for $directDmg burst!';
    }

    // 2. Solar Ignition (Holy or Magic strike on Burning enemy)
    if (isHolyOrMagic && target.burnDuration > 0) {
      solarIgnitionsCount++;
      final bonusBurnDmg = (damageDealt * 0.30).round();
      target.takeDamage(bonusBurnDmg, ignoreArmor: true, isPhysical: false);
      final tCol = target.occupiedNodes.firstOrNull?.column ?? 0;
      final tRow = target.occupiedNodes.firstOrNull?.row ?? 0;
      for (final neighbor in opposingSquad.where((u) => u.isAlive && u.id != target.id && u.occupiedNodes.any((n) => n.column == tCol || n.row == tRow))) {
        neighbor.burnDuration = max(neighbor.burnDuration, 60);
        addLog('  🔥 Solar Ignition spread to ${neighbor.name} (2s Burn)!');
      }
      addLog('🔥 SOLAR IGNITION! ${attacker.name} ignited ${target.name} for +$bonusBurnDmg Holy Burn DMG!');
      lastBannerMessage = '🔥 SOLAR IGNITION: Holy flames engulf ${target.name} squad!';
    }

    // 3. Armor Shattered -> Stagger & Interruption
    if (target.maxArmor > 0 && target.armor <= 0 && target.isAlive) {
      target.currentAp = max(0, target.currentAp - 2500);
      target.vulnerableDuration = max(target.vulnerableDuration, 90);
      if (target.pendingIntent != null) {
        final canceledSkill = target.pendingIntent!.skillName;
        target.pendingIntent = null;
        interruptsCount++;
        addLog("🛑 STRIKE INTERRUPTED! ${attacker.name} shattered ${target.name}'s stance, canceling $canceledSkill!");
        lastBannerMessage = "🛑 STRIKE INTERRUPTED: ${target.name}'s $canceledSkill canceled!";
        dispatchAction(SpatialActionEvent(
          id: 'interrupt_armor_${currentTick}_${target.id}',
          attackerId: attacker.id,
          attackerName: attacker.name,
          skillName: 'Armor Shatter Interrupt',
          targetId: target.id,
          targetName: target.name,
          damage: 0,
          isPlayerAttacker: attacker.isPlayer,
          isInterrupt: true,
          interruptedSkillName: canceledSkill,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
        _triggerChainAssist(attacker, target);
      } else {
        addLog('⚡ ARMOR SHATTERED! ${target.name} is STAGGERED (-2,500 AP, Vulnerable 3s)!');
        lastBannerMessage = '⚡ ARMOR SHATTERED: ${target.name} staggered!';
        _triggerChainAssist(attacker, target);
      }
    }

    // 4. Heavy Vanguard Strikes or Crits trigger Knockback and Bowling Collisions
    if (isPhysical && (damageDealt >= (attacker.effectiveAttack * 1.15).round() || attacker.archetype == UnitArchetype.vanguardMelee)) {
      _applyKnockbackAndCollision(attacker, target, baseDamage: damageDealt);
    }
  }

  /// Applies Dynamic Knockback and Collision Splats
  void _applyKnockbackAndCollision(CombatUnitState attacker, CombatUnitState target, {required int baseDamage}) {
    if (!target.isAlive || target.isDisplacementImmune || target.occupiedNodes.isEmpty) return;
    if (target.footprint != UnitFootprint.single1x1) return;

    final int currentCol = target.occupiedNodes.first.column;
    final int currentRow = target.occupiedNodes.first.row;
    final opposingSquad = target.isPlayer ? playerUnits : enemyUnits;

    knockbacksCount++;

    if (currentRow >= 2) {
      wallSplatsCount++;
      final wallCrushDmg = (baseDamage * 0.45).round();
      final actualDmg = wallCrushDmg > 18 ? wallCrushDmg : 18;
      final taken = target.takeDamage(actualDmg, ignoreArmor: true, isPhysical: true);
      target.currentAp = target.currentAp > 2000 ? target.currentAp - 2000 : 0;
      addLog('WALL SPLAT! ${target.name} slammed into the arena boundary for $taken crush DMG (-2,000 TM Daze)!');
      lastBannerMessage = 'WALL SPLAT: ${target.name} crushed against arena barrier!';
      dispatchAction(SpatialActionEvent(
        id: 'splat_${currentTick}_${totalActionsCount}_${target.id}',
        attackerId: attacker.id,
        attackerName: attacker.name,
        skillName: 'Wall Splat Crush',
        targetId: target.id,
        targetName: target.name,
        damage: taken,
        isPlayerAttacker: attacker.isPlayer,
        isKnockback: true,
        isWallSplat: true,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
      return;
    }

    final int targetRow = currentRow + 1;
    final collider = opposingSquad.where((u) => u.isAlive && u.id != target.id && u.occupiedNodes.any((n) => n.column == currentCol && n.row == targetRow)).firstOrNull;

    if (collider != null) {
      collisionsCount++;
      final collisionDmg = (baseDamage * 0.40).round();
      final actualDmg = collisionDmg > 15 ? collisionDmg : 15;
      final taken1 = target.takeDamage(actualDmg, ignoreArmor: true, isPhysical: true);
      final taken2 = collider.takeDamage(actualDmg, ignoreArmor: true, isPhysical: true);
      target.currentAp = target.currentAp > 1500 ? target.currentAp - 1500 : 0;
      collider.currentAp = collider.currentAp > 1500 ? collider.currentAp - 1500 : 0;

      addLog('BOWLING COLLISION! ${target.name} bowled backward into ${collider.name}! Both take $taken1 collision damage (-1,500 TM)!');
      lastBannerMessage = 'COLLISION: ${target.name} bowled into ${collider.name}!';
      dispatchAction(SpatialActionEvent(
        id: 'collide_${currentTick}_${totalActionsCount}_${target.id}',
        attackerId: attacker.id,
        attackerName: attacker.name,
        skillName: 'Bowling Collision',
        targetId: target.id,
        targetName: target.name,
        damage: taken1,
        secondaryTargetHits: {collider.id: taken2},
        isPlayerAttacker: attacker.isPlayer,
        isKnockback: true,
        isUnitCollision: true,
        collidedWithUnitName: collider.name,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } else {
      target.occupiedNodes = [
        GridNode(column: currentCol, row: targetRow, occupantUnitId: target.id),
      ];
      target.currentAp = target.currentAp > 1000 ? target.currentAp - 1000 : 0;
      final rowLabel = targetRow == 1 ? 'Mid' : 'Back';
      addLog('KNOCKBACK! ${target.name} pushed back to Row $rowLabel (-1,000 TM)!');
      dispatchAction(SpatialActionEvent(
        id: 'knock_${currentTick}_${totalActionsCount}_${target.id}',
        attackerId: attacker.id,
        attackerName: attacker.name,
        skillName: 'Knockback Push',
        targetId: target.id,
        targetName: target.name,
        damage: 0,
        isPlayerAttacker: attacker.isPlayer,
        isKnockback: true,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }
  }

  /// Triggers Ally Chain Assist (Tag-Team Combos)
  void _triggerChainAssist(CombatUnitState primaryAttacker, CombatUnitState target) {
    if (!target.isAlive) return;
    final friendlySquad = primaryAttacker.isPlayer ? playerUnits : enemyUnits;

    final assistCandidate = friendlySquad.where((u) => u.isAlive && u.id != primaryAttacker.id).toList();
    if (assistCandidate.isEmpty) return;

    assistCandidate.sort((a, b) => b.effectiveAttack.compareTo(a.effectiveAttack));
    final ally = assistCandidate.first;

    chainAssistsCount++;
    final assistDmg = (ally.effectiveAttack * 0.45).round();
    final actualAssistDmg = assistDmg > 12 ? assistDmg : 12;
    final dmgDealt = applyDamageToTarget(target, actualAssistDmg, attacker: ally, isPhysical: true);

    addLog('TAG-TEAM ASSIST! ${ally.name} coordinated with ${primaryAttacker.name}, striking ${target.name} for $dmgDealt bonus DMG!');
    lastBannerMessage = 'ASSIST! ${ally.name} follow-up strike for $dmgDealt DMG!';

    dispatchAction(SpatialActionEvent(
      id: 'assist_${currentTick}_${totalActionsCount}_${ally.id}_${target.id}',
      attackerId: ally.id,
      attackerName: ally.name,
      skillName: 'Tag-Team Assist',
      targetId: target.id,
      targetName: target.name,
      damage: dmgDealt,
      isPlayerAttacker: ally.isPlayer,
      isAssistStrike: true,
      assistAttackerId: ally.id,
      assistAttackerName: ally.name,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    ));
  }

  void _executeSignatureSkill(CombatUnitState unit, CombatUnitState target) {
    final key = '${unit.id.toLowerCase()}_${unit.templateId.toLowerCase()}';
    final skillName = unit.signatureSkillName;
    int dmg = 0;
    int appliedBleed = 0;
    TargetPattern pattern = TargetPattern.singleTarget;
    final Map<String, int> secondaryHits = {};
    final friendlySquad = unit.isPlayer ? playerUnits : enemyUnits;
    final opposingSquad = unit.isPlayer ? enemyUnits : playerUnits;

    if (key.contains('vladislav')) {
      final rawDmg = (unit.effectiveAttack * 1.60).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      appliedBleed = 2;
      target.bleedStacks += appliedBleed;
      final drainHeal = max(15, (dmg * 0.35).round());
      unit.hp = min(unit.maxHp, unit.hp + drainHeal);
      if (unit.isPlayer) _recordUnitHealing(unit.id, drainHeal);
      pattern = TargetPattern.horizontalRowScythe;
      addLog('★ SIGNATURE SKILL: ${unit.name} unleashes $skillName on ${target.name} for $dmg DMG (+2 Bleed, +$drainHeal HP drained)!');
    } else if (key.contains('valeria')) {
      final rawDmg = (unit.effectiveAttack * 1.45).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      target.sunderArmor(0.25);
      target.currentAp = max(0, target.currentAp - 1500);
      for (final ally in friendlySquad.where((u) => u.isAlive && u.currentDepth == RowDepth.front)) {
        ally.aegisShield += 25; ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        if (unit.isPlayer) _recordUnitShielding(unit.id, 25);
      }
      pattern = TargetPattern.piercingColumnSkewer;
      addLog('★ SIGNATURE SKILL: ${unit.name} unleashes $skillName for $dmg DMG, sunders 25% Armor, and shields Frontline (+25 Aegis)!');
    } else if (key.contains('malakor')) {
      final rawDmg = (unit.effectiveAttack * 1.60).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      target.burnDuration = max(target.burnDuration, 90);
      target.vulnerableDuration = max(target.vulnerableDuration, 90);
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} calls down $skillName on ${target.name} for $dmg Holy DMG (3s Burn & Vulnerable)!');
    } else if (key.contains('morrigan')) {
      final rawDmg = (unit.effectiveAttack * 1.45).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      target.poisonStacks += 3;
      target.vulnerableDuration = max(target.vulnerableDuration, 90);
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} weaves $skillName on ${target.name} for $dmg DMG (+3 Poison & Vulnerable)!');
    } else if (key.contains('void_bound') || (key.contains('sentinel') && key.contains('obsidian'))) {
      final rawDmg = (unit.effectiveAttack * 1.40).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      target.armor = max(0, target.armor - 20);
      unit.aegisShield += 35;
      unit.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      if (unit.isPlayer) _recordUnitShielding(unit.id, 35);
      for (final other in opposingSquad.where((u) => u.isAlive && u.id != target.id && u.currentDepth == target.currentDepth)) {
        final shock = applyDamageToTarget(other, 30, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        secondaryHits[other.id] = shock;
      }
      pattern = TargetPattern.horizontalRowScythe;
      addLog('★ SIGNATURE SKILL: ${unit.name} triggers $skillName for $dmg DMG, pulses arcane shockwave, and gains +35 Aegis!');
    } else if (key.contains('void_ripper') || key.contains('shadow_flayer')) {
      final lowestEhpTarget = opposingSquad.where((u) => u.isAlive).toList()
        ..sort((a, b) => a.ehp.compareTo(b.ehp));
      final actualTarget = lowestEhpTarget.firstOrNull ?? target;
      final rawDmg = (unit.effectiveAttack * 1.65).round();
      dmg = applyDamageToTarget(actualTarget, rawDmg, attacker: unit, trajectory: AttackTrajectory.flanking, isPhysical: true);
      actualTarget.bleedStacks += 2;
      unit.currentAp = min(SpatialCombatEngine.tickThreshold, unit.currentAp + 2000);
      pattern = TargetPattern.reachMidToFront;
      addLog('★ SIGNATURE SKILL: ${unit.name} phases behind ${actualTarget.name} with $skillName for $dmg CRIT DMG (+2 Bleed, +2,000 AP)!');
    } else if (key.contains('void_ray') || key.contains('acolyte_slinger')) {
      final rawDmg = (unit.effectiveAttack * 1.55).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, ignoreArmor: true, isPhysical: false);
      target.sunderArmor(0.20);
      pattern = TargetPattern.piercingColumnSkewer;
      addLog('★ SIGNATURE SKILL: ${unit.name} channels $skillName piercing ${target.name} for $dmg True DMG & sunders 20% Armor!');
    } else if (key.contains('arch_warlock') || key.contains('cultist_apprentice')) {
      final rawDmg = (unit.effectiveAttack * 1.50).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      target.currentAp = max(0, target.currentAp - 2000);
      target.vulnerableDuration = max(target.vulnerableDuration, 90);
      for (final other in opposingSquad.where((u) => u.isAlive && u.id != target.id).take(2)) {
        final pull = applyDamageToTarget(other, 35, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        other.currentAp = max(0, other.currentAp - 1000);
        secondaryHits[other.id] = pull;
      }
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} creates $skillName on ${target.name} for $dmg DMG (Gravity Singularity pulls enemy line)!');
    } else if (key.contains('dark_gate') || key.contains('chanter')) {
      final rawDmg = (unit.effectiveAttack * 1.30).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      final allies = friendlySquad.where((u) => u.isAlive).toList()
        ..sort((a, b) => a.currentAp.compareTo(b.currentAp));
      final lowestApAlly = allies.firstOrNull;
      if (lowestApAlly != null) {
        lowestApAlly.currentAp = min(SpatialCombatEngine.tickThreshold, lowestApAlly.currentAp + 3000);
        lowestApAlly.aegisShield += 35;
        lowestApAlly.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        if (unit.isPlayer) _recordUnitShielding(unit.id, 35);
      }
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} opens $skillName for $dmg DMG and grants +3,000 AP & +35 Aegis to ${lowestApAlly?.name ?? unit.name}!');
    } else if (key.contains('ossuary_golem') || key.contains('golem')) {
      final rawDmg = (unit.effectiveAttack * 1.45).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      target.stunDuration = max(target.stunDuration, 45);
      final int wardAmt = (20 * (unit.isPlayer ? retinueHealShieldMultiplier : 1.0)).round();
      for (final ally in friendlySquad.where((u) => u.isAlive)) {
        ally.aegisShield += wardAmt;
        ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        if (unit.isPlayer) _recordUnitShielding(unit.id, wardAmt);
      }
      pattern = TargetPattern.horizontalRowScythe;
      addLog('★ SIGNATURE SKILL: ${unit.name} crushes ${target.name} for $dmg DMG (1.5s Stun) and wards all allies (+$wardAmt Aegis)!');
    } else if (key.contains('pyre_lancer') || key.contains('lancer')) {
      final bool wasBurning = target.burnDuration > 0;
      final rawDmg = (unit.effectiveAttack * 1.55).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.flanking, isPhysical: true);
      target.burnDuration = max(target.burnDuration, 90);
      final targetCol = target.occupiedNodes.firstOrNull?.column;
      if (targetCol != null) {
        for (final colFoe in opposingSquad.where((u) => u.isAlive && u.id != target.id && u.occupiedNodes.any((n) => n.column == targetCol))) {
          final pierceDmg = applyDamageToTarget(colFoe, (rawDmg * 0.70).round(), attacker: unit, trajectory: AttackTrajectory.flanking, isPhysical: true);
          colFoe.burnDuration = max(colFoe.burnDuration, 90);
          secondaryHits[colFoe.id] = pierceDmg;
        }
      }
      if (unit.isPlayer && wasBurning) {
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 6, sourceUnitId: unit.id);
        }
      }
      pattern = TargetPattern.piercingColumnSkewer;
      addLog('★ SIGNATURE SKILL: ${unit.name} impales ${target.name} for $dmg DMG (3s Column Burn${wasBurning ? ", +6 Cinders" : ""})!');
    } else if (key.contains('plague_apothecary') || key.contains('apothecary')) {
      final rawDmg = (unit.effectiveAttack * 1.30).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      target.poisonStacks += 3;
      for (final other in opposingSquad.where((u) => u.isAlive && u.id != target.id).take(2)) {
        other.poisonStacks += 2;
      }
      final allies = friendlySquad.where((u) => u.isAlive).toList()
        ..sort((a, b) => (a.hp / max(1, a.maxHp)).compareTo(b.hp / max(1, b.maxHp)));
      final lowestAlly = allies.firstOrNull;
      int healAmt = 0;
      if (lowestAlly != null) {
        healAmt = max(16, (lowestAlly.maxHp * 0.12 * (unit.isPlayer ? retinueHealShieldMultiplier : 1.0)).round());
        final before = lowestAlly.hp;
        lowestAlly.hp = min(lowestAlly.maxHp, lowestAlly.hp + healAmt);
        if (unit.isPlayer) _recordUnitHealing(unit.id, lowestAlly.hp - before);
      }
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} brews Blight Tonic for $dmg DMG (+3/+2 Poison) & mends ${lowestAlly?.name ?? unit.name} (+$healAmt HP)!');
    } else if (key.contains('iron_footman') || key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut') || key.contains('dreadnought')) {
      final rawDmg = (unit.effectiveAttack * 1.45).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      target.armor = max(0, target.armor - 20);
      target.currentAp = max(0, target.currentAp - 2500);
      target.stunDuration = max(target.stunDuration, 45); // 1.5s Concussive Stun
      if (target.hasBreakBar && !target.isStaggered) {
        if (target.damageStagger(35)) {
          lastBannerMessage = '⚡ ${target.name.toUpperCase()} STAGGERED BY SHIELD BASH!';
          resetPhaseTimer('Boss Stagger Break');
        }
      }
      final int wardAmt = (40 * (unit.isPlayer ? retinueHealShieldMultiplier : 1.0)).round();
      unit.aegisShield += wardAmt;
      unit.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      if (unit.isPlayer) {
        _recordUnitShielding(unit.id, wardAmt);
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          sculptor.aegisShield += wardAmt;
          sculptor.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitShielding(unit.id, wardAmt);
        }
      }
      addLog('★ SIGNATURE SKILL: ${unit.name} [$skillName] stuns ${target.name} for $dmg DMG (1.5s Stun, +35 Stagger) and shields self & Sculptor (+$wardAmt Aegis)!');
      lastBannerMessage = '🛡️ CONCUSSIVE SHIELD BASH: ${unit.name} stunned ${target.name} & warded the Sculptor!';
    } else if (key.contains('sanguine_blade') || key.contains('duelist') || key.contains('flayer')) {
      final int existingBleed = target.bleedStacks;
      final int bleedDetonation = existingBleed > 0 ? existingBleed * 22 : 0;
      if (existingBleed > 0) target.bleedStacks = 0;
      final rawDmg = (unit.effectiveAttack * 1.85).round() + bleedDetonation;
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.flanking, isPhysical: true);
      appliedBleed = 2;
      target.bleedStacks += appliedBleed;
      unit.currentAp = min(SpatialCombatEngine.tickThreshold, unit.currentAp + 2500);
      if (unit.isPlayer) {
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 8, sourceUnitId: unit.id);
        }
      }
      pattern = TargetPattern.reachMidToFront;
      addLog('★ SIGNATURE SKILL: ${unit.name} [$skillName] crits ${target.name} for $dmg DMG (detonated $existingBleed Bleeds) and channels +8 Cinders!');
      lastBannerMessage = '🗡️ CRIMSON RIPOSTE: ${unit.name} detonated Bleeds & channeled +8 Cinders!';
    } else if (key.contains('arbalest') || key.contains('marksman') || key.contains('archer')) {
      final rawDmg = (unit.effectiveAttack * 1.60).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.flanking, ignoreArmor: true, isPhysical: true);
      target.sunderArmor(0.35);
      target.vulnerableDuration = max(target.vulnerableDuration, 90);
      if (target.hasBreakBar && !target.isStaggered) {
        target.damageStagger(30);
      }
      final targetRow = target.occupiedNodes.firstOrNull?.row;
      if (targetRow != null) {
        for (final rowFoe in opposingSquad.where((u) => u.isAlive && u.id != target.id && u.occupiedNodes.any((n) => n.row == targetRow))) {
          final pierceDmg = applyDamageToTarget(rowFoe, (rawDmg * 0.75).round(), attacker: unit, trajectory: AttackTrajectory.flanking, ignoreArmor: true, isPhysical: true);
          rowFoe.sunderArmor(0.25);
          secondaryHits[rowFoe.id] = pierceDmg;
        }
      }
      pattern = TargetPattern.piercingColumnSkewer;
      addLog('★ SIGNATURE SKILL: ${unit.name} fires $skillName piercing ${target.name} for $dmg DMG (-35% Armor Shred & 3s Vulnerable)!');
    } else if (key.contains('hound') || key.contains('cerberus') || key.contains('warhound')) {
      final bool isLowHpExecute = target.maxHp > 0 && (target.hp / target.maxHp) < 0.50;
      final rawDmg = (unit.effectiveAttack * (isLowHpExecute ? 2.20 : 1.65)).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, isPhysical: true);
      appliedBleed = 3;
      target.bleedStacks += appliedBleed;
      unit.hasteDuration = max(unit.hasteDuration, 90);
      addLog('★ SIGNATURE SKILL: ${unit.name} executes $skillName on ${target.name} for $dmg DMG (+3 Bleed & 3s Haste)!');
    } else if (key.contains('sun_smith') || key.contains('cleric') || key.contains('medicus') || key.contains('priestess') || key.contains('alchemist')) {
      final rawDmg = (unit.effectiveAttack * 1.30).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      final double mult = unit.isPlayer ? retinueHealShieldMultiplier : 1.0;
      final int healAmt = (45 * mult).round();
      final int shieldAmt = (30 * mult).round();
      for (final ally in friendlySquad.where((u) => u.isAlive)) {
        final int before = ally.hp;
        ally.hp = min(ally.maxHp, ally.hp + healAmt);
        ally.aegisShield += shieldAmt;
        ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        if (unit.isPlayer) {
          _recordUnitHealing(unit.id, ally.hp - before);
          _recordUnitShielding(unit.id, shieldAmt);
        }
      }
      if (unit.isPlayer && focus < maxFocus) {
        focus = min(maxFocus, focus + 1);
      }
      pattern = TargetPattern.stAshlarCross;
      addLog('★ SIGNATURE SKILL: ${unit.name} channels $skillName for $dmg Holy DMG, healing squad (+$healAmt HP) & granting +$shieldAmt Aegis Barrier!');
      lastBannerMessage = '✨ EMBER BENEDICTION: ${unit.name} healed & shielded the squad!';
    } else if (key.contains('cinder_witch') || key.contains('scribe') || key.contains('sorcerer') || key.contains('archon') || key.contains('occultist') || key.contains('blood_initiate')) {
      final rawDmg = (unit.effectiveAttack * 1.55).round();
      dmg = applyDamageToTarget(target, rawDmg, attacker: unit, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
      target.burnDuration = max(target.burnDuration, 60);
      appliedBleed = 2;
      target.bleedStacks += appliedBleed;
      final allies = friendlySquad.where((u) => u.isAlive).toList()
        ..sort((a, b) => (a.hp / max(1, a.maxHp)).compareTo(b.hp / max(1, b.maxHp)));
      final lowestAlly = allies.firstOrNull;
      final int siphonHeal = (45 * (unit.isPlayer ? retinueHealShieldMultiplier : 1.0)).round();
      if (lowestAlly != null) {
        final int before = lowestAlly.hp;
        lowestAlly.hp = min(lowestAlly.maxHp, lowestAlly.hp + siphonHeal);
        if (unit.isPlayer) _recordUnitHealing(unit.id, lowestAlly.hp - before);
      }
      if (unit.isPlayer) {
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 5, sourceUnitId: unit.id);
        }
        if (focus < maxFocus) focus = min(maxFocus, focus + 1);
      }
      pattern = TargetPattern.piercingColumnSkewer;
      addLog('★ SIGNATURE SKILL: ${unit.name} unleashes $skillName on ${target.name} for $dmg DMG (+2 Bleed, healed ${lowestAlly?.name ?? unit.name} +$siphonHeal HP, +5 Cinders)!');
    } else {
      final rawDmg = (unit.effectiveAttack * 1.45).round();
      final bool isPhysicalHit = unit.archetype != UnitArchetype.backlineCaster;
      dmg = applyDamageToTarget(
        target,
        rawDmg,
        attacker: unit,
        trajectory: isPhysicalHit ? AttackTrajectory.directPhysical : AttackTrajectory.lobbedMagic,
        isPhysical: isPhysicalHit,
      );
      for (final neighbor in opposingSquad.where((u) => u.isAlive && u.id != target.id).take(1)) {
        final splash = applyDamageToTarget(
          neighbor,
          (rawDmg * 0.5).round(),
          attacker: unit,
          trajectory: isPhysicalHit ? AttackTrajectory.directPhysical : AttackTrajectory.lobbedMagic,
          isPhysical: isPhysicalHit,
        );
        secondaryHits[neighbor.id] = splash;
      }
      addLog('★ SIGNATURE SKILL: ${unit.name} unleashes $skillName on ${target.name} for $dmg DMG!');
    }

    // Signature Skills accelerate Ultimate Gauge by +25%
    unit.ultimateGauge = min(100, unit.ultimateGauge + 25);
    unit.signatureCooldown = 3; // Reset to 3 basic actions until next Signature Skill
    if (unit.isPlayer && !unit.isAshSculptor && skillTreeState.isCrucibleSymbiosisActive) {
      final sc = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
      if (sc != null) {
        _grantSculptorCinders(sc, 3, sourceUnitId: unit.id);
        addLog('⚡ [CRUCIBLE SYMBIOSIS] ${unit.name} strike channels +3 Cinders to the Sculptor (-> ${sc.crucibleCinders}/100)!');
      }
    }
    unit.actionCycleCount++;

    final graftProc = _applyGraftedTraitProc(unit, target, dmg);
    _applyStatusSynergies(
      unit,
      target,
      dmg,
      isPhysical: unit.archetype != UnitArchetype.backlineCaster,
      isHolyOrMagic: unit.archetype == UnitArchetype.backlineCaster || unit.name.toLowerCase().contains('malakor') || unit.name.toLowerCase().contains('valeria'),
    );
    lastBannerMessage = '★ SIGNATURE SKILL: ${unit.name.toUpperCase()} — ${skillName.toUpperCase()} ($dmg DMG)!';

    dispatchAction(SpatialActionEvent(
      id: 'sig_${currentTick}_${unit.id}',
      attackerId: unit.id,
      attackerName: unit.name,
      skillName: '★ $skillName',
      targetId: target.id,
      targetName: target.name,
      damage: dmg,
      bleedStacks: appliedBleed,
      isCrit: true,
      isPlayerAttacker: unit.isPlayer,
      pattern: pattern,
      secondaryTargetHits: secondaryHits,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      isSignatureSkill: true,
      isHolyOrMagic: unit.archetype == UnitArchetype.backlineCaster || unit.name.toLowerCase().contains('malakor') || unit.name.toLowerCase().contains('valeria'),
      graftedTraitProc: graftProc,
    ));
  }

  /// Adaptive Posture System: Resolves action for Reach / Midline Strikers (Skirmishers, Assassins, Marksmen)
  void _executeReachMidlineAction(CombatUnitState unit, {CombatUnitState? explicitTarget, String actionType = 'auto'}) {
    if (unit.occupiedNodes.isEmpty) return;
    final sbCol = unit.occupiedNodes.first.column;
    final opposingSquad = unit.isPlayer ? enemyUnits : playerUnits;
    final validExplicit = (explicitTarget != null && explicitTarget.isAlive) ? explicitTarget : null;
    final target = validExplicit ??
        _resolveColumnTarget(unitCol: sbCol, targetingPlayers: !unit.isPlayer) ??
        opposingSquad.where((u) => u.isAlive).firstOrNull;

    if (target != null) {
      final bool shouldSignature = actionType == 'signature' || (actionType == 'auto' && unit.isSignatureReady);
      if (shouldSignature) {
        _executeSignatureSkill(unit, target);
        return;
      }

      unit.actionCycleCount++;
      unit.signatureCooldown = max(0, unit.signatureCooldown - 1);
      unit.ultimateCooldown = max(0, unit.ultimateCooldown - 1);
      unit.ultimateCooldown = max(0, unit.ultimateCooldown - 1);

      // Archetype Precision & Stalker's Edge check (row-independent for player companions!)
      final bool isMarksman = unit.templateId.contains('arbalest') ||
          unit.templateId.contains('marksman') ||
          unit.name.toLowerCase().contains('arbalest') ||
          unit.name.toLowerCase().contains('marksman');
      final bool stalkerCritProc = unit.isPlayer && isStalkerKeenEdgeActive && (Random().nextDouble() < 0.15);
      if (stalkerCritProc) {
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 4, sourceUnitId: unit.id);
        }
      }
      final bool isPrecisionCrit = target.bleedStacks > 0 || stalkerCritProc;
      final int baseDmg = isPrecisionCrit ? (unit.effectiveAttack * 1.35).round() : unit.effectiveAttack;
      final dmg = applyDamageToTarget(
        target,
        baseDmg,
        attacker: unit,
        trajectory: AttackTrajectory.directPhysical,
        isPhysical: true,
      );

      final int appliedBleed = isMarksman ? 1 : (isPrecisionCrit ? 3 : 2);
      target.bleedStacks += appliedBleed;

      // Ultimate charge: +15% per basic action
      unit.ultimateGauge = min(100, unit.ultimateGauge + 15);

      String skillName;
      if (unit.id == 'sanguine_blade') {
        skillName = isPrecisionCrit ? 'Crimson Evisceration' : 'Flensing Thrust';
      } else if (isMarksman) {
        skillName = 'Armor-Piercing Bolt';
      } else if (unit.templateId == 'grave_duelist' || unit.name.toLowerCase().contains('duelist')) {
        skillName = isPrecisionCrit ? 'Riposte Evisceration' : 'Flensing Twin-Thrust';
        if (target.bleedStacks > appliedBleed) {
          final bonusDmg = (dmg * 0.30).round();
          applyDamageToTarget(target, bonusDmg, attacker: unit, trajectory: AttackTrajectory.flanking, isPhysical: true);
          unit.currentAp = min(SpatialCombatEngine.tickThreshold, unit.currentAp + 1500);
          addLog('🗡️ GRAVE DUELIST [FLENSING RIPOSTE] exploits bleeding flesh for +$bonusDmg CRIT DMG & +1,500 AP tempo!');
        }
      } else {
        skillName = isPrecisionCrit ? 'Rending Strike' : 'Skirmish Thrust';
      }

      if (isPrecisionCrit) {
        unit.currentAp = min(SpatialCombatEngine.tickThreshold, unit.currentAp + 2000);
        unit.hasStanceBonusReady = false;
        unit.movedSinceLastTurn = false;
        addLog('${unit.name} crits ${target.name} for $dmg DMG with $skillName (+$appliedBleed Bleed)!');
      } else {
        addLog('${unit.name} executes $skillName on ${target.name} for $dmg DMG & $appliedBleed BLEED stacks.');
      }

      if (unit.isPlayer && !unit.isAshSculptor && skillTreeState.isCrucibleSymbiosisActive) {
        final sc = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sc != null) {
          _grantSculptorCinders(sc, 3, sourceUnitId: unit.id);
          addLog('⚡ [CRUCIBLE SYMBIOSIS] ${unit.name} strike channels +3 Cinders to the Sculptor (-> ${sc.crucibleCinders}/100)!');
        }
      }
      final graftProc = _applyGraftedTraitProc(unit, target, dmg);
      _applyStatusSynergies(unit, target, dmg, isPhysical: true);

      dispatchAction(SpatialActionEvent(
        id: 'act_${currentTick}_${unit.id}',
        attackerId: unit.id,
        attackerName: unit.name,
        skillName: skillName,
        targetId: target.id,
        targetName: target.name,
        damage: dmg,
        bleedStacks: appliedBleed,
        isCrit: isPrecisionCrit,
        isPlayerAttacker: unit.isPlayer,
        pattern: isMarksman ? TargetPattern.piercingColumnSkewer : TargetPattern.reachMidToFront,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        graftedTraitProc: graftProc,
      ));
    }
  }

  /// Adaptive Posture System: Resolves action based on Vanguard's current physical row depth
    /// Crucible Commander System: Ash Sculptor Commander Tactical Actions
  void _executeAshSculptorTurn(CombatUnitState sculptor, {CombatUnitState? explicitTarget, String actionType = 'auto'}) {
    final opposingSquad = enemyUnits;
    final validTarget = (explicitTarget != null && explicitTarget.isAlive)
        ? explicitTarget
        : _resolveColumnTarget(unitCol: sculptor.occupiedNodes.firstOrNull?.column ?? 1, targetingPlayers: false) ??
            opposingSquad.where((u) => u.isAlive).firstOrNull;

    if (validTarget == null) return;
    final activeGen = commandService?.activeGeneralType ?? GeneralType.malakor;

    // Crucible Commander Cooldown Validation & Trigger
    final matchedSkill = skillTreeState.findSkillForAction(actionType);
    if (matchedSkill != null) {
      final cdRemaining = skillTreeState.getCooldownRemaining(matchedSkill.id);
      if (cdRemaining > 0) {
        addLog('⏳ ${matchedSkill.name.toUpperCase()} is on COOLDOWN (${cdRemaining.toStringAsFixed(1)}s remaining)!');
        return;
      }
      skillTreeState.startCooldown(matchedSkill.id, matchedSkill.effectiveCooldownSeconds);
    }

    // Minion Retinue Passive: Stalker Keen Edge (+15% Crit chance, +4 Cinders on Crit)
    if (isStalkerKeenEdgeActive && (Random().nextDouble() < 0.15)) {
      _grantSculptorCinders(sculptor, 4);
      addLog('🗡️ [STALKER KEEN EDGE] The Ash Sculptor crits and channels +4 bonus Cinders -> ${sculptor.crucibleCinders}/100!');
    }

    // Sanctified 4-Piece Set Bonus: Every skill mends lowest-HP living ally for 5% Max HP
    if (sculptor.bonusHealShieldPotency >= 0.50) {
      final livingAllies = playerUnits.where((u) => u.isAlive).toList()
        ..sort((a, b) => (a.hp / max(1, a.maxHp)).compareTo(b.hp / max(1, b.maxHp)));
      final lowest = livingAllies.firstOrNull;
      if (lowest != null) {
        final int mendAmt = max(10, (lowest.maxHp * 0.05 * retinueHealShieldMultiplier).round());
        final int before = lowest.hp;
        lowest.hp = min(lowest.maxHp, lowest.hp + mendAmt);
        _recordUnitHealing(sculptor.id, lowest.hp - before);
        addLog('💚 [SANCTIFIED 4-PC] ${lowest.name} mended for +${lowest.hp - before} HP!');
      }
    }

    if (actionType == 'forge_cleave' || actionType == 'cleave' || actionType == 'cold_iron_slam' || actionType == 'siphon_rend' || actionType == 'corrosive_touch' || actionType == 'vitae_mending' || actionType == 'mending_ash' || actionType == 'calamity_sweep') {
      // --- SKILL 1: 0 CINDERS (BUILDER / CINDER GENERATOR - ALWAYS AVAILABLE) ---
      final skillNode = skillTreeState.allSkills.values.firstWhere(
        (s) => s.actionType == actionType,
        orElse: () => skillTreeState.allSkills['ash_cleave']!,
      );
      final int baseCinderGain = skillNode.rank >= 3 ? 11 : (skillNode.rank == 2 ? 9 : 7);
      final int cinderGain = baseCinderGain + sculptor.bonusCinderPerAttack;
      _grantSculptorCinders(sculptor, cinderGain);
      final double mult = skillNode.effectiveMultiplier;

      if (actionType == 'cold_iron_slam' || (actionType == 'basic' && activeGen == GeneralType.valeria)) {
        // Cold Iron Slam: 130% ATK, reduces armor, staggers AP, +18 Aegis Shield, generates cinders
        final rawDmg = (sculptor.effectiveAttack * mult).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        final int shred = skillNode.rank >= 3 ? 50 : (skillNode.rank == 2 ? 35 : 20);
        final int staggerAp = skillNode.rank >= 3 ? 3500 : (skillNode.rank == 2 ? 2500 : 1500);
        validTarget.armor = max(0, validTarget.armor - shred);
        validTarget.currentAp = max(0, validTarget.currentAp - staggerAp);
        sculptor.aegisShield += 18;
        sculptor.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(sculptor.id, 18);
        addLog('IRON SCULPTOR: Cold Iron Slam shatters ${validTarget.name} for $dmg DMG (+18 Aegis, +$cinderGain Cinders -> ${sculptor.crucibleCinders}/100, -$shred Armor, -$staggerAp AP)!');
        dispatchAction(SpatialActionEvent(
          id: 'slam_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Cold Iron Slam',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isHeal: false,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'siphon_rend' || (actionType == 'basic' && activeGen == GeneralType.vladislav)) {
        // Siphon Rend: 135% ATK, drains DMG as HP, generates cinders
        final rawDmg = (sculptor.effectiveAttack * mult).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        final double leechPct = skillNode.rank >= 3 ? 0.26 : (skillNode.rank == 2 ? 0.22 : 0.18);
        final leechHp = (dmg * leechPct).round();
        final int beforeHp = sculptor.hp;
        sculptor.hp = min(sculptor.maxHp, sculptor.hp + leechHp);
        _recordUnitHealing(sculptor.id, sculptor.hp - beforeHp);
        addLog('SANGUINE SCULPTOR: Siphon Rend strikes ${validTarget.name} for $dmg DMG (+$cinderGain Cinders -> ${sculptor.crucibleCinders}/100, leeched +$leechHp HP)!');
        dispatchAction(SpatialActionEvent(
          id: 'siphon_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Siphon Rend',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isHeal: false,
          healAmount: leechHp,
          healTargetId: sculptor.id,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'corrosive_touch' || (actionType == 'basic' && activeGen == GeneralType.morrigan)) {
        // Corrosive Touch: 130% ATK, Poison stacks, -AP stagger, generates cinders
        final rawDmg = (sculptor.effectiveAttack * mult).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        final int poisonGain = skillNode.rank >= 3 ? 4 : (skillNode.rank == 2 ? 3 : 2);
        final int staggerAp = skillNode.rank >= 3 ? 3000 : (skillNode.rank == 2 ? 2000 : 1000);
        validTarget.poisonStacks += poisonGain;
        validTarget.currentAp = max(0, validTarget.currentAp - staggerAp);
        addLog('MIRE SCULPTOR: Corrosive Touch infects ${validTarget.name} for $dmg DMG (+$cinderGain Cinders -> ${sculptor.crucibleCinders}/100, +$poisonGain Poison, -$staggerAp AP)!');
        dispatchAction(SpatialActionEvent(
          id: 'corrosive_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Corrosive Touch',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'vitae_mending' || actionType == 'mending_ash') {
        final rawDmg = (sculptor.effectiveAttack * 1.10).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        final livingAllies = playerUnits.where((u) => u.isAlive).toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        final lowest = livingAllies.firstOrNull;
        int mendingHealAmt = 0;
        if (lowest != null) {
          mendingHealAmt = 60 + (sculptor.effectiveAttack * 0.20).round();
          final int beforeHp = lowest.hp;
          lowest.hp = min(lowest.maxHp, lowest.hp + mendingHealAmt);
          _recordUnitHealing(sculptor.id, lowest.hp - beforeHp);
          addLog('VITAE SCULPTOR: Mending Ash strikes ${validTarget.name} for $dmg DMG & mends ${lowest.name} for +$mendingHealAmt HP (+$cinderGain Cinders -> ${sculptor.crucibleCinders}/100)!');
        }
        dispatchAction(SpatialActionEvent(
          id: 'mending_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Mending Ash',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isHeal: false,
          healAmount: mendingHealAmt,
          healTargetId: lowest?.id ?? sculptor.id,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        // Forge Cleave (Default Ash): 140% ATK + Bleed stacks + mild 2% Max HP sustain, generates cinders
        final rawDmg = (sculptor.effectiveAttack * mult).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        final int bleedGain = skillNode.rank >= 3 ? 3 : (skillNode.rank == 2 ? 2 : 1);
        validTarget.bleedStacks += bleedGain;
        final int selfHeal = max(1, (sculptor.maxHp * 0.02).round());
        final int beforeHp = sculptor.hp;
        sculptor.hp = min(sculptor.maxHp, sculptor.hp + selfHeal);
        _recordUnitHealing(sculptor.id, sculptor.hp - beforeHp);
        addLog('ASH SCULPTOR: Forge Cleave strikes ${validTarget.name} for $dmg DMG (+$selfHeal HP, +$cinderGain Cinders -> ${sculptor.crucibleCinders}/100, +$bleedGain Bleed)!');
        dispatchAction(SpatialActionEvent(
          id: 'cleave_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Forge Cleave',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          bleedStacks: bleedGain,
          isHeal: false,
          healAmount: selfHeal,
          healTargetId: sculptor.id,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }

    } else if (actionType == 'sundering_brand' || actionType == 'sundering_judgment' || actionType == 'crimson_brand' || actionType == 'miasmic_brand' || (actionType == 'signature' && sculptor.isSunderingBrandReady)) {
      // --- SKILL 2: 30 CINDERS ---
      if (sculptor.crucibleCinders < 30) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 30);

      if (actionType == 'sundering_judgment' || (actionType == 'signature' && activeGen == GeneralType.valeria)) {
        // Sundering Judgment: 180% Holy DMG, shreds 30% Armor, 3s Vulnerable
        final rawDmg = (sculptor.effectiveAttack * 1.80).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        validTarget.armor = (validTarget.armor * 0.70).round();
        validTarget.vulnerableDuration = max(validTarget.vulnerableDuration, 90);
        addLog('IRON SCULPTOR: Sundering Judgment smites ${validTarget.name} for $dmg DMG (-30% Armor, 3s Vulnerable)!');
        dispatchAction(SpatialActionEvent(
          id: 'judgment_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Sundering Judgment',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'crimson_brand' || (actionType == 'signature' && activeGen == GeneralType.vladislav)) {
        // Crimson Brand: 165% ATK, 3 Bleeds, detonates active bleeds for 2x
        final rawDmg = (sculptor.effectiveAttack * 1.65).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        final priorBleeds = validTarget.bleedStacks;
        validTarget.bleedStacks += 3;
        int bleedDetonationDmg = 0;
        if (priorBleeds > 0) {
          bleedDetonationDmg = applyDamageToTarget(
            validTarget,
            priorBleeds * 25,
            attacker: sculptor,
            trajectory: AttackTrajectory.lobbedMagic,
            ignoreArmor: true,
            isPhysical: false,
          );
        }
        addLog('SANGUINE SCULPTOR: Crimson Brand carves ${validTarget.name} for $dmg DMG (+3 Bleeds, detonate: +$bleedDetonationDmg)!');
        dispatchAction(SpatialActionEvent(
          id: 'crimson_brand_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Crimson Brand',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg + bleedDetonationDmg,
          bleedStacks: 3,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'miasmic_brand' || (actionType == 'signature' && activeGen == GeneralType.morrigan)) {
        // Miasmic Brand: AoE Column Contagion hitting all foes in target column + Poison & Vulnerable
        final brandNode = skillTreeState.allSkills['mire_brand'];
        final double mult = brandNode?.effectiveMultiplier ?? 1.60;
        final int rank = brandNode?.rank ?? 1;
        final rawDmg = (sculptor.effectiveAttack * mult).round();
        final targetCol = validTarget.occupiedNodes.firstOrNull?.column ?? 0;
        final colEnemies = opposingSquad.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.column == targetCol)).toList();
        final targets = colEnemies.isNotEmpty ? colEnemies : [validTarget];
        final primaryEnemy = targets.contains(validTarget) ? validTarget : targets.first;
        int primaryDmg = 0;
        final Map<String, int> secHits = {};
        final int bonusStacks = skillTreeState.isPlagueContagionActive ? 1 : 0;
        for (final enemy in targets) {
          final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
          enemy.poisonStacks += (rank >= 2 ? 5 : 3) + bonusStacks;
          enemy.bleedStacks += bonusStacks;
          enemy.vulnerableDuration = max(enemy.vulnerableDuration, 90);
          if (rank >= 3) {
            enemy.armor = (enemy.armor * 0.75).round();
          }
          if (enemy.id == primaryEnemy.id) {
            primaryDmg = d;
          } else {
            secHits[enemy.id] = d;
          }
        }
        if (skillTreeState.isPlagueContagionActive && targets.length >= 2) {
          _grantSculptorCinders(sculptor, 15);
          final int beforeHp = sculptor.hp;
          sculptor.hp = min(sculptor.maxHp, sculptor.hp + (sculptor.maxHp * 0.08).round());
          _recordUnitHealing(sculptor.id, sculptor.hp - beforeHp);
        }
        addLog('MIASMA SCULPTOR: Miasmic Brand plagues Column ${targetCol + 1} (${targets.length} foes hit)! ');
        dispatchAction(SpatialActionEvent(
          id: 'miasmic_brand_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Miasmic Brand',
          targetId: primaryEnemy.id,
          targetName: 'Column ${targetCol + 1}',
          damage: primaryDmg,
          secondaryTargetHits: secHits,
          isHolyOrMagic: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.piercingColumnSkewer,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        // Sundering Brand (Default Ash): 175% ATK, shatters 50% Armor, triggers Crypt Stalker Ambush
        final rawDmg = (sculptor.effectiveAttack * 1.75).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
        validTarget.armor = (validTarget.armor * 0.50).round();
        validTarget.vulnerableDuration = max(validTarget.vulnerableDuration, 60);
        addLog('ASH SCULPTOR: Sundering Brand scorches ${validTarget.name} for $dmg DMG & shatters 50% Armor!');
        dispatchAction(SpatialActionEvent(
          id: 'brand_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Sundering Brand',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
        _triggerCryptStalkerAmbush(validTarget);
      }

    } else if (actionType == 'obsidian_bastion' || actionType == 'iron_bulwark' || actionType == 'vein_tether' || actionType == 'bone_ward') {
      // --- SKILL 3: 25 CINDERS ---
      if (sculptor.crucibleCinders < 25) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 25);

      if (actionType == 'iron_bulwark') {
        // Iron Bulwark: +35 Armor & cleanses debuffs across squad
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.armor += 35;
          ally.burnDuration = 0;
          ally.poisonStacks = 0;
          ally.bleedStacks = 0;
          ally.vulnerableDuration = 0;
        }
        addLog('IRON SCULPTOR: Iron Bulwark reinforces retinue with +35 Armor and cleanses debuffs!');
        dispatchAction(SpatialActionEvent(
          id: 'bulwark_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Iron Bulwark',
          targetId: sculptor.id,
          targetName: 'Squad Bulwark',
          damage: 0,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (actionType == 'vein_tether') {
        // Vein Tether: 4s Haste & +25 Aegis to all living allies
        final int shieldNow = DateTime.now().millisecondsSinceEpoch;
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.aegisShield += 25;
          ally.shieldAppliedMs = shieldNow;
          ally.currentAp = min(10000, ally.currentAp + 2500);
          _recordUnitShielding(sculptor.id, 25);
        }
        addLog('SANGUINE SCULPTOR: Vein Tether hastens retinue (+2,500 AP, +25 Aegis)!');
        dispatchAction(SpatialActionEvent(
          id: 'vein_tether_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Vein Tether',
          targetId: sculptor.id,
          targetName: 'Squad Tether',
          damage: 0,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: shieldNow,
        ));
      } else if (actionType == 'bone_ward') {
        // Bone Ward: 30% max HP ossuary shields to all living allies
        final shieldAmt = (sculptor.maxHp * 0.30).round();
        final int shieldNow = DateTime.now().millisecondsSinceEpoch;
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.aegisShield += shieldAmt;
          ally.shieldAppliedMs = shieldNow;
          _recordUnitShielding(sculptor.id, shieldAmt);
        }
        addLog('MIRE SCULPTOR: Bone Ward enchants retinue with +$shieldAmt Ossuary Shields!');
        dispatchAction(SpatialActionEvent(
          id: 'bone_ward_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Bone Ward',
          targetId: sculptor.id,
          targetName: 'Squad Ossuary',
          damage: 0,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: shieldNow,
        ));
      } else {
        // Obsidian Bastion (Default Ash): 25% max HP Aegis to Sculptor, 65% to retinue
        final shieldAmt = (sculptor.maxHp * 0.25).round();
        final int shieldNow = DateTime.now().millisecondsSinceEpoch;
        sculptor.aegisShield += shieldAmt;
        sculptor.shieldAppliedMs = shieldNow;
        _recordUnitShielding(sculptor.id, shieldAmt);
        for (final ally in playerUnits.where((u) => u.isAlive && u.id != sculptor.id)) {
          final int allyShield = (shieldAmt * 0.65).round();
          ally.aegisShield += allyShield;
          ally.shieldAppliedMs = shieldNow;
          _recordUnitShielding(sculptor.id, allyShield);
        }
        addLog('ASH SCULPTOR: Obsidian Bastion projects +$shieldAmt Aegis barrier across the commander retinue!');
        dispatchAction(SpatialActionEvent(
          id: 'bastion_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Obsidian Bastion',
          targetId: sculptor.id,
          targetName: 'Squad Aegis',
          damage: 0,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: shieldNow,
        ));
      }

    
    } else if (actionType == 'vitae_bloom') {
      if (sculptor.crucibleCinders < 25) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 25);
      _triggerFontOfRebirth(25);
      for (final ally in playerUnits.where((u) => u.isAlive)) {
        final healAmt = max(60, (ally.maxHp * 0.35 + 140).round());
        final int beforeHp = ally.hp;
        ally.hp = min(ally.maxHp, ally.hp + healAmt);
        _recordUnitHealing(sculptor.id, ally.hp - beforeHp);
        ally.bleedStacks = 0;
        ally.burnDuration = 0;
        ally.poisonStacks = 0;
        ally.vulnerableDuration = 0;
      }
      addLog('VITAE SCULPTOR: Sanctified Bloom radiates life-giving ash! Squad healed for 35% Max HP & all debuffs cleansed!');
      dispatchAction(SpatialActionEvent(
        id: 'bloom_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Sanctified Bloom',
        targetId: sculptor.id,
        targetName: 'Squad Restoration',
        damage: 0,
        isHeal: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'vitae_conduit') {
      if (sculptor.crucibleCinders < 40) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 40);
      _triggerFontOfRebirth(40);
      final rawDmg = (sculptor.effectiveAttack * 2.20).round();
      final dmg = validTarget.takeDamage(rawDmg, isPhysical: false);
      final livingSquad = playerUnits.where((u) => u.isAlive).toList();
      final healPerAlly = max(20, (dmg / max(1, livingSquad.length)).round());
      for (final ally in livingSquad) {
        final int beforeHp = ally.hp;
        ally.hp = min(ally.maxHp, ally.hp + healPerAlly);
        _recordUnitHealing(sculptor.id, ally.hp - beforeHp);
        ally.hasteDuration = max(ally.hasteDuration, 120);
      }
      addLog('VITAE SCULPTOR: Soul Transfusion siphons $dmg HP from ${validTarget.name} into retinue (+$healPerAlly HP/ally & 4s Regeneration)!');
      dispatchAction(SpatialActionEvent(
        id: 'conduit_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Soul Transfusion',
        targetId: validTarget.id,
        targetName: validTarget.name,
        damage: dmg,
        isHeal: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'vitae_aegis') {
      if (sculptor.crucibleCinders < 50) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 50);
      _triggerFontOfRebirth(50);
      final deadAlly = playerUnits.where((u) => !u.isAlive).firstOrNull;
      if (deadAlly != null) {
        final int revivedHp = (deadAlly.maxHp * 0.40).round();
        deadAlly.hp = revivedHp;
        deadAlly.isPetrifiedPlinth = false;
        deadAlly.isShattered = false;
        deadAlly.plinthDurability = 3;
        deadAlly.aegisShield = 40;
        deadAlly.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        deadAlly.currentAp = 5000;
        _recordUnitHealing(sculptor.id, revivedHp);
        _recordUnitShielding(sculptor.id, 40);
        addLog('✨ VITAE SCULPTOR: Grace of the Martyr REVIVES ${deadAlly.name} with 40% HP & 40 Aegis Barrier!');
      } else {
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.aegisShield += 80;
          ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitShielding(sculptor.id, 80);
        }
        addLog('VITAE SCULPTOR: Grace of the Martyr bestows +80 Aegis Barrier & -30% PRR to squad!');
      }
      dispatchAction(SpatialActionEvent(
        id: 'grace_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Grace of the Martyr',
        targetId: sculptor.id,
        targetName: 'Squad Grace',
        damage: 0,
        isHeal: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'miasma_plague_nova') {
      // --- MIASMA TIER 1 AOE: 30 CINDERS (VITAE PLAGUE NOVA) ---
      if (sculptor.crucibleCinders < 30) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 30);
      final novaNode = skillTreeState.allSkills['miasma_plague_nova'];
      final double mult = novaNode?.effectiveMultiplier ?? 1.55;
      final int rank = novaNode?.rank ?? 1;
      final int baseStacks = rank >= 3 ? 4 : (rank == 2 ? 3 : 2);
      final int bonusStacks = skillTreeState.isPlagueContagionActive ? 1 : 0;
      final rawDmg = (sculptor.effectiveAttack * mult).round();

      final livingEnemies = opposingSquad.where((u) => u.isAlive).toList();
      final primaryEnemy = livingEnemies.contains(validTarget) ? validTarget : livingEnemies.first;
      int primaryDmg = 0;
      final Map<String, int> secHits = {};
      for (final enemy in livingEnemies) {
        final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        enemy.bleedStacks += baseStacks + bonusStacks;
        enemy.poisonStacks += baseStacks + bonusStacks;
        if (rank >= 3) {
          enemy.vulnerableDuration = max(enemy.vulnerableDuration, 90);
        }
        if (enemy.id == primaryEnemy.id) {
          primaryDmg = d;
        } else {
          secHits[enemy.id] = d;
        }
      }
      if (skillTreeState.isPlagueContagionActive && livingEnemies.length >= 2) {
        _grantSculptorCinders(sculptor, 15);
        final int beforeHp = sculptor.hp;
        sculptor.hp = min(sculptor.maxHp, sculptor.hp + (sculptor.maxHp * 0.08).round());
        _recordUnitHealing(sculptor.id, sculptor.hp - beforeHp);
      }
      final int totalDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
      addLog('BLOOD ALCHEMIST: Vitae Plague Nova engulfs ${livingEnemies.length} foes for $totalDmg DMG (+${baseStacks + bonusStacks} Bleed & Poison)!');
      dispatchAction(SpatialActionEvent(
        id: 'plague_nova_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Vitae Plague Nova',
        targetId: primaryEnemy.id,
        targetName: 'All Enemies',
        damage: primaryDmg,
        secondaryTargetHits: secHits,
        bleedStacks: baseStacks + bonusStacks,
        isHolyOrMagic: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.horizontalRowScythe,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'sanguine_lance') {
      // --- SANGUINE TIER 3: 40 CINDERS (EXSANGUINATING LANCE) ---
      if (sculptor.crucibleCinders < 40) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 40);
      final lanceNode = skillTreeState.allSkills['sanguine_lance'];
      final double mult = lanceNode?.effectiveMultiplier ?? 2.25;
      final int rank = lanceNode?.rank ?? 1;
      final double armorPen = rank >= 3 ? 0.75 : (rank == 2 ? 0.55 : 0.40);
      final double leechRatio = rank >= 2 ? 0.65 : 0.50;
      final int bleedAdd = rank >= 3 ? 5 : (rank == 2 ? 4 : 3);

      final rawDmg = (sculptor.effectiveAttack * mult).round();
      final double prevPen = sculptor.armorPenetrationBonus;
      sculptor.armorPenetrationBonus = (prevPen + armorPen).clamp(0.0, 1.0);
      final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, isPhysical: true);
      sculptor.armorPenetrationBonus = prevPen;
      validTarget.bleedStacks += bleedAdd;
      final int healAmt = max(25, (dmg * leechRatio).round());
      final int selfBefore = sculptor.hp;
      sculptor.hp = min(sculptor.maxHp, sculptor.hp + healAmt);
      _recordUnitHealing(sculptor.id, sculptor.hp - selfBefore);
      final woundedAllies = playerUnits.where((u) => u.isAlive && !u.isAshSculptor).toList()
        ..sort((a, b) => (a.hp / max(1, a.maxHp)).compareTo(b.hp / max(1, b.maxHp)));
      if (woundedAllies.isNotEmpty) {
        final int allyBefore = woundedAllies.first.hp;
        woundedAllies.first.hp = min(woundedAllies.first.maxHp, woundedAllies.first.hp + healAmt);
        _recordUnitHealing(sculptor.id, woundedAllies.first.hp - allyBefore);
      }
      addLog('SANGUINE SCULPTOR: Exsanguinating Lance impales ${validTarget.name} for $dmg DMG (+$bleedAdd Bleeds, +$healAmt HP leeched)!');
      dispatchAction(SpatialActionEvent(
        id: 'sanguine_lance_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Exsanguinating Lance',
        targetId: validTarget.id,
        targetName: validTarget.name,
        damage: dmg,
        bleedStacks: bleedAdd,
        isHeal: true,
        healAmount: healAmt,
        healTargetId: sculptor.id,
        isPlayerAttacker: true,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'calamity_nova') {
      if (sculptor.crucibleCinders < 30) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 30);
      _triggerFontOfRebirth(30);
      final rawDmg = (sculptor.effectiveAttack * 1.75).round();
      final livingEnemies = opposingSquad.where((u) => u.isAlive).toList();
      final primaryEnemy = livingEnemies.contains(validTarget) ? validTarget : livingEnemies.first;
      int primaryDmg = 0;
      final Map<String, int> secHits = {};
      int enemiesHit = 0;
      for (final enemy in livingEnemies) {
        final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        enemy.vulnerableDuration = max(enemy.vulnerableDuration, 90);
        enemy.currentAp = max(0, enemy.currentAp - 1500);
        if (enemy.id == primaryEnemy.id) {
          primaryDmg = d;
        } else {
          secHits[enemy.id] = d;
        }
        enemiesHit++;
      }
      _checkSeismicCataclysm(enemiesHit);
      final int totalDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
      addLog('CALAMITY SCULPTOR: Sunburst Nova engulfs all 9 enemy tiles for $totalDmg DMG (3s Blind, -1,500 AP stagger)!');
      dispatchAction(SpatialActionEvent(
        id: 'nova_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Sunburst Nova',
        targetId: primaryEnemy.id,
        targetName: 'All 9 Enemy Tiles',
        damage: primaryDmg,
        secondaryTargetHits: secHits,
        isHolyOrMagic: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.stAshlarCross,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'rampart_shockwave') {
      // --- WARDEN T2 AOE: 25 CINDERS (RAMPART SHOCKWAVE) ---
      if (sculptor.crucibleCinders < 25) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 25);

      final shockNode = skillTreeState.allSkills['iron_shockwave'];
      final double mult = shockNode?.effectiveMultiplier ?? 1.55;
      final int rank = shockNode?.rank ?? 1;
      final int shred = rank >= 3 ? 45 : (rank == 2 ? 35 : 25);
      final int shieldGain = rank >= 3 ? 45 : (rank == 2 ? 35 : 25);
      final rawDmg = (sculptor.effectiveAttack * mult).round();

      final frontTargets = rank >= 3
          ? opposingSquad.where((u) => u.isAlive).toList()
          : opposingSquad.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0)).toList();
      final targets = frontTargets.isNotEmpty
          ? frontTargets
          : opposingSquad.where((u) => u.isAlive).toList();
      if (targets.isEmpty) return;

      final primaryEnemy = targets.contains(validTarget) ? validTarget : targets.first;
      int primaryDmg = 0;
      final Map<String, int> secHits = {};
      for (final enemy in targets) {
        final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, isPhysical: true);
        enemy.armor = max(0, enemy.armor - shred);
        if (enemy.id == primaryEnemy.id) {
          primaryDmg = d;
        } else {
          secHits[enemy.id] = d;
        }
      }
      sculptor.aegisShield += shieldGain;
      sculptor.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      _recordUnitShielding(sculptor.id, shieldGain);

      final int totalDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
      addLog('IRON SCULPTOR: Rampart Shockwave batters ${targets.length} foes for $totalDmg DMG (-$shred Armor, +$shieldGain Aegis)!');
      dispatchAction(SpatialActionEvent(
        id: 'shockwave_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Rampart Shockwave',
        targetId: primaryEnemy.id,
        targetName: rank >= 3 ? 'All Enemies' : 'Frontline Enemies',
        damage: primaryDmg,
        secondaryTargetHits: secHits,
        isPlayerAttacker: true,
        pattern: TargetPattern.horizontalRowScythe,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'fire_barrage') {
      // --- SKILL 2/AOE MAGE: 35 CINDERS (CINDER FIRE BARRAGE) ---
      if (sculptor.crucibleCinders < 35) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 35);

      final barrageNode = skillTreeState.allSkills['calamity_fire_barrage'];
      final double mult = barrageNode?.effectiveMultiplier ?? 1.55;
      final int rank = barrageNode?.rank ?? 1;
      final int burnTicks = 90 + (rank - 1) * 30;
      final double armorMelt = rank >= 3 ? 0.75 : (rank == 2 ? 0.85 : 1.0);
      final rawDmg = (sculptor.effectiveAttack * mult).round();

      final livingEnemies = opposingSquad.where((u) => u.isAlive).toList();
      final primaryEnemy = livingEnemies.contains(validTarget) ? validTarget : livingEnemies.first;
      int primaryDmg = 0;
      final Map<String, int> secHits = {};

      for (final enemy in livingEnemies) {
        final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        enemy.burnDuration = max(enemy.burnDuration, burnTicks);
        if (armorMelt < 1.0) {
          enemy.armor = (enemy.armor * armorMelt).round();
        }
        if (enemy.id == primaryEnemy.id) {
          primaryDmg = d;
        } else {
          secHits[enemy.id] = d;
        }
      }

      addLog('ASH SCULPTOR: Cinder Fire Barrage rains meteors across ${livingEnemies.length} foes (+${(burnTicks / 30.0).toStringAsFixed(1)}s Burn)!');
      dispatchAction(SpatialActionEvent(
        id: 'fire_barrage_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: 'Cinder Fire Barrage',
        targetId: primaryEnemy.id,
        targetName: 'All Enemies',
        damage: primaryDmg,
        isHolyOrMagic: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.horizontalRowScythe,
        secondaryTargetHits: secHits,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else if (actionType == 'ember_whirlwind' || actionType == 'dawn_retribution' || actionType == 'blood_vortex' || actionType == 'ossuary_catacomb') {
      // --- SKILL 4: 45 CINDERS (HEAVY ASSAULT / DEVASTATION) ---
      if (sculptor.crucibleCinders < 45) return;
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 45);

      if (actionType == 'ember_whirlwind') {
        // Ember Whirlwind: 210% AoE Cleave across frontline + 2 Burns + shreds 25 Armor
        final rawDmg = (sculptor.effectiveAttack * 2.10).round();
        final frontTargets = opposingSquad.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0)).toList();
        final targets = frontTargets.isNotEmpty ? frontTargets : [validTarget];
        final primaryEnemy = targets.contains(validTarget) ? validTarget : targets.first;
        int primaryDmg = 0;
        final Map<String, int> secHits = {};
        for (final enemy in targets) {
          final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, isPhysical: true);
          enemy.burnDuration = max(enemy.burnDuration, 90);
          enemy.armor = max(0, enemy.armor - 25);
          if (enemy.id == primaryEnemy.id) {
            primaryDmg = d;
          } else {
            secHits[enemy.id] = d;
          }
        }
        final int totalDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
        addLog('ASH SCULPTOR: Ember Whirlwind tears across front ranks for $totalDmg DMG (+2 Burns, -25 Armor)!');
        dispatchAction(SpatialActionEvent(
          id: 'whirlwind_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Ember Whirlwind',
          targetId: primaryEnemy.id,
          targetName: 'Frontline Enemies',
          damage: primaryDmg,
          secondaryTargetHits: secHits,
          isPlayerAttacker: true,
          pattern: TargetPattern.horizontalRowScythe,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));

      } else if (actionType == 'dawn_retribution') {
        // Dawn Retribution: 220% Holy Strike + 65% AoE shockwave across all enemies + staggers all targets by -2,500 AP
        final rawDmg = (sculptor.effectiveAttack * 2.20).round();
        final splashRaw = (rawDmg * 0.65).round();
        final dmg = applyDamageToTarget(validTarget, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
        final Map<String, int> secHits = {};
        for (final enemy in opposingSquad.where((u) => u.isAlive)) {
          enemy.currentAp = max(0, enemy.currentAp - 2500);
          if (enemy.id != validTarget.id) {
            secHits[enemy.id] = applyDamageToTarget(enemy, splashRaw, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
          }
        }
        if (!sculptor.chiseledTraitIds.contains('iron_thorns')) {
          sculptor.chiseledTraitIds.add('iron_thorns');
        }
        addLog('IRON SCULPTOR: Dawn Retribution smites ${validTarget.name} for $dmg DMG & shockwaves all foes (-2,500 AP)!');
        dispatchAction(SpatialActionEvent(
          id: 'retribution_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Dawn Retribution',
          targetId: validTarget.id,
          targetName: validTarget.name,
          damage: dmg,
          secondaryTargetHits: secHits,
          isHolyOrMagic: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.horizontalRowScythe,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));

      } else if (actionType == 'blood_vortex') {
        // Blood Vortex: 200% AoE Blood Siphon across ALL living foes (+25% vs bleeding) + restores 20% Max HP to squad
        final vortexNode = skillTreeState.allSkills['sanguine_vortex'];
        final double mult = vortexNode?.effectiveMultiplier ?? 2.00;
        final livingEnemies = opposingSquad.where((u) => u.isAlive).toList();
        final primaryEnemy = livingEnemies.contains(validTarget) ? validTarget : livingEnemies.first;
        int primaryDmg = 0;
        final Map<String, int> secHits = {};
        final int bonusStacks = skillTreeState.isPlagueContagionActive ? 1 : 0;
        for (final t in livingEnemies) {
          final double bleedBonus = t.bleedStacks > 0 ? 1.25 : 1.0;
          final rawDmg = (sculptor.effectiveAttack * mult * bleedBonus).round();
          final d = applyDamageToTarget(t, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
          t.bleedStacks += 2 + bonusStacks;
          t.poisonStacks += bonusStacks;
          if (t.id == primaryEnemy.id) {
            primaryDmg = d;
          } else {
            secHits[t.id] = d;
          }
        }
        if (skillTreeState.isPlagueContagionActive && livingEnemies.length >= 2) {
          _grantSculptorCinders(sculptor, 15);
          final int selfBefore = sculptor.hp;
          sculptor.hp = min(sculptor.maxHp, sculptor.hp + (sculptor.maxHp * 0.08).round());
          _recordUnitHealing(sculptor.id, sculptor.hp - selfBefore);
        }
        final int totalLeeched = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
        final double healPct = (vortexNode?.rank ?? 1) >= 2 ? 0.14 : 0.10;
        final squadHeal = (sculptor.maxHp * healPct).round();
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          final int beforeHp = ally.hp;
          ally.hp = min(ally.maxHp, ally.hp + squadHeal);
          _recordUnitHealing(sculptor.id, ally.hp - beforeHp);
        }
        addLog('BLOOD ALCHEMIST: Blood Vortex harvests $totalLeeched AoE DMG across ${livingEnemies.length} foes & heals squad +$squadHeal HP!');
        dispatchAction(SpatialActionEvent(
          id: 'vortex_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Blood Vortex',
          targetId: primaryEnemy.id,
          targetName: 'All Enemies',
          damage: primaryDmg,
          secondaryTargetHits: secHits,
          isHeal: true,
          healAmount: squadHeal,
          healTargetId: sculptor.id,
          isPlayerAttacker: true,
          pattern: TargetPattern.horizontalRowScythe,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));

      } else if (actionType == 'ossuary_catacomb') {
        // Ossuary Catacomb: 200% Blight Rupture + stuns target column for 1 turn + +40 Ossuary barrier
        final rawDmg = (sculptor.effectiveAttack * 2.00).round();
        final targetCol = validTarget.occupiedNodes.firstOrNull?.column ?? 0;
        final colEnemies = opposingSquad.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.column == targetCol)).toList();
        final targets = colEnemies.isNotEmpty ? colEnemies : [validTarget];
        final primaryEnemy = targets.contains(validTarget) ? validTarget : targets.first;
        int primaryDmg = 0;
        final Map<String, int> secHits = {};
        for (final enemy in targets) {
          final d = applyDamageToTarget(enemy, rawDmg, attacker: sculptor, trajectory: AttackTrajectory.lobbedMagic, isPhysical: false);
          enemy.currentAp = 0; // Stun / reset AP
          enemy.poisonStacks += 3;
          if (enemy.id == primaryEnemy.id) {
            primaryDmg = d;
          } else {
            secHits[enemy.id] = d;
          }
        }
        final int shieldNow = DateTime.now().millisecondsSinceEpoch;
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.aegisShield += 40;
          ally.shieldAppliedMs = shieldNow;
          _recordUnitShielding(sculptor.id, 40);
        }
        final int totalDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
        addLog('MIRE SCULPTOR: Ossuary Catacomb impales Column ${targetCol + 1} ($totalDmg DMG, Stunned, +40 Squad Barrier)!');
        dispatchAction(SpatialActionEvent(
          id: 'catacomb_${currentTick}_${sculptor.id}',
          attackerId: sculptor.id,
          attackerName: sculptor.name,
          skillName: 'Ossuary Catacomb',
          targetId: primaryEnemy.id,
          targetName: 'Column ${targetCol + 1}',
          damage: primaryDmg,
          secondaryTargetHits: secHits,
          isHolyOrMagic: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.piercingColumnSkewer,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }

    } else if (actionType.contains('cataclysmic') || actionType.contains('pyre') || actionType.contains('wrath') || actionType.contains('exsanguination') || actionType.contains('spore') || actionType == 'ultimate') {
      // --- SKILL 5: 80 CINDERS (APEX FINISHER) ---
      if (sculptor.crucibleCinders < 80) return;
      final bool isForgeCrit = actionType.contains('crit');
      sculptor.crucibleCinders = max(0, sculptor.crucibleCinders - 80);
      final double mult = isForgeCrit ? 3.50 : 2.50;
      final rawDmg = (sculptor.effectiveAttack * mult).round();

      final bool isWrathApex = actionType.contains('wrath') || (actionType == 'ultimate' && activeGen == GeneralType.valeria);
      final bool isExsangApex = actionType.contains('exsanguination') || (actionType == 'ultimate' && activeGen == GeneralType.vladislav);
      final bool isSporeApex = actionType.contains('spore') || (actionType == 'ultimate' && activeGen == GeneralType.morrigan);

      final livingEnemies = opposingSquad.where((u) => u.isAlive).toList();
      final primaryEnemy = livingEnemies.contains(validTarget) ? validTarget : livingEnemies.first;
      int primaryDmg = 0;
      final Map<String, int> secHits = {};

      for (final enemy in livingEnemies) {
        int finalHit = rawDmg;
        if (isExsangApex && (enemy.hp / max(1, enemy.maxHp)) <= 0.25) {
          finalHit = (rawDmg * 1.5).round(); // Exsanguination execution threshold
        } else if (isSporeApex && enemy.poisonStacks > 0) {
          finalHit = (rawDmg * 1.3).round(); // Spore detonation on poisoned foes
        }
        final bool isPhysicalApex = !isWrathApex && !isSporeApex;
        final dmg = applyDamageToTarget(
          enemy,
          finalHit,
          attacker: sculptor,
          trajectory: isPhysicalApex ? AttackTrajectory.directPhysical : AttackTrajectory.lobbedMagic,
          isPhysical: isPhysicalApex,
        );
        if (isExsangApex) {
          enemy.bleedStacks += 2;
        } else if (isSporeApex) {
          enemy.poisonStacks += 3;
        } else if (!isWrathApex) {
          enemy.burnDuration = max(enemy.burnDuration, 90);
        }
        if (enemy.id == primaryEnemy.id) {
          primaryDmg = dmg;
        } else {
          secHits[enemy.id] = dmg;
        }
      }

      final int totalApexDmg = primaryDmg + secHits.values.fold<int>(0, (s, v) => s + v);
      final apexName = isWrathApex
          ? 'Wrath of the Dawnbound'
          : (isExsangApex
              ? 'Exsanguination Apex'
              : (isSporeApex ? 'Cataclysmic Spore' : 'Cataclysmic Pyre'));

      if (isForgeCrit) {
        addLog('🔥 CRUCIBLE APEX OVERDRIVE: PERFECT FORGE STRIKE! $apexName supercharged to 350% ATK ($totalApexDmg DMG)!');
      } else {
        addLog('${sculptor.name.toUpperCase()}: $apexName erupts across all enemy ranks for $totalApexDmg total DMG!');
      }
      dispatchAction(SpatialActionEvent(
        id: 'apex_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: isForgeCrit ? '$apexName (PERFECT FORGE!)' : apexName,
        targetId: primaryEnemy.id,
        targetName: 'All Enemy Ranks',
        damage: primaryDmg,
        secondaryTargetHits: secHits,
        isCrit: isForgeCrit,
        isHolyOrMagic: isWrathApex || isSporeApex,
        isPlayerAttacker: true,
        pattern: TargetPattern.horizontalRowScythe,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));

    } else {
      // --- DEFAULT INTERVAL BASIC ATTACK (+4 CINDERS, CLASS-THEMED) ---
      _grantSculptorCinders(sculptor, 4);
      final activeCls = skillTreeState.activeClass;
      final String autoSkillName = skillTreeState.activeAutoStrikeName;
      final bool isAlchemist = activeCls == SculptorClassArchetype.bloodAlchemist;
      final bool isWarden = activeCls == SculptorClassArchetype.ironcladWarden;

      final dmg = applyDamageToTarget(
        validTarget,
        sculptor.effectiveAttack,
        attacker: sculptor,
        trajectory: isAlchemist ? AttackTrajectory.lobbedMagic : AttackTrajectory.directPhysical,
        isPhysical: !isAlchemist,
      );

      int leechHeal = 0;
      if (isWarden) {
        sculptor.aegisShield += 12;
        sculptor.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(sculptor.id, 12);
      } else if (isAlchemist) {
        leechHeal = max(4, (dmg * 0.12).round());
        final int beforeHp = sculptor.hp;
        sculptor.hp = min(sculptor.maxHp, sculptor.hp + leechHeal);
        _recordUnitHealing(sculptor.id, sculptor.hp - beforeHp);
      }

      addLog('${sculptor.name}: $autoSkillName strikes ${validTarget.name} for $dmg DMG (+4 Cinders -> ${sculptor.crucibleCinders}/100)!');
      dispatchAction(SpatialActionEvent(
        id: 'strike_${currentTick}_${sculptor.id}',
        attackerId: sculptor.id,
        attackerName: sculptor.name,
        skillName: autoSkillName,
        targetId: validTarget.id,
        targetName: validTarget.name,
        damage: dmg,
        isHeal: leechHeal > 0,
        healAmount: leechHeal,
        healTargetId: leechHeal > 0 ? sculptor.id : null,
        isHolyOrMagic: isAlchemist,
        isPlayerAttacker: true,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }

    sculptor.actionCycleCount++;
    advanceToNextWaveIfPending();
  }

  /// Retinue Companion Synergy 1: Retinue companions channel +3 Cinders (bonus on Crit/Pierce) to the Sculptor
  void _channelRetinueCinders(CombatUnitState companion, {bool isCrit = false, bool isPierce = false}) {
    final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
    if (sculptor != null && sculptor.isAlive) {
      int cinders = 3;
      String perk = '';
      if (isCrit && (companion.templateId.contains('duelist') || companion.archetype == UnitArchetype.reachMidline)) {
        cinders = 6;
        perk = ' (DEADLY SPARK CRIT!)';
      } else if (isPierce && (companion.templateId.contains('arbalest') || companion.templateId.contains('marksman'))) {
        cinders = 5;
        perk = ' (PIERCING SPARK!)';
      }
      _grantSculptorCinders(sculptor, cinders, sourceUnitId: companion.id);
      addLog('  ★ [RETINUE CONDUIT] ${companion.name} channels +$cinders Cinders$perk to the Sculptor (${sculptor.crucibleCinders}/100)!');
    }
  }

  /// Direct Retinue Command: Order a companion to immediately unleash their unique signature skill
  void executeCompanionSignature(String companionId, {CombatUnitState? explicitTarget}) {
    final companion = playerUnits.where((u) => u.id == companionId && u.isAlive && !u.isAshSculptor).firstOrNull;
    if (companion == null || !companion.isSignatureReady) return;
    final opposingSquad = enemyUnits;
    final target = (explicitTarget != null && explicitTarget.isAlive)
        ? explicitTarget
        : _resolveColumnTarget(unitCol: companion.occupiedNodes.firstOrNull?.column ?? 0, targetingPlayers: false) ??
            opposingSquad.where((u) => u.isAlive).firstOrNull;
    if (target != null) {
      _executeSignatureSkill(companion, target);
      companion.signatureCooldown = 3; // Reset signature cooldown
      addLog('⚡ RETINUE COMMAND: Ordered ${companion.name} to execute ${companion.signatureSkillName} on ${target.name}!');
      lastBannerMessage = 'RETINUE ORDER: ${companion.name.toUpperCase()} — ${companion.signatureSkillName.toUpperCase()}!';
      notifyListeners();
    }
  }

  /// Retinue Companion Synergy 2: Allied Retinue Follow-Up Strike on Branded / Critical targets
  void _triggerCryptStalkerAmbush(CombatUnitState target) {
    final allies = playerUnits.where((u) => !u.isAshSculptor && u.id != 'ash_sculptor' && u.isAlive && u.occupiedNodes.isNotEmpty).toList();
    final striker = allies.where((u) => u.archetype == UnitArchetype.reachMidline).firstOrNull ?? allies.firstOrNull;
    if (striker != null && target.isAlive) {
      final followUpDmg = applyDamageToTarget(
        target,
        (striker.effectiveAttack * 0.85).round(),
        attacker: striker,
        trajectory: AttackTrajectory.flanking,
        isPhysical: true,
      );
      target.bleedStacks += 2;
      addLog('  ⚡ [RETINUE FOLLOW-UP] ${striker.name} strikes ${target.name} for $followUpDmg DMG (+2 Bleed)!');
      dispatchAction(SpatialActionEvent(
        id: 'followup_${currentTick}_${totalActionsCount}_${striker.id}_${target.id}',
        attackerId: striker.id,
        attackerName: striker.name,
        skillName: 'Retinue Follow-Up',
        targetId: target.id,
        targetName: target.name,
        damage: followUpDmg,
        bleedStacks: 2,
        isPlayerAttacker: true,
        isAssistStrike: true,
        assistAttackerId: striker.id,
        assistAttackerName: striker.name,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    }
  }

  void _executeVanguardAction(CombatUnitState unit, {CombatUnitState? explicitTarget, String actionType = 'auto'}) {
    if (unit.occupiedNodes.isEmpty) return;
    final col = unit.occupiedNodes.first.column;
    final opposingSquad = unit.isPlayer ? enemyUnits : playerUnits;
    final validExplicit = (explicitTarget != null && explicitTarget.isAlive) ? explicitTarget : null;

    // Player companions keep 100% of their Vanguard kit on every row (no Midline 60% or Backline 0-DMG nerfs)
    final target = validExplicit ??
        _resolveColumnTarget(unitCol: validExplicit?.occupiedNodes.firstOrNull?.column ?? col, targetingPlayers: !unit.isPlayer) ??
        opposingSquad.where((u) => u.isAlive).firstOrNull;
    if (target == null) return;

    final bool shouldSignature = actionType == 'signature' || (actionType == 'auto' && unit.isSignatureReady);
    if (shouldSignature) {
      _executeSignatureSkill(unit, target);
      return;
    }

    unit.actionCycleCount++;
    unit.signatureCooldown = max(0, unit.signatureCooldown - 1);
    unit.ultimateCooldown = max(0, unit.ultimateCooldown - 1);

    final bool stalkerCrit = unit.isPlayer && isStalkerKeenEdgeActive && (Random().nextDouble() < 0.15);
    if (stalkerCrit) {
      final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
      if (sculptor != null) {
        _grantSculptorCinders(sculptor, 4, sourceUnitId: unit.id);
      }
    }
    final int baseDmg = stalkerCrit ? (unit.effectiveAttack * 1.35).round() : unit.effectiveAttack;
    final dmg = applyDamageToTarget(target, baseDmg, attacker: unit, isPhysical: true);
    final key = '${unit.id.toLowerCase()}_${unit.templateId.toLowerCase()}_${unit.name.toLowerCase()}';
    final bool isFootmanOrSentinel = key.contains('footman') || key.contains('sentinel') || key.contains('juggernaut');
    final bool isWarhound = key.contains('warhound') || key.contains('hound') || key.contains('cerberus');
    final String skillName = unit.id == 'lady_valeria'
        ? 'Sunbrand Slash'
        : (isFootmanOrSentinel
            ? 'Shield Bash'
            : (isWarhound ? 'Rending Bite' : 'Vanguard Strike'));

    if (isFootmanOrSentinel) {
      target.armor = max(0, target.armor - 12);
      final int ward = (15 * (unit.isPlayer ? retinueHealShieldMultiplier : 1.0)).round();
      unit.aegisShield += ward;
      unit.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
      if (unit.isPlayer) _recordUnitShielding(unit.id, ward);
      addLog('🛡️ ${unit.name} [$skillName] strikes ${target.name} for $dmg DMG (-12 Armor Shred, +$ward Aegis Barrier)!');
    } else if (isWarhound) {
      target.bleedStacks += 1;
      addLog('🐺 ${unit.name} [$skillName] savages ${target.name} for $dmg DMG (+1 Bleed)!');
    } else {
      addLog('${unit.name} strikes ${target.name} for $dmg DMG.');
    }

    unit.ultimateGauge = min(100, unit.ultimateGauge + 15);
    if (unit.isPlayer && !unit.isAshSculptor && skillTreeState.isCrucibleSymbiosisActive) {
      final sc = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
      if (sc != null) {
        _grantSculptorCinders(sc, 3, sourceUnitId: unit.id);
      }
    }
    final graftProc = _applyGraftedTraitProc(unit, target, dmg);
    _applyStatusSynergies(
      unit,
      target,
      dmg,
      isPhysical: true,
      isHolyOrMagic: unit.id == 'lady_valeria',
    );

    dispatchAction(SpatialActionEvent(
      id: 'act_${currentTick}_${unit.id}',
      attackerId: unit.id,
      attackerName: unit.name,
      skillName: skillName,
      targetId: target.id,
      targetName: target.name,
      damage: dmg,
      isCrit: stalkerCrit,
      isPlayerAttacker: unit.isPlayer,
      pattern: TargetPattern.singleTarget,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      graftedTraitProc: graftProc,
    ));
  }

  /// Resolves action for Support & Arcane Casters (full kit on every row, plus Sanctified Censer turn heal)
  void _executeCasterAction(CombatUnitState unit, {CombatUnitState? explicitTarget, String actionType = 'auto'}) {
    if (unit.occupiedNodes.isEmpty) return;
    if (unit.id.contains('scribe') || unit.templateId.contains('scribe')) {
      _channelRetinueCinders(unit);
    }
    _applySanctifiedCenserTurnHeal(unit);

    final validExplicit = (explicitTarget != null && explicitTarget.isAlive) ? explicitTarget : null;
    final explicitCol = validExplicit?.occupiedNodes.firstOrNull?.column;
    final targetCol = explicitCol ?? unit.occupiedNodes.first.column;
    final opposingSquad = unit.isPlayer ? enemyUnits : playerUnits;
    final primaryColumnTarget = validExplicit ??
        _resolveColumnTarget(unitCol: targetCol, targetingPlayers: !unit.isPlayer) ??
        opposingSquad.where((u) => u.isAlive).firstOrNull;

    final bool shouldSignature = actionType == 'signature' || (actionType == 'auto' && unit.isSignatureReady);
    if (shouldSignature && primaryColumnTarget != null) {
      _executeSignatureSkill(unit, primaryColumnTarget);
      return;
    }

    unit.actionCycleCount++;
    unit.signatureCooldown = max(0, unit.signatureCooldown - 1);

    final target = primaryColumnTarget;
    if (target != null) {
      final bool stalkerCrit = unit.isPlayer && isStalkerKeenEdgeActive && (Random().nextDouble() < 0.15);
      if (stalkerCrit) {
        final sculptor = playerUnits.where((u) => u.isAshSculptor && u.isAlive).firstOrNull;
        if (sculptor != null) {
          _grantSculptorCinders(sculptor, 4, sourceUnitId: unit.id);
        }
      }
      final int rawDmg = stalkerCrit ? (unit.effectiveAttack * 1.35).round() : unit.effectiveAttack;
      final dmg = applyDamageToTarget(
        target,
        rawDmg,
        attacker: unit,
        trajectory: AttackTrajectory.lobbedMagic,
        isPhysical: false,
      );
      unit.ultimateGauge = min(100, unit.ultimateGauge + 15);
      if (unit.isPlayer && focus < maxFocus) {
        focus = min(maxFocus, focus + 1);
      }
      final key = '${unit.id.toLowerCase()}_${unit.templateId.toLowerCase()}_${unit.name.toLowerCase()}';
      final String spellName = (key.contains('cleric') || key.contains('sun_smith') || key.contains('medicus'))
          ? 'Radiant Sear'
          : 'Sanguine Bolt';
      addLog('${unit.name} casts $spellName on ${target.name} for $dmg DMG.');
      final graftProc = _applyGraftedTraitProc(unit, target, dmg);
      _applyStatusSynergies(unit, target, dmg, isPhysical: false, isHolyOrMagic: true);
      dispatchAction(SpatialActionEvent(
        id: 'act_${currentTick}_${unit.id}',
        attackerId: unit.id,
        attackerName: unit.name,
        skillName: spellName,
        targetId: target.id,
        targetName: target.name,
        damage: dmg,
        isCrit: stalkerCrit,
        isPlayerAttacker: unit.isPlayer,
        pattern: TargetPattern.singleTarget,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        isHolyOrMagic: true,
        graftedTraitProc: graftProc,
      ));
    }
  }

  /// Geometric Column & Row Penetration Targeting:
  /// Checks Front (row:0) -> Mid (row:1) -> Back (row:2)
  CombatUnitState? _resolveColumnTarget({required int unitCol, required bool targetingPlayers}) {
    final squad = targetingPlayers ? playerUnits : enemyUnits;
    for (int r = 0; r <= 2; r++) {
      final occupant = squad.where((u) => u.isAlive && u.occupies(unitCol, r)).firstOrNull;
      if (occupant != null) return occupant;
    }
    // Adjacency Fallback
    for (int dist = 1; dist <= 4; dist++) {
      for (final col in [unitCol - dist, unitCol + dist]) {
        if (col >= 0 && col <= 2) {
          for (int r = 0; r <= 2; r++) {
            final occupant = squad.where((u) => u.isAlive && u.occupies(col, r)).firstOrNull;
            if (occupant != null) return occupant;
          }
        }
      }
    }
    return squad.where((u) => u.isAlive).firstOrNull;
  }

  /// Resolves the enemy target that a unit would strike with its basic action.
  /// Accepts an optional [simulatedCol] to test trajectories during dragging or planning.
  CombatUnitState? resolveProjectedTarget(CombatUnitState unit, {int? simulatedCol}) {
    if (unit.occupiedNodes.isEmpty && simulatedCol == null) return null;
    final col = simulatedCol ?? unit.occupiedNodes.first.column;
    return _resolveColumnTarget(unitCol: col, targetingPlayers: !unit.isPlayer);
  }

  /// Resolves secondary targets hit by a unit's basic action (lateral cleave or column piercing).
  List<CombatUnitState> resolveSecondaryProjectedTargets(
    CombatUnitState unit, {
    int? simulatedCol,
    int? simulatedRow,
  }) {
    if (unit.occupiedNodes.isEmpty && simulatedCol == null) return const [];
    final col = simulatedCol ?? unit.occupiedNodes.first.column;
    final row = simulatedRow ?? unit.occupiedNodes.first.row;
    final primary = resolveProjectedTarget(unit, simulatedCol: col);
    if (primary == null) return const [];

    final opposingSquad = unit.isPlayer ? enemyUnits : playerUnits;
    final List<CombatUnitState> secondaries = [];

    // 1. Arcanum / Mage in Backline ("Aetheric Alignment"): Pierces entire column
    if (unit.id == 'sun_smith' && row == 2) {
      for (final enemy in opposingSquad.where((u) => u.isAlive && u.id != primary.id)) {
        if (enemy.occupiedNodes.any((n) => n.column == col)) {
          secondaries.add(enemy);
        }
      }
    }

    // 2. Vanguard in Frontline with "Hold the Line" ready: Lateral cleave across adjacent Frontline tiles
    if (unit.archetype == UnitArchetype.vanguardMelee &&
        row == 0 &&
        (unit.hasStanceBonusReady || unit.consecutiveTurnsStationary >= 1)) {
      for (final enemy in opposingSquad.where((u) => u.isAlive && u.id != primary.id)) {
        if (enemy.occupiedNodes.any((n) => n.row == 0 && (n.column - col).abs() <= 1)) {
          secondaries.add(enemy);
        }
      }
    }

    return secondaries;
  }

  /// Starts the combat encounter, transitioning from Pre-Battle Deployment to Live 30Hz Simulation
  void startBattle() {
    // If any units were left on the staging bench, automatically assign them up to maxDeployableUnits
    int deployedCount = playerUnits.where((u) => u.isAlive && u.occupiedNodes.isNotEmpty).length;
    final unplaced = playerUnits.where((u) => u.isAlive && u.occupiedNodes.isEmpty).toList();
    if (unplaced.isNotEmpty && deployedCount < maxDeployableUnits) {
      for (final unit in unplaced) {
        if (deployedCount >= maxDeployableUnits) break;
        // Preferred row based on archetype
        final preferredRow = unit.archetype == UnitArchetype.vanguardMelee
            ? 0
            : (unit.archetype == UnitArchetype.backlineCaster ? 2 : 1);
        
        bool placed = false;
        // Search preferred row first, then others
        for (final r in [preferredRow, 0, 1, 2]) {
          for (int c = 0; c < 3; c++) {
            final isOccupied = playerUnits.any((u) => u.isAlive && u.occupies(c, r));
            if (!isOccupied) {
              unit.occupiedNodes.clear();
              unit.occupiedNodes.add(GridNode(column: c, row: r, occupantUnitId: unit.id));
              deployedCount++;
              placed = true;
              break;
            }
          }
          if (placed) break;
        }
      }
    }

    // Remove any undeployed reserve/bench units above maxDeployableUnits so they
    // cannot enter the Timeline, grant passive auras, or cast Signature Skills.
    playerUnits.removeWhere((u) => u.occupiedNodes.isEmpty);

    isPreBattlePhase = false;
    isRunning = true;
    lastBannerMessage = '⚔️ THE SUNDER INITIATED! ENGAGE THE FOE!';
    addLog('DEPLOYMENT CONCLUDED: Battle engaged at 30 Hz discrete simulation speed.');
    notifyListeners();
  }

  /// Deploys an unplaced unit from the staging bench onto the player's 3x5 grid.
  bool deployUnitFromBench(String unitId, int targetCol, int targetRow) {
    if (!isPreBattlePhase) {
      addLog('Units can only be deployed from the bench during the Pre-Battle phase.');
      return false;
    }
    final unit = playerUnits.where((u) => u.id == unitId && u.isAlive).firstOrNull;
    if (unit == null) return false;
    if (targetCol < 0 || targetCol > 4 || targetRow < 0 || targetRow > 2) return false;

    // If target node is occupied by another friendly unit, swap or displace to bench
    final existingOccupant = playerUnits
        .where((u) => u.isAlive && u.id != unit.id && u.occupies(targetCol, targetRow))
        .firstOrNull;

    if (existingOccupant != null) {
      if (unit.occupiedNodes.isNotEmpty) {
        // Normal formation swap on the board
        final oldCol = unit.occupiedNodes.first.column;
        final oldRow = unit.occupiedNodes.first.row;
        existingOccupant.occupiedNodes.clear();
        existingOccupant.occupiedNodes.add(GridNode(column: oldCol, row: oldRow, occupantUnitId: existingOccupant.id));
      } else {
        // Displace the existing occupant back to the bench so the incoming unit takes this tile
        existingOccupant.occupiedNodes.clear();
        addLog('${existingOccupant.name} was returned to the staging bench.');
      }
    } else if (unit.occupiedNodes.isEmpty) {
      final int deployedCount = playerUnits.where((u) => u.isAlive && u.occupiedNodes.isNotEmpty).length;
      if (deployedCount >= maxDeployableUnits) {
        lastBannerMessage = '⚠️ SQUAD LIMIT ($deployedCount/$maxDeployableUnits): Drop onto a deployed companion to swap, or bench one first!';
        addLog('Deployment cap ($maxDeployableUnits) reached; swap with a deployed unit or bench one first.');
        notifyListeners();
        return false;
      }
    }

    unit.occupiedNodes.clear();
    unit.occupiedNodes.add(GridNode(column: targetCol, row: targetRow, occupantUnitId: unit.id));
    _saveCurrentPreBattleFormation();
    lastBannerMessage = '📍 ${unit.name.toUpperCase()} DEPLOYED to (Col ${targetCol + 1}, Row $targetRow)';
    addLog('${unit.name} deployed from bench to Col ${targetCol + 1}, Row $targetRow.');
    notifyListeners();
    return true;
  }

  /// Recalls all player units to the staging reserve bench during pre-battle
  void clearAllUnitsToBench() {
    if (!isPreBattlePhase) return;
    for (final unit in playerUnits.where((u) => u.isAlive)) {
      unit.occupiedNodes.clear();
    }
    lastBannerMessage = '↩️ ALL UNITS RECALLED: Drag any unit from the dock to position!';
    addLog('All squad units recalled to the staging reserve bench.');
    notifyListeners();
  }

  /// Automatically places any unplaced reserve bench units onto available formation tiles
  void autoDeployAllFromBench() {
    if (!isPreBattlePhase) return;
    int deployedCount = playerUnits.where((u) => u.isAlive && u.occupiedNodes.isNotEmpty).length;
    final unplaced = playerUnits.where((u) => u.isAlive && u.occupiedNodes.isEmpty).toList();
    for (final unit in unplaced) {
      if (deployedCount >= maxDeployableUnits) break;
      final preferredRow = unit.archetype == UnitArchetype.vanguardMelee
          ? 0
          : (unit.archetype == UnitArchetype.backlineCaster ? 2 : 1);
      bool placed = false;
      for (final r in [preferredRow, 0, 1, 2]) {
        for (int c = 0; c < 3; c++) {
          final isOccupied = playerUnits.any((u) => u.isAlive && u.occupies(c, r));
          if (!isOccupied) {
            unit.occupiedNodes.clear();
            unit.occupiedNodes.add(GridNode(column: c, row: r, occupantUnitId: unit.id));
            deployedCount++;
            placed = true;
            break;
          }
        }
        if (placed) break;
      }
    }
    lastBannerMessage = '✨ SQUAD DEPLOYED: Units stationed across tactical grid.';
    addLog('All bench units auto-deployed onto tactical grid.');
    notifyListeners();
  }

  /// Recalls a deployed unit back to the reserve staging bench during pre-battle
  bool undeployUnitToBench(String unitId) {
    if (!isPreBattlePhase) return false;
    final unit = playerUnits.where((u) => u.id == unitId && u.isAlive).firstOrNull;
    if (unit == null || unit.occupiedNodes.isEmpty) return false;
    unit.occupiedNodes.clear();
    lastBannerMessage = '↩️ ${unit.name.toUpperCase()} recalled to staging bench';
    addLog('${unit.name} recalled to reserve bench.');
    notifyListeners();
    return true;
  }

  /// Swaps an existing player unit with a new unit from the reserve roster during pre-battle deployment
  bool swapPlayerUnit(String outgoingUnitId, UnitEntity incomingEntity, {RelicService? relicService}) {
    if (!isPreBattlePhase) {
      addLog('Roster substitutions can only be executed during Pre-Battle Deployment.');
      return false;
    }
    final index = playerUnits.indexWhere((u) => u.id == outgoingUnitId);
    if (index == -1) return false;

    final oldUnit = playerUnits[index];
    // Preserve current grid positioning if oldUnit was placed on the field
    final preservedNodes = oldUnit.occupiedNodes.map((node) => GridNode(
      column: node.column,
      row: node.row,
      occupantUnitId: incomingEntity.id,
    )).toList();

    // Compute effective stats including any equipped relics & Plinth Material passives
    final relicBonuses = relicService?.calculateBonuses(incomingEntity.id) ?? const UnitRelicBonuses();
    final double plinthAllMult = incomingEntity.plinthMaterial == PlinthMaterial.gold ? 1.10 : 1.0;
    final double plinthAtkMult = incomingEntity.plinthMaterial == PlinthMaterial.obsidian ? 1.10 : plinthAllMult;
    final double plinthDefMult = incomingEntity.plinthMaterial == PlinthMaterial.iron ? 1.15 : plinthAllMult;

    final effectiveAtk = ((incomingEntity.attack + relicBonuses.bonusAttack) * plinthAtkMult).round();
    final effectiveDef = ((incomingEntity.defense + relicBonuses.bonusDefense) * plinthDefMult).round();
    final effectiveMaxHp = ((incomingEntity.maxHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveHp = ((incomingEntity.currentHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveSpd = ((incomingEntity.speed + relicBonuses.bonusSpeed) * plinthAllMult).round();
    final effectiveGraftId = incomingEntity.graftedTraitId ??
        (incomingEntity.plinthMaterial == PlinthMaterial.bone ? 'plinth_vampiric_bone' : null);

    final newCombatUnit = CombatUnitState(
      id: incomingEntity.id,
      name: incomingEntity.name,
      templateId: incomingEntity.speciesId,
      isPlayer: true,
      footprint: UnitFootprint.single1x1,
      archetype: mapArchetypeToSpatial(incomingEntity.archetype),
      occupiedNodes: preservedNodes,
      level: incomingEntity.level,
      maxHp: effectiveMaxHp,
      hp: effectiveHp,
      maxArmor: effectiveDef,
      armor: effectiveDef,
      attack: effectiveAtk,
      speed: effectiveSpd,
      customAssetPath: incomingEntity.customAvatarAsset,
      nativeTraitId: incomingEntity.nativeTraitId,
      graftedTraitId: effectiveGraftId,
      ultimateGauge: 100, ultimateCooldown: 0,
    );

    playerUnits[index] = newCombatUnit;
    lastBannerMessage = '⚔️ DEPLOYED: ${incomingEntity.name} replaced ${oldUnit.name}';
    addLog('Substituted ${oldUnit.name} with ${incomingEntity.name} in combat lineup.');
    notifyListeners();
    return true;
  }

  /// Adds a new unit from reserve into an open squad slot (up to max 5 units) during pre-battle deployment
  bool addPlayerUnitFromReserve(UnitEntity incomingEntity, {RelicService? relicService}) {
    if (!isPreBattlePhase) {
      addLog('Roster deployment can only be executed during Pre-Battle Deployment.');
      return false;
    }
    if (playerUnits.length >= 5) {
      addLog('Maximum squad capacity reached (5/5 deployed).');
      return false;
    }
    if (playerUnits.any((u) => u.id == incomingEntity.id)) {
      return false;
    }

    final relicBonuses = relicService?.calculateBonuses(incomingEntity.id) ?? const UnitRelicBonuses();
    final double plinthAllMult = incomingEntity.plinthMaterial == PlinthMaterial.gold ? 1.10 : 1.0;
    final double plinthAtkMult = incomingEntity.plinthMaterial == PlinthMaterial.obsidian ? 1.10 : plinthAllMult;
    final double plinthDefMult = incomingEntity.plinthMaterial == PlinthMaterial.iron ? 1.15 : plinthAllMult;

    final effectiveAtk = ((incomingEntity.attack + relicBonuses.bonusAttack) * plinthAtkMult).round();
    final effectiveDef = ((incomingEntity.defense + relicBonuses.bonusDefense) * plinthDefMult).round();
    final effectiveMaxHp = ((incomingEntity.maxHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveHp = ((incomingEntity.currentHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveSpd = ((incomingEntity.speed + relicBonuses.bonusSpeed) * plinthAllMult).round();
    final effectiveGraftId = incomingEntity.graftedTraitId ??
        (incomingEntity.plinthMaterial == PlinthMaterial.bone ? 'plinth_vampiric_bone' : null);

    final newCombatUnit = CombatUnitState(
      id: incomingEntity.id,
      name: incomingEntity.name,
      templateId: incomingEntity.speciesId,
      isPlayer: true,
      footprint: UnitFootprint.single1x1,
      archetype: mapArchetypeToSpatial(incomingEntity.archetype),
      occupiedNodes: [], // Staged on reserve bench, ready to drag onto grid or auto-deploy
      level: incomingEntity.level,
      maxHp: effectiveMaxHp,
      hp: effectiveHp,
      maxArmor: effectiveDef,
      armor: effectiveDef,
      attack: effectiveAtk,
      speed: effectiveSpd,
      customAssetPath: incomingEntity.customAvatarAsset,
      nativeTraitId: incomingEntity.nativeTraitId,
      graftedTraitId: effectiveGraftId,
      ultimateGauge: 100, ultimateCooldown: 0,
    );

    playerUnits.add(newCombatUnit);
    lastBannerMessage = '⚔️ REINFORCEMENT: ${incomingEntity.name} joined the squad!';
    addLog('Added ${incomingEntity.name} to active squad.');
    notifyListeners();
    return true;
  }

  /// Dynamically updates retinue companions (Slots 1 & 2) during pre-battle deployment
  void updateRetinueSquad(List<UnitEntity> updatedSquad, {RelicService? relicService}) {
    if (!isPreBattlePhase || updatedSquad.isEmpty) return;
    if (playerUnits.isEmpty) return;

    final autoFormationNodes = [
      const GridNode(column: 1, row: 0), // Slot 0: Ash Sculptor (Frontline Mid)
      const GridNode(column: 0, row: 0), // Slot 1: Companion A (Frontline Top)
      const GridNode(column: 1, row: 2), // Slot 2: Companion B (Backline Mid)
    ];

    // Ensure Ash Sculptor stays locked at slot 0 and keeps current class/gender portrait synced
    final sculptor = playerUnits.firstWhere(
      (u) => u.isAshSculptor || u.id == 'ash_sculptor',
      orElse: () => playerUnits[0],
    );
    sculptor.customAssetPath = skillTreeState.activePortraitAsset;

    final List<CombatUnitState> newPlayerUnits = [sculptor];

    for (int i = 1; i < updatedSquad.length && i < 3; i++) {
      final p = updatedSquad[i];
      List<GridNode> nodes = [];
      if (i < maxDeployableUnits) {
        if (playerUnits.length > i && playerUnits[i].occupiedNodes.isNotEmpty) {
          nodes = playerUnits[i].occupiedNodes.map((n) => GridNode(
            column: n.column,
            row: n.row,
            occupantUnitId: p.id,
          )).toList();
        } else {
          nodes = [autoFormationNodes[i]];
        }
      }

      final relicBonuses = relicService?.calculateBonuses(p.id) ?? const UnitRelicBonuses();
      final double plinthAllMult = p.plinthMaterial == PlinthMaterial.gold ? 1.10 : 1.0;
      final double plinthAtkMult = p.plinthMaterial == PlinthMaterial.obsidian ? 1.10 : plinthAllMult;
      final double plinthDefMult = p.plinthMaterial == PlinthMaterial.iron ? 1.15 : plinthAllMult;

      final effectiveAtk = ((p.attack + relicBonuses.bonusAttack) * plinthAtkMult).round();
      final effectiveDef = ((p.defense + relicBonuses.bonusDefense) * plinthDefMult).round();
      final effectiveMaxHp = ((p.maxHp + relicBonuses.bonusHp) * plinthAllMult).round();
      final effectiveHp = ((p.currentHp + relicBonuses.bonusHp) * plinthAllMult).round();
      final effectiveSpd = ((p.speed + relicBonuses.bonusSpeed) * plinthAllMult).round();
      final effectiveGraftId = p.graftedTraitId ?? (p.plinthMaterial == PlinthMaterial.bone ? 'plinth_vampiric_bone' : null);

      newPlayerUnits.add(CombatUnitState(
        id: p.id,
        name: p.name,
        templateId: p.speciesId,
        isPlayer: true,
        footprint: UnitFootprint.single1x1,
        archetype: mapArchetypeToSpatial(p.archetype),
        occupiedNodes: nodes,
        level: p.level,
        maxHp: effectiveMaxHp,
        hp: effectiveHp,
        maxArmor: effectiveDef,
        armor: effectiveDef,
        attack: effectiveAtk,
        speed: effectiveSpd,
        currentAp: i == 1 ? 2500 : 5000,
        customAssetPath: p.customAvatarAsset,
        nativeTraitId: p.nativeTraitId,
        graftedTraitId: effectiveGraftId,
        ultimateGauge: 100,
        ultimateCooldown: 0,
      ));
    }

    playerUnits.clear();
    playerUnits.addAll(newPlayerUnits);
    lastBannerMessage = '👥 RETINUE SQUAD SYNCED: ${playerUnits.map((u) => u.name).join(' • ')}';
    addLog('Retinue squad updated: ${playerUnits.map((u) => u.name).join(', ')}');
    notifyListeners();
  }

  /// Sets or updates a single retinue companion at slot 1 or 2 during pre-battle
  void setRetinueCompanion(int slotIndex, UnitEntity minion, {RelicService? relicService}) {
    if (slotIndex < 1 || slotIndex > 2) return;
    final autoFormationNodes = [
      const GridNode(column: 1, row: 0),
      const GridNode(column: 0, row: 0),
      const GridNode(column: 1, row: 2),
    ];

    List<GridNode> nodes = [];
    if (playerUnits.length > slotIndex && playerUnits[slotIndex].occupiedNodes.isNotEmpty) {
      nodes = playerUnits[slotIndex].occupiedNodes.map((n) => GridNode(
        column: n.column,
        row: n.row,
        occupantUnitId: minion.id,
      )).toList();
    } else {
      nodes = [autoFormationNodes[slotIndex]];
    }

    final relicBonuses = relicService?.calculateBonuses(minion.id) ?? const UnitRelicBonuses();
    final double plinthAllMult = minion.plinthMaterial == PlinthMaterial.gold ? 1.10 : 1.0;
    final double plinthAtkMult = minion.plinthMaterial == PlinthMaterial.obsidian ? 1.10 : plinthAllMult;
    final double plinthDefMult = minion.plinthMaterial == PlinthMaterial.iron ? 1.15 : plinthAllMult;

    final effectiveAtk = ((minion.attack + relicBonuses.bonusAttack) * plinthAtkMult).round();
    final effectiveDef = ((minion.defense + relicBonuses.bonusDefense) * plinthDefMult).round();
    final effectiveMaxHp = ((minion.maxHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveHp = ((minion.currentHp + relicBonuses.bonusHp) * plinthAllMult).round();
    final effectiveSpd = ((minion.speed + relicBonuses.bonusSpeed) * plinthAllMult).round();
    final effectiveGraftId = minion.graftedTraitId ?? (minion.plinthMaterial == PlinthMaterial.bone ? 'plinth_vampiric_bone' : null);

    final newUnit = CombatUnitState(
      id: minion.id,
      name: minion.name,
      templateId: minion.speciesId,
      isPlayer: true,
      footprint: UnitFootprint.single1x1,
      archetype: mapArchetypeToSpatial(minion.archetype),
      occupiedNodes: nodes,
      level: minion.level,
      maxHp: effectiveMaxHp,
      hp: effectiveHp,
      maxArmor: effectiveDef,
      armor: effectiveDef,
      attack: effectiveAtk,
      speed: effectiveSpd,
      currentAp: slotIndex == 1 ? 2500 : 5000,
      customAssetPath: minion.customAvatarAsset,
      nativeTraitId: minion.nativeTraitId,
      graftedTraitId: effectiveGraftId,
      ultimateGauge: 100,
      ultimateCooldown: 0,
    );

    if (playerUnits.length > slotIndex) {
      playerUnits[slotIndex] = newUnit;
    } else {
      playerUnits.add(newUnit);
    }
    lastBannerMessage = '⚔️ RETINUE COMPANION: ${minion.name} assigned to Slot ${slotIndex + 1}';
    addLog('Assigned ${minion.name} to Retinue Slot ${slotIndex + 1}.');
    notifyListeners();
  }

  // ==========================================
  // DEV TOOLS & DEBUG SANDBOX SYSTEM
  // ==========================================
  bool isDebugGodModeEnabled = false;
  bool isDebugInfiniteCinders = false;

  void debugToggleGodMode() {
    isDebugGodModeEnabled = !isDebugGodModeEnabled;
    lastBannerMessage = isDebugGodModeEnabled
        ? '🛡️ DEV GOD MODE: ON (SQUAD INVULNERABLE)'
        : '🛡️ DEV GOD MODE: OFF';
    notifyListeners();
  }

  void debugToggleInfiniteCinders() {
    isDebugInfiniteCinders = !isDebugInfiniteCinders;
    if (isDebugInfiniteCinders) {
      final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
      if (sculptor != null) sculptor.crucibleCinders = 100;
    }

    // Quality of Life: Auto-cast highest-priority ready Commander skill when enabled
    if (autoCastCommanderSkills &&
        isRunning &&
        !isPreBattlePhase &&
        !isVictory &&
        !isDefeat &&
        activeActionEvent == null &&
        currentTick % 10 == 0 &&
        enemyUnits.any((e) => e.isAlive)) {
      final sculptor = playerUnits
          .where((u) => (u.isAshSculptor || u.id == 'ash_sculptor') && u.isAlive && !u.isStunned && !u.isFrozen)
          .firstOrNull;
      if (sculptor != null) {
        CrucibleSkillNode? bestSkill;
        for (int i = 0; i < 5; i++) {
          final candidate = skillTreeState.getSkillInSlot(i);
          if (candidate == null || !candidate.isUnlocked) continue;
          if (skillTreeState.getCooldownRemaining(candidate.id) > 0.0) continue;
          if (candidate.cinderCost > 0 && sculptor.crucibleCinders < candidate.cinderCost) continue;
          if (bestSkill == null || candidate.cinderCost > bestSkill.cinderCost) {
            bestSkill = candidate;
          }
        }
        if (bestSkill != null) {
          executeUnitAction(
            sculptor,
            isReposition: false,
            actionType: bestSkill.actionType,
          );
          return;
        }
      }
    }
    lastBannerMessage = isDebugInfiniteCinders
        ? '🔥 DEV INFINITE CINDERS: ON (LOCKED AT 100)'
        : '🔥 DEV INFINITE CINDERS: OFF';
    notifyListeners();
  }

  void debugAddSkillPoints(int points) {
    skillTreeState.availableSkillPoints += points;
    lastBannerMessage = '⚡ DEV GRANTED: +$points SKILL POINTS (TOTAL: ${skillTreeState.availableSkillPoints})';
    notifyListeners();
  }

  void debugFillCinders() {
    final sculptor = playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
    if (sculptor != null) sculptor.crucibleCinders = 100;
    lastBannerMessage = '🔥 DEV CINDERS MAXED (100/100)';
    notifyListeners();
  }

  void debugResetCooldowns() {
    skillTreeState.resetAllCooldowns();
    for (final p in playerUnits) {
      p.ultimateCooldown = 0;
    }
    lastBannerMessage = '⏱️ DEV COOLDOWNS RESET (0.0s)';
    notifyListeners();
  }

  void debugUnlockAllSkills() {
    skillTreeState.availableSkillPoints += 50;
    for (final skill in skillTreeState.allSkills.values) {
      skill.rank = skill.maxRank;
    }
    lastBannerMessage = '👑 DEV: ALL GRIMOIRE SKILLS UNLOCKED AT MAX RANK!';
    notifyListeners();
  }

  void debugFillAlliesAp() {
    for (final p in playerUnits.where((u) => u.isAlive)) {
      p.currentAp = SpatialCombatEngine.tickThreshold; // 10,000 AP
    }
    lastBannerMessage = '⚡ DEV: ALL ALLIES AP FILLED (INSTANT TURNS READY)';
    notifyListeners();
  }

  void debugKillAllEnemies() {
    for (final e in enemyUnits.where((u) => u.isAlive)) {
      e.hp = 0;
    }
    advanceToNextWaveIfPending();
    lastBannerMessage = '💥 DEV: ALL CURRENT ENEMIES CLEANSED';
    notifyListeners();
  }

  void debugSpawnTrainingDummy() {
    const int targetCol = 1;
    const int targetRow = 1;
    enemyUnits.removeWhere((u) => u.occupies(targetCol, targetRow) && !u.isAlive);
    final dummy = CombatUnitState(
      id: 'debug_training_dummy_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Ash Training Colossus',
      templateId: 'gorgoroth_boss',
      isPlayer: false,
      footprint: UnitFootprint.single1x1,
      archetype: UnitArchetype.vanguardMelee,
      occupiedNodes: [const GridNode(column: targetCol, row: targetRow, occupantUnitId: 'dummy')],
      level: 10,
      maxHp: 25000,
      hp: 25000,
      maxArmor: 150,
      armor: 150,
      attack: 10,
      speed: 30,
      currentAp: 0,
      customAssetPath: 'assets/images/magma_golem.png',
      maxStagger: 1000,
      stagger: 1000,
      ultimateGauge: 0,
      ultimateCooldown: 999,
    );
    enemyUnits.add(dummy);
    lastBannerMessage = '🎯 DEV: SPAWNED 25,000 HP TRAINING DUMMY AT (COL 2, ROW 1)';
    addLog('Spawned training dummy for skill testing.');
    notifyListeners();
  }

  void debugEquipArchetypeLoadout(CrucibleSkillBranch branch) {
    skillTreeState.configureStartingDiscipline(branch, startWithBasics: false);
    lastBannerMessage = '⚔️ DEV LOADOUT: EQUIPPED PURE ${branch.name.toUpperCase()} PRESET';
    notifyListeners();
  }

  /// Tactical Plinth Triage: Player shifts or swaps unit across nodes
  /// In Pre-Battle Deployment Phase: 0 AP cost & anywhere on player grid (Rows 0-2, Cols 0-4), supports swapping
  /// In Live Combat: 50% AP cost & restricted to unit moveRange, supports adjacent formation swaps
  bool movePlayerUnit(String unitId, int targetCol, int targetRow) {
    final unit = playerUnits.where((u) => u.id == unitId && u.isAlive).firstOrNull;
    if (unit == null) return false;

    // If unit is currently on the staging bench (not placed on grid), deploy directly!
    if (unit.occupiedNodes.isEmpty) {
      return deployUnitFromBench(unitId, targetCol, targetRow);
    }
    if (unit.occupies(targetCol, targetRow)) return false;
    if (unit.isDisplacementImmune) {
      addLog('${unit.name} has Mass Tenacity and cannot be shifted!');
      return false;
    }

    if (targetCol < 0 || targetCol > 2 || targetRow < 0 || targetRow > 2) return false;

    final oldCol = unit.occupiedNodes.first.column;
    final oldRow = unit.occupiedNodes.first.row;
    final int apCost = isPreBattlePhase ? 0 : min(unit.currentAp, CombatUnitState.moveApCost);

    // Check if target node is occupied by another friendly unit -> Tactical Formation Swap!
    final existingOccupant = playerUnits
        .where((u) => u.isAlive && u.id != unit.id && u.occupies(targetCol, targetRow))
        .firstOrNull;
    if (existingOccupant != null) {
      if (existingOccupant.isDisplacementImmune) {
        addLog('${existingOccupant.name} has Mass Tenacity and cannot be swapped!');
        return false;
      }
      existingOccupant.repositionTo(
        [GridNode(column: oldCol, row: oldRow, occupantUnitId: existingOccupant.id)],
        apPenalty: 0,
      );
      unit.repositionTo(
        [GridNode(column: targetCol, row: targetRow, occupantUnitId: unit.id)],
        apPenalty: apCost,
      );
      final costStr = isPreBattlePhase ? '[Pre-Battle Swap]' : '[-2,500 AP / -25% Swap]';
      lastBannerMessage = '⇄ FORMATION SWAP: ${unit.name} exchanged positions with ${existingOccupant.name} $costStr';
      addLog('FORMATION SWAP: ${unit.name} and ${existingOccupant.name} swapped tiles $costStr.');
      _saveCurrentPreBattleFormation();
      notifyListeners();
      return true;
    }

    // Do not allow walking onto a downed inert plinth unless revived
    final downedOccupant = playerUnits.where((u) => u.isDowned && u.occupies(targetCol, targetRow)).firstOrNull;
    if (downedOccupant != null) {
      addLog('${downedOccupant.name} lies as an Inert Vessel on this tile. Cast Infused Vitae Resurgence to revive!');
      lastBannerMessage = '🪨 INERT VESSEL: Tile is occupied by downed ${downedOccupant.name}!';
      return false;
    }

    final success = unit.repositionTo([GridNode(column: targetCol, row: targetRow, occupantUnitId: unit.id)], apPenalty: apCost);
    if (success) {
      if (unit.id == 'lady_valeria' && oldRow != targetRow) {
        lastBannerMessage = targetRow == 0
            ? '🛡️ COMMANDER STANCE: BASTION OF COLD IRON (Frontline Allies +25 Armor)'
            : '✨ COMMANDER STANCE: AEGIS REARGUARD (Rearguard Wards Activated)';
        addLog('STANCE TRANSITION: Lady Valeria assumed $valeriaStance!');
      } else {
        final costStr = isPreBattlePhase ? '[Pre-Battle Free Placement]' : '[-2,500 AP / -25%]';
        addLog('${unit.name} shifted from (Col ${oldCol + 1}, Row $oldRow) to (Col ${targetCol + 1}, Row $targetRow) $costStr.');
      }
      _saveCurrentPreBattleFormation();
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Burn Pit Cycling: Exhaust card for 0 Focus, refund +1 Focus, and draw next card
  bool burnCard(String cardId) {
    final cardIndex = hand.indexWhere((c) => c.id == cardId);
    if (cardIndex == -1) return false;
    final card = hand.removeAt(cardIndex);
    burnPit.add(card);

    // Dynamic Ash Pyre Rebate: +1 Focus
    focus = min(maxFocus, focus + 1);

    // Draw card if deck has cards
    if (drawPile.isNotEmpty) {
      final drawn = drawPile.removeAt(0);
      hand.add(drawn);
      addLog('BURN PIT: Exhausted ${card.name} for +1 Focus (Pool: $focus). Drew ${drawn.name}!');
    } else {
      addLog('BURN PIT: Exhausted ${card.name} for +1 Focus (Pool: $focus). Draw pile empty.');
    }
    notifyListeners();
    return true;
  }

  /// Grimoire Redraw: Discards current hand into Burn Pit and draws up to 3 fresh cards (Costs 1 Focus)
  bool redrawHand() {
    if (isPreBattlePhase) {
      addLog('Cannot redraw during Deployment Phase! Start battle first.');
      lastBannerMessage = '⚠️ DEPLOYMENT PHASE: Initiate battle first!';
      notifyListeners();
      return false;
    }
    if (focus < 1) {
      lastBannerMessage = '⚠️ NEED 1 FOCUS TO REDRAW GRIMOIRE!';
      addLog('Redraw failed: Requires 1 Focus.');
      notifyListeners();
      return false;
    }

    focus--; // Consume 1 Focus
    final int discardedCount = hand.length;
    burnPit.addAll(hand);
    hand.clear();

    // Replenish draw pile if empty
    if (drawPile.length < 3 && burnPit.isNotEmpty) {
      drawPile.addAll(burnPit);
      burnPit.clear();
      drawPile.shuffle();
      addLog('Grimoire reshuffled: ${drawPile.length} cards returned to draw pile.');
    }

    // Draw up to 3 new cards
    final int toDraw = min(3, drawPile.length);
    for (int i = 0; i < toDraw; i++) {
      hand.add(drawPile.removeAt(0));
    }

    lastBannerMessage = '📖 GRIMOIRE REDRAW: Cycled $discardedCount cards into Burn Pit & drew ${hand.length} fresh spells!';
    addLog('GRIMOIRE REDRAW: Consumed 1 Focus. Hand refreshed with ${hand.length} sovereign spells.');
    notifyListeners();
    return true;
  }

  /// Casts a tactical card on a target node / unit
  bool castCard(String cardId, {CombatUnitState? targetUnit, int? targetCol, int? targetRow}) {
    if (isPreBattlePhase) {
      addLog('Cannot cast Sovereign Spells during Deployment Phase! Start battle first.');
      lastBannerMessage = '⚠️ DEPLOYMENT PHASE: Initiate battle before casting spells!';
      notifyListeners();
      return false;
    }
    final card = hand.where((c) => c.id == cardId).firstOrNull;
    if (card == null) return false;
    if (focus < card.focusCost) {
      addLog('Not enough Focus! Requires ${card.focusCost}, have $focus.');
      return false;
    }

    focus -= card.focusCost;
    hand.remove(card);
    burnPit.add(card);

    if (card.id == 'smite_the_calcified' || card.id == 'smite_the_wicked') {
      final boss = targetUnit ??
          enemyUnits
              .where((u) => (u.id == 'gorgoroth_boss' || u.archetype == UnitArchetype.colossusBehemoth) && u.isAlive)
              .firstOrNull ??
          enemyUnits.where((u) => u.isAlive).firstOrNull;
      if (boss != null) {
        final rawDmg = (74 * 2.5 * (commandService?.potencyMultiplier ?? 1.0)).round();
        final dmg = boss.takeDamage(rawDmg);
        addLog('SMITE CAST: Dealt $dmg kinetic damage to ${boss.name}!');

        // Slag Carapace Shatter & Stagger condition
        if (boss.hasBreakBar) {
          final broke = boss.damageStagger(50);
          if (broke) {
            lastBannerMessage = '⚡ ${boss.name.toUpperCase()} STAGGERED! CORE EXPOSED — +50% VULNERABILITY!';
            addLog('💥 BREAK BAR SHATTERED! Smite broke ${boss.name}\'s posture!');
          }
        }
        if (boss.isSlagCarapaceActive) {
          boss.isSlagCarapaceActive = false;
          boss.sunderArmor(0.50); // Sunder armor by 50%
          boss.pendingIntent = null; // Staggers channel
          lastBannerMessage = '⚡ SLAG CARAPACE SHATTERED! ⚡';
          addLog('RESULT: Slag Carapace SHATTERS! Armor halved to ${boss.armor}. Channeled intent interrupted!');
        } else {
          boss.sunderArmor(0.35);
          boss.pendingIntent = null;
          lastBannerMessage = '⚡ ${card.name.toUpperCase()} DEALS $dmg DMG & SUNDERS ARMOR!';
        }

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_smite',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: boss.id,
          targetName: boss.name,
          damage: dmg,
          isCrit: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'phalanx_intercept' || card.id == 'stand_resolute' || card.id == 'iron_bulwark' || card.id == 'sanguine_ward') {
      final recipient = targetUnit ??
          playerUnits.where((u) => u.isAlive && u.currentDepth == RowDepth.front).firstOrNull ??
          playerUnits.where((u) => u.isAlive).firstOrNull;
      if (recipient != null) {
        final armorGain = (35 * (commandService?.potencyMultiplier ?? 1.0)).round();
        final shieldGain = (50 * (commandService?.potencyMultiplier ?? 1.0)).round();
        recipient.armor += armorGain;
        recipient.aegisShield += shieldGain; recipient.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(_primarySculptorId, shieldGain);
        if (card.id == 'stand_resolute' || card.id == 'iron_bulwark') {
          for (final ally in playerUnits.where((u) => u.isAlive && u.id != recipient.id && u.currentDepth == RowDepth.front)) {
            ally.armor += 20;
            ally.aegisShield += 30; ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
            _recordUnitShielding(_primarySculptorId, 30);
          }
        }
        lastBannerMessage = '🛡️ ${card.name.toUpperCase()}: +$armorGain Armor & +$shieldGain Aegis Shield to ${recipient.name}!';
        addLog('CAST: ${card.name} fortified ${recipient.name} (+$armorGain Armor, +$shieldGain Aegis Shield)!');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_phalanx',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: recipient.id,
          targetName: recipient.name,
          damage: 0,
          isHeal: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'searing_brand' || card.id == 'unravel_hex') {
      final target = targetUnit ??
          (targetCol != null && targetRow != null
              ? enemyUnits.where((u) => u.isAlive && u.occupies(targetCol, targetRow)).firstOrNull
              : null) ??
          enemyUnits
              .where((u) => (u.id == 'gorgoroth_boss' || u.archetype == UnitArchetype.colossusBehemoth) && u.isAlive)
              .firstOrNull ??
          enemyUnits.where((u) => u.isAlive).firstOrNull;

      if (target != null) {
        final dmg = target.takeDamage(105);
        if (card.id == 'unravel_hex') {
          target.sunderArmor(0.35);
          target.vulnerableDuration = max(target.vulnerableDuration, 90);
        }
        lastBannerMessage = '🔥 ${card.name.toUpperCase()}: Strikes ${target.name} for $dmg DMG!';
        addLog('CAST: ${card.name} struck ${target.name} for $dmg damage.');

        // Splash on other alive enemies
        final Map<String, int> splashHits = {};
        for (final other in enemyUnits.where((u) => u.isAlive && u.id != target.id)) {
          final splash = other.takeDamage(45);
          splashHits[other.id] = splash;
          addLog('  Splash: ${other.name} took $splash damage.');
        }

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_searing',
          attackerId: 'sun_smith',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SUN-SMITH',
          skillName: card.name,
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          isPlayerAttacker: true,
          pattern: TargetPattern.stAshlarCross,
          secondaryTargetHits: splashHits,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else if (targetCol != null && targetRow != null) {
        // Target is an empty grid tile: resolve cross pattern splash on adjacent enemies!
        final splashTargets = enemyUnits.where((u) {
          if (!u.isAlive) return false;
          // Cross pattern: center (col, row), (col±1, row), (col, row±1)
          return u.occupiedNodes.any((n) {
            final dist = (n.column - targetCol).abs() + (n.row - targetRow).abs();
            return dist <= 1;
          });
        }).toList();

        if (splashTargets.isNotEmpty) {
          lastBannerMessage = '🔥 ${card.name.toUpperCase()}: Ground detonation ignited ${splashTargets.length} enemy targets!';
          final primary = splashTargets.first;
          final primaryDmg = primary.takeDamage(75);
          final Map<String, int> otherSplashes = {};

          for (final splashTarget in splashTargets.skip(1)) {
            final splash = splashTarget.takeDamage(75);
            otherSplashes[splashTarget.id] = splash;
            addLog('  Splash: ${splashTarget.name} took $splash Holy damage from ground detonation.');
          }

          dispatchAction(SpatialActionEvent(
            id: 'card_${currentTick}_searing',
            attackerId: 'sun_smith',
            attackerName: 'SUN-SMITH',
            skillName: card.name,
            targetId: primary.id,
            targetName: primary.name,
            damage: primaryDmg,
            isPlayerAttacker: true,
            pattern: TargetPattern.stAshlarCross,
            secondaryTargetHits: otherSplashes,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        } else {
          lastBannerMessage = '🔥 ${card.name.toUpperCase()}: Ground detonation struck empty stone.';
          addLog('CAST: ${card.name} detonated on empty stone ($targetCol, $targetRow).');

          dispatchAction(SpatialActionEvent(
            id: 'card_${currentTick}_searing',
            attackerId: 'sun_smith',
            attackerName: 'SUN-SMITH',
            skillName: card.name,
            targetId: 'ground_tile_${targetCol}_$targetRow',
            targetName: 'Ground Target ($targetCol, $targetRow)',
            damage: 0,
            isPlayerAttacker: true,
            pattern: TargetPattern.stAshlarCross,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      }
    } else if (card.id == 'stoke_the_embers' || card.id == 'quicken' || card.id == 'echoing_hourglass') {
      focus = min(maxFocus, focus + 2);
      String drawMsg = '';
      if (drawPile.isNotEmpty) {
        final drawn = drawPile.removeAt(0);
        hand.add(drawn);
        drawMsg = ' & drew ${drawn.name}';
      }
      if (card.id == 'quicken' || card.id == 'echoing_hourglass') {
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          ally.currentAp = min(tickThreshold, ally.currentAp + 3500);
          ally.hasteDuration = max(ally.hasteDuration, 90);
        }
      }
      lastBannerMessage = '✨ ${card.name.toUpperCase()}: +2 Focus generated$drawMsg!';
      addLog('CAST: ${card.name} restored 2 Focus$drawMsg.');

      final recipient = targetUnit ?? playerUnits.where((u) => u.isAlive).first;
      dispatchAction(SpatialActionEvent(
        id: 'card_${currentTick}_stoke',
        attackerId: 'sun_smith',
        attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SUN-SMITH',
        skillName: card.name,
        targetId: recipient.id,
        targetName: recipient.name,
        damage: 0,
        isHeal: true,
        isPlayerAttacker: true,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } else if (card.id == 'sun_ashlar_wrath' || card.id == 'virulent_cascade' || card.id == 'corpse_burst') {
      final livingEnemies = enemyUnits.where((u) => u.isAlive).toList();
      int totalDmg = 0;
      final Map<String, int> enemyHits = {};

      for (final enemy in livingEnemies) {
        final dmg = enemy.takeDamage(110);
        if (card.id == 'virulent_cascade' || card.id == 'corpse_burst') {
          enemy.poisonStacks += 3;
        }
        totalDmg += dmg;
        enemyHits[enemy.id] = dmg;
        addLog('AOE BURST: ${enemy.name} took $dmg damage.');
      }

      final boss = livingEnemies.firstOrNull;
      lastBannerMessage = '☀️ ${card.name.toUpperCase()}: Strikes all enemies for $totalDmg total DMG!';
      if (boss != null) {
        final bossDmg = enemyHits.remove(boss.id) ?? 110;
        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_wrath',
          attackerId: 'sun_smith',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SUN-SMITH',
          skillName: card.name,
          targetId: boss.id,
          targetName: boss.name,
          damage: bossDmg,
          isCrit: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.stAshlarCross,
          secondaryTargetHits: enemyHits,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'sun_king_cataclysm') {
      // APEX RITE: Pierces through chosen enemy column (or boss) for 260 Holy Damage & interrupts any active telegraph!
      final target = targetUnit ??
          enemyUnits
              .where((u) => (u.id == 'gorgoroth_boss' || u.archetype == UnitArchetype.colossusBehemoth) && u.isAlive)
              .firstOrNull ??
          enemyUnits.where((u) => u.isAlive).firstOrNull;

      if (target != null) {
        final dmg = target.takeDamage(260);
        // Cleanse/Interrupt Boss Intent
        if (target.pendingIntent != null) {
          final interruptedSkill = target.pendingIntent!.skillName;
          target.pendingIntent = null;
          addLog('APEX DISRUPTION: ${target.name} channel ($interruptedSkill) DISPELLED by Sun-King Cataclysm!');
          lastBannerMessage = '☀️ APEX DISRUPTION: $interruptedSkill INTERRUPTED!';
        } else {
          lastBannerMessage = '☀️ APEX RITE: CATACLYSM OF THE SUN-KING DEALS $dmg DMG!';
        }
        addLog('APEX RITE: Cataclysm of the Sun-King incinerated ${target.name} for $dmg Holy damage!');

        // Splash on other alive enemies in adjacent columns
        final Map<String, int> cataclysmSplashes = {};
        for (final other in enemyUnits.where((u) => u.isAlive && u.id != target.id)) {
          final splash = other.takeDamage(85);
          cataclysmSplashes[other.id] = splash;
          addLog('  Solar Fallout: ${other.name} took $splash collateral Holy damage.');
        }

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_apex_cataclysm',
          attackerId: 'lady_valeria',
          attackerName: 'VALERIA',
          skillName: 'Cataclysm of the Sun-King',
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          isCrit: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.piercingColumnSkewer,
          secondaryTargetHits: cataclysmSplashes,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'revive_vitae' || card.id == 'rebind_flesh' || card.id == 'sanguine_revival') {
      // SOVEREIGN SLIP: Resurrects downed unit (GDD §3.6 / §4.4)
      // 1. Scales from Caster Attack (Sun-Smith = 88) + Generation bonus (G1 = +15%)
      // 2. Incurs stacking -20% Max HP penalty (Soul Fracture) based on baseline Max HP
      // 3. Overflow vitality converts into an Aegis Shield Ring (50% of excess)
      // 4. Awakening State: 6-tick (0.2s) invulnerability window, cleansed debuffs, and AP reset to 0
      if (isTerminalCollapseActive) {
        addLog('⛔ REVIVE FAILED: Revives are permanently disabled during Terminal Collapse!');
        lastBannerMessage = '⛔ REVIVE FAILED • DISABLED IN TERMINAL COLLAPSE!';
        hand.add(card);
        focus = min(maxFocus, focus + card.focusCost);
        return false;
      }
      final downedTarget = targetUnit ?? playerUnits.where((u) => u.isDowned).firstOrNull;
      if (downedTarget != null) {
        downedTarget.reviveCount++;
        final int baselineMax = downedTarget.baseMaxHp ?? downedTarget.maxHp;
        final double soulFracturePenalty = (1.0 - (downedTarget.reviveCount * 0.20)).clamp(0.20, 1.0);
        downedTarget.maxHp = max(50, (baselineMax * soulFracturePenalty).round());

        // Revived vitality: (Caster ATK 88 * 2.2) * (1 + 1 * 0.15) ≈ 193.6 * 1.15 ≈ 222 HP
        const int casterAtk = 88;
        const double skillCoeff = 2.2;
        const int casterGen = 1;
        final int targetVitality = (casterAtk * skillCoeff * (1 + casterGen * 0.15)).round();

        int restoredHp = targetVitality;
        int overflowAegis = 0;
        if (restoredHp > downedTarget.maxHp) {
          final excess = restoredHp - downedTarget.maxHp;
          overflowAegis = (excess * 0.50).round();
          restoredHp = downedTarget.maxHp;
        }

        downedTarget.hp = max(1, restoredHp);
        downedTarget.isPetrifiedPlinth = false;
        downedTarget.plinthDurability = 3;
        downedTarget.isShattered = false;
        downedTarget.currentAp = 0;
        downedTarget.bleedStacks = 0;
        downedTarget.burnDuration = 0;
        downedTarget.stunDuration = 0;
        downedTarget.invulnerabilityTicks = 6; // 6-tick (0.2s) invulnerability window per GDD §3.6
        downedTarget.aegisShield = 40 + overflowAegis; // Base 40 + 50% overflow vitality

        lastBannerMessage = '✨ RESURGENCE: ${downedTarget.name} REAWAKENED (${downedTarget.hp}/${downedTarget.maxHp} HP + ${downedTarget.aegisShield} Aegis)!';
        addLog('REVIVE CAST: ${downedTarget.name} awakened with ${downedTarget.hp} HP & ${downedTarget.aegisShield} Aegis! Gained 6-tick invulnerability. Soul Fracture #${downedTarget.reviveCount} applied (-20% max HP).');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_revive',
          attackerId: 'vital_wellspring',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'INFUSED VITAE',
          skillName: card.name,
          targetId: downedTarget.id,
          targetName: downedTarget.name,
          damage: 0,
          isHeal: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      } else {
        // Fallback: If no unit is downed, grant a major +120 HP heal and +40 Shield to the lowest HP ally
        final lowestAlly = playerUnits.where((u) => u.isAlive).toList()..sort((a, b) => a.hp.compareTo(b.hp));
        if (lowestAlly.isNotEmpty) {
          final target = lowestAlly.first;
          final int beforeHp = target.hp;
          target.hp = min(target.maxHp, target.hp + 120);
          target.aegisShield += 40; target.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitHealing(_primarySculptorId, target.hp - beforeHp);
          _recordUnitShielding(_primarySculptorId, 40);
          lastBannerMessage = '✨ ${card.name.toUpperCase()}: +120 HP & +40 Shield to ${target.name}!';
          addLog('CAST: ${card.name} invigorated ${target.name} (+120 HP, +40 Shield).');
          dispatchAction(SpatialActionEvent(
            id: 'card_${currentTick}_vital_mend',
            attackerId: 'vital_wellspring',
            attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'INFUSED VITAE',
            skillName: card.name,
            targetId: target.id,
            targetName: target.name,
            damage: 0,
            isHeal: true,
            isPlayerAttacker: true,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      }
    } else if (card.id == 'sanguine_siphon' ||
        card.id == 'siphon_vitality' ||
        card.id == 'rend_flesh' ||
        card.id == 'exsanguinating_strike') {
      // Sanguine Siphon / Siphon Vitality / Rend Flesh / Exsanguinating Strike:
      // Drains HP from enemy, applies 3 Bleed stacks, and heals lowest ally
      final target = targetUnit ??
          enemyUnits
              .where((u) => (u.id == 'gorgoroth_boss' || u.archetype == UnitArchetype.colossusBehemoth) && u.isAlive)
              .firstOrNull ??
          enemyUnits.where((u) => u.isAlive).firstOrNull;

      if (target != null) {
        final baseRaw = card.id == 'exsanguinating_strike' ? (105 + target.bleedStacks * 25) : 85;
        final dmg = target.takeDamage(baseRaw, isPhysical: false);
        target.bleedStacks += 3;

        // Heal lowest living player ally for 100% of damage dealt
        final livingAllies = playerUnits.where((u) => u.isAlive).toList()..sort((a, b) => a.hp.compareTo(b.hp));
        final lowestAlly = livingAllies.firstOrNull;
        if (lowestAlly != null) {
          final int beforeHp = lowestAlly.hp;
          lowestAlly.hp = min(lowestAlly.maxHp, lowestAlly.hp + dmg);
          _recordUnitHealing(_primarySculptorId, lowestAlly.hp - beforeHp);
          addLog('  Siphon Transfusion: Restored $dmg HP to ${lowestAlly.name} (${lowestAlly.hp}/${lowestAlly.maxHp}).');
        }

        lastBannerMessage = '🩸 ${card.name.toUpperCase()}: Drained $dmg HP from ${target.name} & applied 3 Bleed stacks!';
        addLog('CAST: ${card.name} drained $dmg HP from ${target.name} and healed ${lowestAlly?.name ?? "ally"}.');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_siphon',
          attackerId: 'sanguine_blade',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SANGUINE BLADE',
          skillName: card.name,
          targetId: target.id,
          targetName: target.name,
          damage: dmg,
          bleedStacks: 3,
          isCrit: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.singleTarget,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));

        if (lowestAlly != null) {
          dispatchAction(SpatialActionEvent(
            id: 'card_${currentTick}_siphon_heal',
            attackerId: 'sanguine_blade',
            attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SANGUINE BLADE',
            skillName: 'Siphon Transfusion',
            targetId: lowestAlly.id,
            targetName: lowestAlly.name,
            damage: dmg,
            isHeal: true,
            isPlayerAttacker: true,
            pattern: TargetPattern.singleTarget,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      }
    } else if (card.id == 'vitae_eruption' ||
        card.id == 'feast_of_ruin' ||
        card.id == 'retributive_stride' ||
        card.id == 'disrupting_cleave' ||
        card.id == 'blood_boil') {
      // Vitae Eruption / Feast of Ruin / Retributive Stride / Disrupting Cleave / Blood Boil:
      // Bloodnova across entire enemy frontline row: 120 DMG + 20 bonus damage per bleed stack!
      int totalDmg = 0;
      int enemiesHit = 0;
      final frontEnemies = enemyUnits.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0)).toList();
      final affectedEnemies = frontEnemies.isNotEmpty ? frontEnemies : enemyUnits.where((u) => u.isAlive).toList();

      final Map<String, int> eruptionHits = {};
      for (final enemy in affectedEnemies) {
        final int bleedBonus = enemy.bleedStacks * 20;
        final int rawHit = 120 + bleedBonus;
        final dmg = enemy.takeDamage(rawHit, isPhysical: false);
        if (card.id == 'disrupting_cleave') {
          enemy.currentAp = max(0, enemy.currentAp - 2500);
          enemy.pendingIntent = null;
        } else if (card.id == 'blood_boil') {
          enemy.burnDuration = max(enemy.burnDuration, 90);
        }
        totalDmg += dmg;
        enemiesHit++;
        eruptionHits[enemy.id] = dmg;
        addLog('  ${card.name}: ${enemy.name} struck for $dmg DMG (Base 120 + $bleedBonus Bleed Detonation)!');
      }

      if (card.id == 'feast_of_ruin' || card.id == 'retributive_stride') {
        for (final ally in playerUnits.where((u) => u.isAlive)) {
          final int beforeHp = ally.hp;
          ally.hp = min(ally.maxHp, ally.hp + 35);
          ally.aegisShield += 25; ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitHealing(_primarySculptorId, ally.hp - beforeHp);
          _recordUnitShielding(_primarySculptorId, 25);
        }
      }

      final primary = affectedEnemies.firstOrNull ?? enemyUnits.first;
      final primaryDmg = eruptionHits.remove(primary.id) ?? totalDmg;
      lastBannerMessage = '💥 ${card.name.toUpperCase()}: Detonated $totalDmg total damage across $enemiesHit frontline enemies!';
      addLog('APEX NOVA: ${card.name} cleaved through enemy line for $totalDmg total DMG.');

      dispatchAction(SpatialActionEvent(
        id: 'card_${currentTick}_vitae_eruption',
        attackerId: 'sanguine_blade',
        attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'SANGUINE BLADE',
        skillName: card.name,
        targetId: primary.id,
        targetName: primary.name,
        damage: primaryDmg,
        isCrit: true,
        isPlayerAttacker: true,
        pattern: TargetPattern.horizontalRowScythe,
        secondaryTargetHits: eruptionHits,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } else if (card.id == 'solar_aegis') {
      final recipient = targetUnit ??
          playerUnits.where((u) => u.isAlive && u.currentDepth == RowDepth.front).firstOrNull ??
          playerUnits.where((u) => u.isAlive).firstOrNull;
      if (recipient != null) {
        final shieldGain = (400 * (commandService?.potencyMultiplier ?? 1.0)).round();
        recipient.aegisShield += shieldGain;
        recipient.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(_primarySculptorId, shieldGain);
        recipient.bleedStacks = 0;
        recipient.poisonStacks = 0;
        recipient.burnDuration = 0;
        lastBannerMessage = '☀️ SOLAR AEGIS: +$shieldGain Aegis Shield & Debuffs Cleansed on ${recipient.name}!';
        addLog('CAST: Solar Aegis warded ${recipient.name} (+$shieldGain Shield, cleansed all debuffs)!');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_solar_aegis',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: recipient.id,
          targetName: recipient.name,
          damage: 0,
          isHeal: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'purging_light') {
      final target = targetUnit ??
          enemyUnits.where((u) => u.isAlive).firstOrNull;
      if (target != null) {
        final baseHoly = (250 * (commandService?.potencyMultiplier ?? 1.0)).round();
        final armorTrue = (target.armor * 0.50).round();
        final totalDmg = target.takeDamage(baseHoly, isPhysical: false) + armorTrue;
        if (armorTrue > 0) target.hp = max(0, target.hp - armorTrue);
        lastBannerMessage = '☀️ PURGING LIGHT: $totalDmg Holy & True DMG to ${target.name}!';
        addLog('CAST: Purging Light pierced ${target.name} for $totalDmg DMG ($baseHoly Holy + $armorTrue True DMG)!');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_purging_light',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: target.id,
          targetName: target.name,
          damage: totalDmg,
          isCrit: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'dawn_resurgence') {
      if (isTerminalCollapseActive) {
        lastBannerMessage = '⚠️ TERMINAL COLLAPSE: Revives are locked!';
        addLog('CAST FAILED: Dawn Resurgence cannot pierce the Ashen Miasma during Terminal Collapse!');
        return false;
      }
      final fallen = playerUnits.where((u) => !u.isAlive).firstOrNull;
      if (fallen != null) {
        final revivedHp = (fallen.maxHp * 0.50).round();
        fallen.hp = revivedHp;
        fallen.aegisShield += 30;
        fallen.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitHealing(_primarySculptorId, revivedHp);
        _recordUnitShielding(_primarySculptorId, 30);
        for (final ally in playerUnits.where((u) => u.isAlive && u.currentDepth == RowDepth.front)) {
          ally.armor += 30;
        }
        lastBannerMessage = '☀️ DAWN RESURGENCE: ${fallen.name} REVIVED with $revivedHp HP (+30 Vanguard Armor)!';
        addLog('CAST: Dawn Resurgence revives ${fallen.name} (+$revivedHp HP) and reinforces the frontline!');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_dawn_resurgence',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: fallen.id,
          targetName: fallen.name,
          damage: 0,
          isHeal: true,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    } else if (card.id == 'hallowed_ground') {
      int buffed = 0;
      for (final ally in playerUnits.where((u) => u.isAlive && u.currentDepth == RowDepth.front)) {
        final armorGain = (ally.armor * 0.25).round();
        ally.armor += max(15, armorGain);
        ally.aegisShield += 25;
        ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
        _recordUnitShielding(_primarySculptorId, 25);
        buffed++;
      }
      lastBannerMessage = '☀️ HALLOWED GROUND: Consecrated $buffed Frontline Allies (+25% Armor & +25 Aegis)!';
      addLog('CAST: Hallowed Ground sanctified $buffed Vanguard allies (+25% Armor, +25 Aegis Barrier)!');

      dispatchAction(SpatialActionEvent(
        id: 'card_${currentTick}_hallowed_ground',
        attackerId: 'player_valeria',
        attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
        skillName: card.name,
        targetId: 'frontline_row',
        targetName: 'Frontline Sanctum',
        damage: 0,
        isHeal: true,
        isPlayerAttacker: true,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      ));
    } else if (card.id == 'retributive_stride') {
      int totalDmg = 0;
      final livingVanguard = playerUnits.where((u) => u.isAlive && u.currentDepth == RowDepth.front).toList();
      final target = targetUnit ?? enemyUnits.where((u) => u.isAlive).firstOrNull;
      if (target != null && livingVanguard.isNotEmpty) {
        for (final v in livingVanguard) {
          totalDmg += (v.effectiveAttack * 0.75).round();
        }
        final dmgTaken = target.takeDamage(totalDmg);
        lastBannerMessage = '⚔️ RETRIBUTIVE STRIDE: Vanguard counter-strike deals $dmgTaken DMG to ${target.name}!';
        addLog('CAST: Retributive Stride triggered $dmgTaken physical damage on ${target.name}.');

        dispatchAction(SpatialActionEvent(
          id: 'card_${currentTick}_retributive_stride',
          attackerId: 'player_valeria',
          attackerName: commandService?.currentProfile.name.toUpperCase() ?? 'VALERIA',
          skillName: card.name,
          targetId: target.id,
          targetName: target.name,
          damage: dmgTaken,
          isPlayerAttacker: true,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
    }

    // Check if casting this card cleared the current wave and remaining waves exist
    advanceToNextWaveIfPending();

    notifyListeners();
    return true;
  }

  /// Ultimate Burst Resolution: Player manually drags charged unit mini-slate onto grid target
  bool castUltimate(String unitId, {CombatUnitState? targetUnit, int? targetCol, int? targetRow}) {
    if (isPreBattlePhase) {
      addLog('Cannot cast Ultimate Burst during Deployment Phase! Start battle first.');
      lastBannerMessage = '⚠️ DEPLOYMENT PHASE: Initiate battle before unleashing Ultimates!';
      notifyListeners();
      return false;
    }
    final unit = playerUnits.where((u) => u.id == unitId && u.isAlive).firstOrNull;
    if (unit == null || !unit.isUltimateReady) {
      addLog('${unit?.name ?? "Unit"} Ultimate is not fully charged!');
      return false;
    }

    unit.ultimateGauge = 0;
    unit.ultimateCooldown = 3; // 3-turn cooldown after unleash

    switch (unit.id) {
      case 'lady_valeria':
        // Wrath of the Dawnbound: Solar pillar crashes down for 240 Radiant DMG,
        // shatters Slag Carapace, and fortifies Frontline allies with +30 Armor
        final col = targetCol ?? targetUnit?.occupiedNodes.firstOrNull?.column ?? 1;
        int totalHits = 0;
        for (int r = 0; r <= 2; r++) {
          final enemy = enemyUnits.where((u) => u.isAlive && u.occupies(col, r)).firstOrNull;
          if (enemy != null) {
            enemy.isSlagCarapaceActive = false; // Shatter
            final dmg = enemy.takeDamage(240);
            totalHits++;
            addLog('WRATH OF DAWNBOUND: Solar pillar smote ${enemy.name} for $dmg Radiant DMG (Carapace Shattered)!');
          }
        }
        for (final ally in playerUnits.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0))) {
          ally.armor = min(ally.maxArmor + 40, ally.armor + 30);
          addLog('  Dawnbound Ward: Fortified ${ally.name} with +30 Armor ($totalHits enemies smitten)!');
        }
        lastBannerMessage = '☀️ WRATH OF THE DAWNBOUND: Solar Pillar incinerated Col ${col + 1} & granted Frontline +30 Armor!';
        dispatchAction(SpatialActionEvent(
          id: 'ult_${currentTick}_valeria',
          attackerId: unit.id,
          attackerName: unit.name,
          skillName: 'Wrath of the Dawnbound',
          targetId: enemyUnits.first.id,
          targetName: enemyUnits.first.name,
          damage: 240,
          isCrit: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.piercingColumnSkewer,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
        break;

      case 'iron_footman':
        // Unbreakable Phalanx: Slams tower shield into earth, granting +60 Aegis Barrier
        // to all allies in Row 0 for 4s
        final alliesInRow = playerUnits.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0)).toList();
        for (final ally in alliesInRow) {
          ally.aegisShield += 60; ally.shieldAppliedMs = DateTime.now().millisecondsSinceEpoch;
          _recordUnitShielding(unit.id, 60);
          ally.armor = min(ally.maxArmor + 30, ally.armor + 25);
          addLog('UNBREAKABLE PHALANX: ${ally.name} warded with +60 Aegis Barrier & +25 Armor!');
        }
        lastBannerMessage = '🛡️ UNBREAKABLE PHALANX: Iron Footman warded Frontline with +60 Aegis Barrier!';
        dispatchAction(SpatialActionEvent(
          id: 'ult_${currentTick}_footman',
          attackerId: unit.id,
          attackerName: unit.name,
          skillName: 'Unbreakable Phalanx',
          targetId: alliesInRow.isNotEmpty ? alliesInRow.first.id : unit.id,
          targetName: alliesInRow.isNotEmpty ? alliesInRow.first.name : unit.name,
          damage: 0,
          isHeal: true,
          isPlayerAttacker: true,
          pattern: TargetPattern.horizontalRowScythe,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ));
        break;

      case 'sanguine_blade':
        // Crimson Evisceration: Strikes target for 280 DMG + detonates all Bleed stacks
        final target = targetUnit ??
            enemyUnits.where((u) => u.id == 'gorgoroth_boss' && u.isAlive).firstOrNull ??
            enemyUnits.where((u) => u.isAlive).firstOrNull;
        if (target != null) {
          final int bonusBleedDmg = target.bleedStacks * 35;
          final int totalRawDmg = 280 + bonusBleedDmg;
          final dmg = target.takeDamage(totalRawDmg);
          final oldBleed = target.bleedStacks;
          target.bleedStacks = 0; // Detonated
          addLog('CRIMSON EVISCERATION: Sanguine Blade detonated $oldBleed Bleed stacks on ${target.name} for $dmg Total DMG!');
          lastBannerMessage = '🩸 CRIMSON EVISCERATION: $dmg DMG ($oldBleed Bleed Stacks Detonated)!';
          dispatchAction(SpatialActionEvent(
            id: 'ult_${currentTick}_sanguine',
            attackerId: unit.id,
            attackerName: unit.name,
            skillName: 'Crimson Evisceration',
            targetId: target.id,
            targetName: target.name,
            damage: dmg,
            isCrit: true,
            isPlayerAttacker: true,
            pattern: TargetPattern.singleTarget,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
        break;

      case 'sun_smith':
        // Solar Crucible Ignition: Calls down an alchemical solar beam dealing 180 Fire DMG
        // and igniting enemies with 90-tick (3s) Burn
        final target = targetUnit ??
            enemyUnits.where((u) => u.id == 'gorgoroth_boss' && u.isAlive).firstOrNull ??
            enemyUnits.where((u) => u.isAlive).firstOrNull;
        if (target != null) {
          final dmg = target.takeDamage(180);
          target.burnDuration = max(target.burnDuration, 90);
          addLog('SOLAR CRUCIBLE: Incinerated ${target.name} for $dmg DMG & 3s Burn hazard!');
          for (final splash in enemyUnits.where((u) => u.isAlive && u.id != target.id)) {
            final sDmg = splash.takeDamage(80);
            splash.burnDuration = max(splash.burnDuration, 90);
            addLog('  Crucible Ignition: ${splash.name} suffered $sDmg Burn damage.');
          }
          lastBannerMessage = '🔥 SOLAR CRUCIBLE IGNITION: Incinerated enemies for $dmg DMG & 3s Hazard!';
          dispatchAction(SpatialActionEvent(
            id: 'ult_${currentTick}_sunsmith',
            attackerId: unit.id,
            attackerName: unit.name,
            skillName: 'Solar Crucible Ignition',
            targetId: target.id,
            targetName: target.name,
            damage: dmg,
            isCrit: true,
            isPlayerAttacker: true,
            pattern: TargetPattern.stAshlarCross,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
        break;

      default:
        // Universal Archetype Fallback Ultimate Burst for campaign party units:
        if (unit.archetype == UnitArchetype.vanguardMelee) {
          // Vanguard Colossus Cleave: 220 DMG + 30 Armor to Frontline allies
          final target = targetUnit ?? enemyUnits.where((u) => u.isAlive).firstOrNull;
          if (target != null) {
            final dmg = target.takeDamage((unit.effectiveAttack * 2.2).round(), isPhysical: true);
            for (final ally in playerUnits.where((u) => u.isAlive && u.occupiedNodes.any((n) => n.row == 0))) {
              ally.armor = min(ally.maxArmor + 35, ally.armor + 25);
            }
            addLog('${unit.name} unleashes Sovereign Cleave for $dmg DMG!');
            lastBannerMessage = '⚔️ SOVEREIGN CLEAVE: ${unit.name} dealt $dmg DMG & reinforced Frontline!';
            dispatchAction(SpatialActionEvent(
              id: 'ult_${currentTick}_${unit.id}',
              attackerId: unit.id,
              attackerName: unit.name,
              skillName: 'Sovereign Cleave',
              targetId: target.id,
              targetName: target.name,
              damage: dmg,
              isCrit: true,
              isPlayerAttacker: true,
              pattern: TargetPattern.horizontalRowScythe,
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            ));
          }
        } else if (unit.archetype == UnitArchetype.reachMidline) {
          // Skirmisher / Marksman Deadeye Execution: 260 DMG + 3 Bleed
          final target = targetUnit ?? enemyUnits.where((u) => u.isAlive).firstOrNull;
          if (target != null) {
            final dmg = target.takeDamage((unit.effectiveAttack * 2.4).round(), isPhysical: true);
            target.bleedStacks += 3;
            addLog('${unit.name} unleashes Deadeye Execution for $dmg DMG & 3 Bleed stacks!');
            lastBannerMessage = '🎯 DEADEYE EXECUTION: ${unit.name} dealt $dmg CRIT & applied 3 Bleed!';
            dispatchAction(SpatialActionEvent(
              id: 'ult_${currentTick}_${unit.id}',
              attackerId: unit.id,
              attackerName: unit.name,
              skillName: 'Deadeye Execution',
              targetId: target.id,
              targetName: target.name,
              damage: dmg,
              bleedStacks: 3,
              isCrit: true,
              isPlayerAttacker: true,
              pattern: TargetPattern.singleTarget,
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            ));
          }
        } else {
          // Caster Celestial Burst: 200 Magic DMG across enemies + heals allies
          final target = targetUnit ?? enemyUnits.where((u) => u.isAlive).firstOrNull;
          if (target != null) {
            final dmg = target.takeDamage((unit.effectiveAttack * 2.0).round(), isPhysical: false);
            for (final ally in playerUnits.where((u) => u.isAlive)) {
              ally.hp = min(ally.maxHp, ally.hp + 60);
            }
            addLog('${unit.name} unleashes Celestial Surge for $dmg DMG & heals squad for 60 HP!');
            lastBannerMessage = '✨ CELESTIAL SURGE: ${unit.name} dealt $dmg DMG & restored squad HP!';
            dispatchAction(SpatialActionEvent(
              id: 'ult_${currentTick}_${unit.id}',
              attackerId: unit.id,
              attackerName: unit.name,
              skillName: 'Celestial Surge',
              targetId: target.id,
              targetName: target.name,
              damage: dmg,
              isCrit: true,
              isPlayerAttacker: true,
              pattern: TargetPattern.stAshlarCross,
              timestampMs: DateTime.now().millisecondsSinceEpoch,
            ));
          }
        }
        break;
    }

    // Check if this Ultimate cleared the current enemy wave and remaining waves exist
    advanceToNextWaveIfPending();

    notifyListeners();
    return true;
  }
}

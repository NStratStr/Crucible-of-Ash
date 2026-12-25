import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/combat_math.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';

class WorldBossDamageTier {
  final String id;
  final String label;
  final int minDamage;
  final Color color;
  final int guaranteedGold;
  final int guaranteedOre;
  final int guaranteedSigils;
  final int guaranteedCatalysts;
  final double poolBonusChance; // 0.0..1.0 chance to win an extra item from the loot pool
  final String poolSummary;

  const WorldBossDamageTier({
    required this.id,
    required this.label,
    required this.minDamage,
    required this.color,
    required this.guaranteedGold,
    required this.guaranteedOre,
    this.guaranteedSigils = 0,
    this.guaranteedCatalysts = 0,
    required this.poolBonusChance,
    required this.poolSummary,
  });
}

class WorldBossPayout {
  final WorldBossDamageTier tier;
  final int damageDealt;
  final bool isNewBest;
  final bool isPracticeRun;
  final int gold;
  final int ore;
  final int sigils;
  final int catalysts;
  final int familiarCores;
  final RelicRarity? bonusRelicRarity;
  final String bonusItemLabel;

  const WorldBossPayout({
    required this.tier,
    required this.damageDealt,
    required this.isNewBest,
    required this.isPracticeRun,
    required this.gold,
    required this.ore,
    required this.sigils,
    required this.catalysts,
    required this.familiarCores,
    this.bonusRelicRarity,
    required this.bonusItemLabel,
  });
}

/// Manages the daily World Boss damage trial:
/// - Everyone ALWAYS receives their reached tier's guaranteed reward (Bronze minimum).
/// - Higher damage tiers unlock bigger guarantees AND higher odds at the bonus loot pool.
/// - Daily rewarded attempts are capped at 2/day; players can still practice anytime after.
class WorldBossService {
  WorldBossService._();
  static final WorldBossService instance = WorldBossService._();
  factory WorldBossService() => instance;

  static const int maxDailyRewards = 2;
  static const int bossMaxHp = 500000;
  static const String bossName = 'Gorgoroth, the World-Eater';

  static const String _keyDate = 'world_boss_date_v1';
  static const String _keyAttemptsUsed = 'world_boss_attempts_v1';
  static const String _keyBestDamage = 'world_boss_best_dmg_v1';
  static const String _keyDailyDamage = 'world_boss_daily_dmg_v1';

  String _lastDate = '';
  int _attemptsUsed = 0;
  int _bestDamage = 0;
  int _dailyDamage = 0;
  bool _initialized = false;

  static const List<WorldBossDamageTier> tiers = [
    WorldBossDamageTier(
      id: 'bronze',
      label: 'BRONZE',
      minDamage: 0,
      color: Color(0xFFCD7F32),
      guaranteedGold: 120,
      guaranteedOre: 20,
      poolBonusChance: 0.20,
      poolSummary: '20% pool: Sigil, Catalyst, or Rare Relic',
    ),
    WorldBossDamageTier(
      id: 'silver',
      label: 'SILVER',
      minDamage: 2000,
      color: Color(0xFFB0BEC5),
      guaranteedGold: 240,
      guaranteedOre: 40,
      guaranteedCatalysts: 1,
      poolBonusChance: 0.40,
      poolSummary: '40% pool: Sigil, Familiar Core, or Rare Relic',
    ),
    WorldBossDamageTier(
      id: 'gold',
      label: 'GOLD',
      minDamage: 5000,
      color: Color(0xFFFFD54F),
      guaranteedGold: 400,
      guaranteedOre: 65,
      guaranteedSigils: 1,
      poolBonusChance: 0.65,
      poolSummary: '65% pool: 2 Catalysts, Core, or Epic Relic',
    ),
    WorldBossDamageTier(
      id: 'obsidian',
      label: 'OBSIDIAN',
      minDamage: 10000,
      color: Color(0xFFBA68C8),
      guaranteedGold: 650,
      guaranteedOre: 100,
      guaranteedSigils: 1,
      guaranteedCatalysts: 1,
      poolBonusChance: 0.85,
      poolSummary: '85% pool: 2 Cores, Epic or Legendary Relic',
    ),
    WorldBossDamageTier(
      id: 'mythic',
      label: 'MYTHIC',
      minDamage: 20000,
      color: Color(0xFFFF5252),
      guaranteedGold: 1000,
      guaranteedOre: 150,
      guaranteedSigils: 2,
      guaranteedCatalysts: 2,
      poolBonusChance: 1.0,
      poolSummary: '100% pool: Legendary Relic or 3 Cores',
    ),
  ];

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  void _rolloverIfNeeded() {
    final today = _todayString();
    if (_lastDate != today) {
      _lastDate = today;
      _attemptsUsed = 0;
      _dailyDamage = 0;
      if (_initialized) {
        _persist();
      }
    }
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastDate = prefs.getString(_keyDate) ?? '';
      _attemptsUsed = prefs.getInt(_keyAttemptsUsed) ?? 0;
      _bestDamage = prefs.getInt(_keyBestDamage) ?? 0;
      _dailyDamage = prefs.getInt(_keyDailyDamage) ?? 0;
      _initialized = true;
      _rolloverIfNeeded();
    } catch (_) {}
  }

  Future<void> _persist() async {
    if (!_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyDate, _lastDate);
      await prefs.setInt(_keyAttemptsUsed, _attemptsUsed);
      await prefs.setInt(_keyBestDamage, _bestDamage);
      await prefs.setInt(_keyDailyDamage, _dailyDamage);
    } catch (_) {}
  }

  int get attemptsRemaining {
    _rolloverIfNeeded();
    return (maxDailyRewards - _attemptsUsed).clamp(0, maxDailyRewards);
  }

  int get bestDamage => _bestDamage;

  int get dailyDamage {
    _rolloverIfNeeded();
    return _dailyDamage;
  }

  void resetForTesting() {
    _lastDate = _todayString();
    _attemptsUsed = 0;
    _bestDamage = 0;
    _dailyDamage = 0;
    _initialized = false;
  }

  /// Resolves the highest unlocked Damage Tier for a given single-run damage value.
  /// Always returns at least Bronze so every attempt grants something.
  static WorldBossDamageTier tierForDamage(int damage) {
    WorldBossDamageTier best = tiers.first;
    for (final t in tiers) {
      if (damage >= t.minDamage) best = t;
    }
    return best;
  }

  /// Records a World Boss attempt and rolls the guaranteed + bonus pool reward.
  WorldBossPayout resolveAttempt(int damageDealt, {Random? rng}) {
    _rolloverIfNeeded();
    final r = rng ?? Random();
    final safeDmg = max(0, damageDealt);
    final tier = tierForDamage(safeDmg);
    final bool isNewBest = safeDmg > _bestDamage;
    if (isNewBest) _bestDamage = safeDmg;
    _dailyDamage += safeDmg;

    final bool isPractice = _attemptsUsed >= maxDailyRewards;
    if (isPractice) {
      _persist();
      return WorldBossPayout(
        tier: tier,
        damageDealt: safeDmg,
        isNewBest: isNewBest,
        isPracticeRun: true,
        gold: 0,
        ore: 0,
        sigils: 0,
        catalysts: 0,
        familiarCores: 0,
        bonusItemLabel: 'Practice run (2/2 daily rewards claimed)',
      );
    }

    _attemptsUsed++;
    int gold = tier.guaranteedGold;
    int ore = tier.guaranteedOre;
    int sigils = tier.guaranteedSigils;
    int catalysts = tier.guaranteedCatalysts;
    int familiarCores = 0;
    RelicRarity? bonusRelicRarity;
    String bonusItemLabel = '';

    final bool wonPoolRoll = r.nextDouble() < tier.poolBonusChance;
    if (wonPoolRoll) {
      final int pick = r.nextInt(3);
      switch (tier.id) {
        case 'mythic':
          if (pick == 0) {
            familiarCores += 3;
            bonusItemLabel = '+3 Familiar Cores (Pool)';
          } else {
            bonusRelicRarity = RelicRarity.legendary;
            bonusItemLabel = 'Legendary Relic (Pool)';
          }
          break;
        case 'obsidian':
          if (pick == 0) {
            familiarCores += 2;
            bonusItemLabel = '+2 Familiar Cores (Pool)';
          } else if (pick == 1) {
            bonusRelicRarity = RelicRarity.legendary;
            bonusItemLabel = 'Legendary Relic (Pool)';
          } else {
            bonusRelicRarity = RelicRarity.epic;
            bonusItemLabel = 'Epic Relic (Pool)';
          }
          break;
        case 'gold':
          if (pick == 0) {
            catalysts += 2;
            bonusItemLabel = '+2 Catalysts (Pool)';
          } else if (pick == 1) {
            familiarCores += 1;
            bonusItemLabel = '+1 Familiar Core (Pool)';
          } else {
            bonusRelicRarity = RelicRarity.epic;
            bonusItemLabel = 'Epic Relic (Pool)';
          }
          break;
        case 'silver':
          if (pick == 0) {
            sigils += 1;
            bonusItemLabel = '+1 Sigil (Pool)';
          } else if (pick == 1) {
            familiarCores += 1;
            bonusItemLabel = '+1 Familiar Core (Pool)';
          } else {
            bonusRelicRarity = RelicRarity.rare;
            bonusItemLabel = 'Rare Relic (Pool)';
          }
          break;
        case 'bronze':
        default:
          if (pick == 0) {
            sigils += 1;
            bonusItemLabel = '+1 Sigil (Pool)';
          } else if (pick == 1) {
            catalysts += 1;
            bonusItemLabel = '+1 Catalyst (Pool)';
          } else {
            bonusRelicRarity = RelicRarity.rare;
            bonusItemLabel = 'Rare Relic (Pool)';
          }
          break;
      }
    }

    _persist();
    return WorldBossPayout(
      tier: tier,
      damageDealt: safeDmg,
      isNewBest: isNewBest,
      isPracticeRun: false,
      gold: gold,
      ore: ore,
      sigils: sigils,
      catalysts: catalysts,
      familiarCores: familiarCores,
      bonusRelicRarity: bonusRelicRarity,
      bonusItemLabel: bonusItemLabel,
    );
  }

  /// Creates the high-HP World Boss raid encounter enemy.
  static UnitEntity buildWorldBossEnemy({int sculptorLevel = 1}) {
    final int lv = max(5, sculptorLevel + 4);
    final int scaledAtk = 140 + (sculptorLevel * 12);
    final int scaledDef = 120 + (sculptorLevel * 8);
    return UnitEntity(
      id: 'world_boss_gorgoroth',
      speciesId: 'gorgoroth_flayed',
      name: bossName,
      customAvatarAsset: 'assets/images/gorgoroth_the_flayed.png',
      generation: 5,
      rarity: UnitRarity.legendary,
      archetype: Archetype.juggernaut,
      slot: FormationSlot.front1,
      level: lv,
      maxLevel: 50,
      currentHp: bossMaxHp,
      maxHp: bossMaxHp,
      attack: scaledAtk,
      defense: scaledDef,
      speed: 96,
      critRate: 0.16,
      nativeTraitId: 'blood_sovereign',
      lineageAncestors: const ['Primordial Titan', 'Gorgoroth'],
    );
  }
}

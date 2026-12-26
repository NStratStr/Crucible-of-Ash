import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/combat_math.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';
import '../persistence/cloud_auth_service.dart';

class WorldBossDefinition {
  final String id;
  final String name;
  final String speciesId;
  final String titleTag;
  final String affixLabel;
  final String weaknessLabel;
  final String avatarAsset;
  final String backdropAsset;
  final String nativeTraitId;
  final Color accentColor;
  final double atkScale;
  final double defScale;
  final int speed;

  const WorldBossDefinition({
    required this.id,
    required this.name,
    required this.speciesId,
    required this.titleTag,
    required this.affixLabel,
    required this.weaknessLabel,
    required this.avatarAsset,
    required this.backdropAsset,
    required this.nativeTraitId,
    required this.accentColor,
    this.atkScale = 1.0,
    this.defScale = 1.0,
    this.speed = 96,
  });
}

class WorldBossLeaderboardEntry {
  final String playerName;
  final String bossId;
  final int damage;
  final String tierLabel;
  final bool isCurrentUser;

  const WorldBossLeaderboardEntry({
    required this.playerName,
    required this.bossId,
    required this.damage,
    required this.tierLabel,
    this.isCurrentUser = false,
  });
}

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
  static const int raidDurationSeconds = 90;
  static const int bossMaxHp = 500000;
  static const String bossName = 'Ignis-Mortis, the Ashen World-Eater';

  static const List<WorldBossDefinition> rotation = [
    WorldBossDefinition(
      id: 'ashen_pyre',
      name: 'Ignis-Mortis (Pyre Aspect)',
      speciesId: 'ashen_world_titan',
      titleTag: 'PYRE WORLD TITAN',
      affixLabel: 'Molten Furnace: High Armor & Cataclysmic Pyre AoE',
      weaknessLabel: 'Best: Interrupts, Bleed & Sustain',
      avatarAsset: 'assets/images/ashen_world_titan.png',
      backdropAsset: 'assets/images/backgrounds/battlefield_ashen_throne.jpg',
      nativeTraitId: 'blood_sovereign',
      accentColor: Color(0xFFFF6D00),
      atkScale: 1.0,
      defScale: 1.0,
      speed: 96,
    ),
    WorldBossDefinition(
      id: 'blighted_marrow',
      name: 'Ignis-Mortis (Marrow Aspect)',
      speciesId: 'ashen_world_titan',
      titleTag: 'BLIGHT WORLD TITAN',
      affixLabel: 'Miasma Furnace: Fast strikes & Plague Cataclysm',
      weaknessLabel: 'Best: Cleanse, Shield & Burst Crits',
      avatarAsset: 'assets/images/ashen_world_titan.png',
      backdropAsset: 'assets/images/backgrounds/battlefield_abyssal_rift.jpg',
      nativeTraitId: 'plague_hex',
      accentColor: Color(0xFF69F0AE),
      atkScale: 1.08,
      defScale: 0.90,
      speed: 108,
    ),
    WorldBossDefinition(
      id: 'abyssal_eclipse',
      name: 'Ignis-Mortis (Eclipse Aspect)',
      speciesId: 'ashen_world_titan',
      titleTag: 'ECLIPSE WORLD TITAN',
      affixLabel: 'Void Furnace: High speed & Abyssal Soul Rift',
      weaknessLabel: 'Best: Solar Ultimates & Single-Target DPS',
      avatarAsset: 'assets/images/ashen_world_titan.png',
      backdropAsset: 'assets/images/backgrounds/battlefield_sunken_necropolis.jpg',
      nativeTraitId: 'plague_hex',
      accentColor: Color(0xFFBA68C8),
      atkScale: 0.96,
      defScale: 1.06,
      speed: 112,
    ),
  ];

  /// Returns the rotating World Boss for [date] (defaults to today).
  static WorldBossDefinition bossForDate([DateTime? date]) {
    final d = date ?? DateTime.now();
    final dayIndex = d.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    return rotation[dayIndex.abs() % rotation.length];
  }

  static WorldBossDefinition get activeBoss => bossForDate();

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
      minDamage: 3500,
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
      minDamage: 8500,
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
      minDamage: 18000,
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
      minDamage: 35000,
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

  /// Submits the player's best World Boss damage to Firestore when signed in.
  /// Silently no-ops offline or in unit tests where Firebase is unavailable.
  Future<bool> submitLeaderboardScore({
    required int damage,
    WorldBossDefinition? boss,
  }) async {
    try {
      if (Firebase.apps.isEmpty) return false;
      final auth = CloudAuthService();
      final user = auth.currentUser;
      if (user == null) return false;
      final b = boss ?? activeBoss;
      final tier = tierForDamage(damage);
      final docRef = FirebaseFirestore.instance
          .collection('world_boss_leaderboard')
          .doc('${b.id}_${user.uid}');
      await docRef.set({
        'uid': user.uid,
        'playerName': auth.userIdentifier,
        'bossId': b.id,
        'damage': damage,
        'tierLabel': tier.label,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Fetches the top World Boss scores from Firestore for [boss].
  /// Returns a graceful local entry if offline or Firebase is unavailable.
  Future<List<WorldBossLeaderboardEntry>> fetchTopScores({
    WorldBossDefinition? boss,
    int limit = 5,
  }) async {
    final b = boss ?? activeBoss;
    try {
      if (Firebase.apps.isEmpty) return _localFallbackLeaderboard(b);
      final uid = CloudAuthService().currentUser?.uid;
      final snap = await FirebaseFirestore.instance
          .collection('world_boss_leaderboard')
          .where('bossId', isEqualTo: b.id)
          .orderBy('damage', descending: true)
          .limit(limit)
          .get();
      if (snap.docs.isEmpty) return _localFallbackLeaderboard(b);
      return snap.docs.map((doc) {
        final d = doc.data();
        final dmg = (d['damage'] as num?)?.toInt() ?? 0;
        return WorldBossLeaderboardEntry(
          playerName: (d['playerName'] as String?) ?? 'Alchemist',
          bossId: b.id,
          damage: dmg,
          tierLabel: (d['tierLabel'] as String?) ?? tierForDamage(dmg).label,
          isCurrentUser: uid != null && d['uid'] == uid,
        );
      }).toList();
    } catch (_) {
      return _localFallbackLeaderboard(b);
    }
  }

  List<WorldBossLeaderboardEntry> _localFallbackLeaderboard(WorldBossDefinition b) {
    if (_bestDamage <= 0) return const [];
    return [
      WorldBossLeaderboardEntry(
        playerName: CloudAuthService().userIdentifier,
        bossId: b.id,
        damage: _bestDamage,
        tierLabel: tierForDamage(_bestDamage).label,
        isCurrentUser: true,
      ),
    ];
  }

  /// Creates the high-HP World Boss raid encounter enemy for today's rotating boss.
  static UnitEntity buildWorldBossEnemy({
    int sculptorLevel = 1,
    WorldBossDefinition? boss,
  }) {
    final def = boss ?? activeBoss;
    final int lv = max(5, sculptorLevel + 4);
    final int scaledAtk = ((340 + (sculptorLevel * 48)) * def.atkScale).round();
    final int scaledDef = ((155 + (sculptorLevel * 10)) * def.defScale).round();
    return UnitEntity(
      id: 'world_boss_${def.id}',
      speciesId: def.speciesId,
      name: def.name,
      customAvatarAsset: def.avatarAsset,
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
      speed: def.speed + 12,
      critRate: 0.16,
      nativeTraitId: def.nativeTraitId,
      lineageAncestors: const ['Primordial Titan'],
    );
  }
}

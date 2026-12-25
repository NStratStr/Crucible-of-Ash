import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../core/combat_math.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';

@immutable
class RelicSalvageResult {
  final int salvagedCount;
  final int goldYield;
  final int oreYield;

  const RelicSalvageResult({
    required this.salvagedCount,
    required this.goldYield,
    required this.oreYield,
  });
}

@immutable
class AutoEquipResult {
  final int equippedCount;
  final List<RelicEntity> equippedRelics;
  final List<RelicSetType> activeSets;

  const AutoEquipResult({
    required this.equippedCount,
    required this.equippedRelics,
    required this.activeSets,
  });
}

@immutable
class UnitRelicBonuses {
  final int bonusAttack;
  final int bonusDefense;
  final int bonusHp;
  final int bonusSpeed;
  final double bonusCritRate;
  final double bonusCritDamage;
  final double bonusLifesteal;
  final double bonusArmorPenetration;
  final double bonusUltimateCharge;
  final double bonusUltimateDamage;
  final double bonusDebuffAccuracy;
  final int bonusCinderPerAttack;
  final int bonusStartingCinders;
  final double bonusAoeDamage;
  final double bonusHealShieldPotency;
  final List<RelicSetType> activeSetBonuses;

  const UnitRelicBonuses({
    this.bonusAttack = 0,
    this.bonusDefense = 0,
    this.bonusHp = 0,
    this.bonusSpeed = 0,
    this.bonusCritRate = 0.0,
    this.bonusCritDamage = 0.0,
    this.bonusLifesteal = 0.0,
    this.bonusArmorPenetration = 0.0,
    this.bonusUltimateCharge = 0.0,
    this.bonusUltimateDamage = 0.0,
    this.bonusDebuffAccuracy = 0.0,
    this.bonusCinderPerAttack = 0,
    this.bonusStartingCinders = 0,
    this.bonusAoeDamage = 0.0,
    this.bonusHealShieldPotency = 0.0,
    this.activeSetBonuses = const [],
  });
}

class RelicService extends ChangeNotifier {
  final List<RelicEntity> _relics = [];
  final Random _rng;

  RelicService({List<RelicEntity>? initialRelics, Random? rng})
      : _rng = rng ?? Random() {
    if (initialRelics != null) {
      _relics.addAll(initialRelics);
    } else {
      _relics.addAll(createStarterRelics());
    }
  }

  List<RelicEntity> get allRelics => List.unmodifiable(_relics);

  /// Overwrites the full relic collection (used for restoring saved state).
  void setAllRelics(List<RelicEntity> newRelics) {
    _relics.clear();
    _relics.addAll(newRelics);
    notifyListeners();
  }

  /// Clears all relics safely without mutating the unmodifiable view.
  void clearAllRelics() {
    _relics.clear();
    notifyListeners();
  }

  /// Updates equippedUnitId references when a unit's ID is migrated.
  void migrateEquippedUnitId(String oldUnitId, String newUnitId) {
    if (oldUnitId == newUnitId) return;
    bool changed = false;
    for (int i = 0; i < _relics.length; i++) {
      if (_relics[i].equippedUnitId == oldUnitId) {
        _relics[i] = _relics[i].copyWith(equippedUnitId: newUnitId);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  List<RelicEntity> get unequippedRelics =>
      _relics.where((r) => r.equippedUnitId == null).toList();

  List<RelicEntity> getRelicsForUnit(String unitId) =>
      _relics.where((r) => r.equippedUnitId == unitId).toList();

  /// Equips a relic onto a unit. Unequips any existing relic in that same slot on that unit.
  void equipRelic({required String relicId, required String unitId}) {
    final int relicIndex = _relics.indexWhere((r) => r.id == relicId);
    if (relicIndex == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }

    final RelicEntity relicToEquip = _relics[relicIndex];

    // Check if unit already has something in this slot
    for (int i = 0; i < _relics.length; i++) {
      if (_relics[i].equippedUnitId == unitId && _relics[i].slot == relicToEquip.slot) {
        _relics[i] = _relics[i].copyWith(clearEquipped: true);
      }
    }

    // Equip target relic
    _relics[relicIndex] = relicToEquip.copyWith(equippedUnitId: unitId);
    notifyListeners();
  }

  /// Unequips a relic
  void unequipRelic(String relicId) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx != -1) {
      _relics[idx] = _relics[idx].copyWith(clearEquipped: true);
      notifyListeners();
    }
  }

  /// Unequips all relics currently equipped on [unitId]. Returns number unequipped.
  int unequipAllForUnit(String unitId) {
    int count = 0;
    for (int i = 0; i < _relics.length; i++) {
      if (_relics[i].equippedUnitId == unitId) {
        _relics[i] = _relics[i].copyWith(clearEquipped: true);
        count++;
      }
    }
    if (count > 0) notifyListeners();
    return count;
  }

  /// Sockets a Runic Jewel into [relicId] (replacing any previous jewel, resetting to Tier 1).
  RelicEntity socketJewel({
    required String relicId,
    required RelicJewelType jewel,
  }) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }
    final updated = _relics[idx].copyWith(socketedJewel: jewel, jewelTier: 1);
    _relics[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// Upgrades a socketed Runic Jewel on [relicId] from Tier 1 -> 2 -> 3.
  RelicEntity upgradeJewelTier(String relicId) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }
    final current = _relics[idx];
    if (current.socketedJewel == null || current.jewelTier >= 3) {
      return current;
    }
    final updated = current.copyWith(jewelTier: current.jewelTier + 1);
    _relics[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// Etches a Runic Inscription / Enchantment onto [relicId] (replacing any previous inscription).
  RelicEntity etchInscription({
    required String relicId,
    required RelicInscriptionType inscription,
  }) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }
    final updated = _relics[idx].copyWith(inscription: inscription, inscriptionTier: 1);
    _relics[idx] = updated;
    notifyListeners();
    return updated;
  }

  /// Upgrades an etched Inscription on [relicId] from Tier 1 -> 2 -> 3.
  RelicEntity upgradeInscriptionTier(String relicId) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }
    final current = _relics[idx];
    if (current.inscription == null || current.inscriptionTier >= 3) {
      return current;
    }
    final updated = current.copyWith(inscriptionTier: current.inscriptionTier + 1);
    _relics[idx] = updated;
    notifyListeners();
    return updated;
  }

  final Map<String, Map<int, List<String>>> _loadoutPresets = {};

  bool hasLoadoutPreset(String unitId, int presetSlot) {
    final ids = _loadoutPresets[unitId]?[presetSlot];
    return ids != null && ids.isNotEmpty;
  }

  /// Saves the unit's currently equipped relic IDs into [presetSlot] (1 or 2).
  int saveLoadoutPreset(String unitId, int presetSlot) {
    final equippedIds = getRelicsForUnit(unitId).map((r) => r.id).toList();
    _loadoutPresets.putIfAbsent(unitId, () => {})[presetSlot] = equippedIds;
    notifyListeners();
    return equippedIds.length;
  }

  /// Applies a previously saved [presetSlot] loadout onto [unitId].
  int applyLoadoutPreset(String unitId, int presetSlot) {
    final savedIds = _loadoutPresets[unitId]?[presetSlot];
    if (savedIds == null || savedIds.isEmpty) return 0;
    unequipAllForUnit(unitId);
    int applied = 0;
    for (final id in savedIds) {
      if (_relics.any((r) => r.id == id)) {
        equipRelic(relicId: id, unitId: unitId);
        applied++;
      }
    }
    return applied;
  }

  /// Previews Gold & Cursed Ore gained by salvaging a single relic.
  static ({int gold, int ore}) previewSalvageValue(RelicEntity relic) {
    final (int baseGold, int baseOre) = switch (relic.rarity) {
      RelicRarity.common => (25, 6),
      RelicRarity.rare => (55, 14),
      RelicRarity.epic => (120, 30),
      RelicRarity.legendary => (260, 65),
    };
    return (
      gold: baseGold + (relic.upgradeLevel * 20),
      ore: baseOre + (relic.upgradeLevel * 5),
    );
  }

  /// Salvages a single unequipped relic and removes it from inventory.
  RelicSalvageResult salvageRelic(String relicId) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1 || _relics[idx].equippedUnitId != null) {
      return const RelicSalvageResult(salvagedCount: 0, goldYield: 0, oreYield: 0);
    }
    final target = _relics.removeAt(idx);
    final yieldVal = previewSalvageValue(target);
    notifyListeners();
    return RelicSalvageResult(
      salvagedCount: 1,
      goldYield: yieldVal.gold,
      oreYield: yieldVal.ore,
    );
  }

  /// Returns unequipped relics matching the batch salvage criteria without mutating state.
  List<RelicEntity> previewBatchSalvage({
    required Set<RelicRarity> rarities,
    RelicSlot? slotFilter,
    RelicSetType? setTypeFilter,
    bool excludeRefined = true,
  }) {
    if (rarities.isEmpty) return const [];
    return _relics.where((r) {
      if (r.equippedUnitId != null) return false;
      if (!RelicSlotArmature.activeSlots.contains(r.slot)) return false;
      if (!rarities.contains(r.rarity)) return false;
      if (slotFilter != null && r.slot != slotFilter) return false;
      if (setTypeFilter != null && r.setType != setTypeFilter) return false;
      if (excludeRefined && r.upgradeLevel > 0) return false;
      return true;
    }).toList();
  }

  /// Salvages all unequipped relics matching criteria in one batch.
  RelicSalvageResult batchSalvageUnequipped({
    required Set<RelicRarity> rarities,
    RelicSlot? slotFilter,
    RelicSetType? setTypeFilter,
    bool excludeRefined = true,
  }) {
    final matches = previewBatchSalvage(
      rarities: rarities,
      slotFilter: slotFilter,
      setTypeFilter: setTypeFilter,
      excludeRefined: excludeRefined,
    );
    if (matches.isEmpty) {
      return const RelicSalvageResult(salvagedCount: 0, goldYield: 0, oreYield: 0);
    }
    int totalGold = 0;
    int totalOre = 0;
    final removeIds = <String>{};
    for (final r in matches) {
      final val = previewSalvageValue(r);
      totalGold += val.gold;
      totalOre += val.ore;
      removeIds.add(r.id);
    }
    _relics.removeWhere((r) => removeIds.contains(r.id));
    notifyListeners();
    return RelicSalvageResult(
      salvagedCount: removeIds.length,
      goldYield: totalGold,
      oreYield: totalOre,
    );
  }

  /// Heuristic desirability score of a relic for a specific unit archetype/commander role.
  static double scoreRelicForUnit(RelicEntity relic, UnitEntity unit) {
    double score = (relic.totalAttack * 2.2) +
        (relic.totalDefense * 1.8) +
        (relic.totalHp * 0.35) +
        (relic.totalSpeed * 5.0) +
        (relic.totalCritRate * 320.0) +
        (relic.totalCritDamage * 140.0) +
        (relic.totalCinderPerAttack * 28.0) +
        (relic.totalAoeDamage * 260.0) +
        (relic.totalHealShieldPower * 260.0) +
        (relic.totalSubLifesteal * 220.0) +
        (relic.totalArmorPenetration * 200.0) +
        (relic.totalUltimateDamage * 150.0) +
        (relic.totalUltimateCharge * 130.0) +
        (relic.totalDebuffAccuracy * 120.0);

    if (unit.isCommander) {
      score += (relic.totalCinderPerAttack * 40.0) +
          (relic.totalAoeDamage * 180.0) +
          (relic.totalAttack * 1.0);
    }
    switch (unit.archetype) {
      case Archetype.juggernaut:
        score += (relic.totalDefense * 1.6) + (relic.totalHp * 0.35);
      case Archetype.support:
        score += (relic.totalHealShieldPower * 220.0) +
            (relic.totalHp * 0.25) +
            (relic.totalSpeed * 3.0);
      case Archetype.assassin:
      case Archetype.marksman:
      case Archetype.skirmisher:
        score += (relic.totalAttack * 1.1) +
            (relic.totalCritRate * 160.0) +
            (relic.totalCritDamage * 90.0);
      case Archetype.occultist:
        score += (relic.totalAttack * 0.9) +
            (relic.totalAoeDamage * 160.0) +
            (relic.totalDebuffAccuracy * 140.0);
    }
    return score;
  }

  static double _setRoleAffinityBonus(RelicSetType setType, UnitEntity unit) {
    if (unit.isCommander &&
        (setType == RelicSetType.cinderforged || setType == RelicSetType.pyrebound)) {
      return 80.0;
    }
    if (unit.archetype == Archetype.support && setType == RelicSetType.sanctified) {
      return 80.0;
    }
    if (unit.archetype == Archetype.juggernaut &&
        (setType == RelicSetType.ironclad || setType == RelicSetType.dreadnought)) {
      return 80.0;
    }
    return 0.0;
  }

  /// Automatically equips the highest-scoring 5-slot loadout (stats + 2/3/4/5-pc set synergies)
  /// from [unit]'s existing gear and unequipped inventory (never stealing from other units).
  AutoEquipResult autoEquipBestForUnit(UnitEntity unit) {
    final pool = [
      ...getRelicsForUnit(unit.id),
      ...unequippedRelics,
    ];

    final List<List<RelicEntity?>> slotCandidates = [];
    for (final slot in RelicSlotArmature.activeSlots) {
      final matches = pool.where((r) => r.slot == slot).toList()
        ..sort((a, b) {
          final cmp = scoreRelicForUnit(b, unit).compareTo(scoreRelicForUnit(a, unit));
          if (cmp != 0) return cmp;
          return (b.equippedUnitId == unit.id ? 1 : 0)
              .compareTo(a.equippedUnitId == unit.id ? 1 : 0);
        });
      if (matches.isEmpty) {
        slotCandidates.add([null]);
      } else {
        slotCandidates.add(matches.take(3).map<RelicEntity?>((r) => r).toList());
      }
    }

    double bestScore = -1.0;
    List<RelicEntity> bestSelection = [];

    for (final w in slotCandidates[0]) {
      for (final a in slotCandidates[1]) {
        for (final t in slotCandidates[2]) {
          for (final s in slotCandidates[3]) {
            for (final o in slotCandidates[4]) {
              final chosen = <RelicEntity>[?w, ?a, ?t, ?s, ?o];
              double totalScore = 0.0;
              final Map<RelicSetType, int> counts = {};
              for (final r in chosen) {
                totalScore += scoreRelicForUnit(r, unit);
                counts[r.setType] = (counts[r.setType] ?? 0) + 1;
              }
              for (final entry in counts.entries) {
                if (entry.value >= 2) {
                  totalScore += 110.0 + _setRoleAffinityBonus(entry.key, unit);
                }
                if (entry.value >= 3) {
                  totalScore += 80.0;
                }
                if (entry.value >= 4) {
                  totalScore += 150.0;
                }
                if (entry.value >= 5) {
                  totalScore += 220.0;
                }
              }
              if (totalScore > bestScore) {
                bestScore = totalScore;
                bestSelection = chosen;
              }
            }
          }
        }
      }
    }

    final bestIds = bestSelection.map((r) => r.id).toSet();
    bool changed = false;
    for (int i = 0; i < _relics.length; i++) {
      final r = _relics[i];
      if (r.equippedUnitId == unit.id && !bestIds.contains(r.id)) {
        _relics[i] = r.copyWith(clearEquipped: true);
        changed = true;
      } else if (bestIds.contains(r.id) && r.equippedUnitId != unit.id) {
        _relics[i] = r.copyWith(equippedUnitId: unit.id);
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }

    final updatedRelics = getRelicsForUnit(unit.id);
    final bonuses = calculateBonusesForRelics(updatedRelics);
    return AutoEquipResult(
      equippedCount: updatedRelics.length,
      equippedRelics: updatedRelics,
      activeSets: bonuses.activeSetBonuses,
    );
  }

  /// Upgrades / Refines an existing relic (+1 to +10 per GDD §7.3).
  /// - Base stats scale by +20% per refinement tier.
  /// - At +10, gains Masterwork Armature Awakening (+10% resonance across all attributes).
  /// - At refinement milestones (+2, +4, +6, +8, and +10), unlocks or boosts a Sub-Stat / Sub-Star.
  RelicEntity upgradeRelic(String relicId) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) {
      throw ArgumentError('Relic $relicId not found.');
    }
    final current = _relics[idx];
    if (!current.canUpgrade) {
      throw StateError('Relic has reached maximum refinement tier (+10).');
    }

    final int nextLevel = current.upgradeLevel + 1;
    final updatedSubStats = List<RelicSubStat>.from(current.subStats);

    // Roll or boost sub-stats at milestones +2, +4, +6, +8, and +10
    if (nextLevel == 2 || nextLevel == 4 || nextLevel == 6 || nextLevel == 8 || nextLevel == 10) {
      final rollType = _randomSubStatType();
      final rollVal = _randomSubStatValue(rollType);

      final existingIdx = updatedSubStats.indexWhere((s) => s.type == rollType);
      if (existingIdx != -1) {
        // Boost existing sub-stat
        final prev = updatedSubStats[existingIdx];
        updatedSubStats[existingIdx] = RelicSubStat(type: rollType, value: prev.value + rollVal);
      } else {
        // Unlock new sub-stat slot
        updatedSubStats.add(RelicSubStat(type: rollType, value: rollVal));
      }
    }

    final upgraded = current.copyWith(
      upgradeLevel: nextLevel,
      bonusAttack: (current.bonusAttack * 1.20).round(),
      bonusDefense: (current.bonusDefense * 1.20).round(),
      bonusHp: (current.bonusHp * 1.20).round(),
      bonusSpeed: current.bonusSpeed > 0 ? (current.bonusSpeed + 1 + (nextLevel % 2 == 0 ? 1 : 0)) : 0,
      subStats: updatedSubStats,
    );

    _relics[idx] = upgraded;
    notifyListeners();
    return upgraded;
  }

  /// Batch enhances a relic up to a target level (up to +10) if within chapter cap
  RelicEntity batchEnhanceRelic({
    required String relicId,
    required int targetLevel,
    int? maxChapter,
  }) {
    final int idx = _relics.indexWhere((r) => r.id == relicId);
    if (idx == -1) throw ArgumentError('Relic $relicId not found.');

    RelicEntity current = _relics[idx];
    final int cap = maxChapter != null ? RelicEntity.maxRefinementTierForChapter(maxChapter) : 10;
    final int finalTarget = targetLevel.clamp(1, cap);

    while (current.upgradeLevel < finalTarget && current.canUpgrade) {
      current = upgradeRelic(relicId);
    }
    return current;
  }

  RelicSubStatType _randomSubStatType() {
    final types = RelicSubStatType.values;
    return types[_rng.nextInt(types.length)];
  }

  double _randomSubStatValue(RelicSubStatType type) {
    switch (type) {
      case RelicSubStatType.critRate:
        // +3.0% to +6.0% Crit Rate
        return 0.03 + (_rng.nextInt(31) / 1000.0);
      case RelicSubStatType.critDamage:
        // +10.0% to +20.0% Crit Damage
        return 0.10 + (_rng.nextInt(101) / 1000.0);
      case RelicSubStatType.speed:
        // +3 to +6 Speed
        return (3 + _rng.nextInt(4)).toDouble();
      case RelicSubStatType.debuffAccuracy:
        // +6.0% to +12.0% Debuff Infliction Accuracy
        return 0.06 + (_rng.nextInt(61) / 1000.0);
      case RelicSubStatType.lifesteal:
        // +4.0% to +8.0% Lifesteal
        return 0.04 + (_rng.nextInt(41) / 1000.0);
      case RelicSubStatType.armorPenetration:
        // +5.0% to +10.0% Armor Penetration
        return 0.05 + (_rng.nextInt(51) / 1000.0);
      case RelicSubStatType.ultimateCharge:
        // +8.0% to +16.0% Ultimate Charge Rate
        return 0.08 + (_rng.nextInt(81) / 1000.0);
      case RelicSubStatType.ultimateDamage:
        // +12.0% to +25.0% Ultimate Ability Damage
        return 0.12 + (_rng.nextInt(131) / 1000.0);
      case RelicSubStatType.attack:
        // +15 to +30 ATK
        return (15 + _rng.nextInt(16)).toDouble();
      case RelicSubStatType.defense:
        // +15 to +30 DEF
        return (15 + _rng.nextInt(16)).toDouble();
      case RelicSubStatType.hp:
        // +60 to +120 HP
        return (60 + _rng.nextInt(61)).toDouble();
      case RelicSubStatType.cinderPerAttack:
        // +1 to +3 Cinder per Basic Attack
        return (1 + _rng.nextInt(3)).toDouble();
      case RelicSubStatType.aoeDamage:
        // +6% to +12% AoE Skill Damage
        return 0.06 + (_rng.nextInt(7) / 100.0);
      case RelicSubStatType.healShieldPower:
        // +6% to +12% Healing & Aegis Shield Potency
        return 0.06 + (_rng.nextInt(7) / 100.0);
    }
  }

  /// Computes all stat bonuses and active set effects for a given unit
  UnitRelicBonuses calculateBonuses(String unitId) {
    return calculateBonusesForRelics(getRelicsForUnit(unitId));
  }

  /// Computes all stat bonuses and active set effects for a given collection of relics
  UnitRelicBonuses calculateBonusesForRelics(List<RelicEntity> equipped) {
    if (equipped.isEmpty) return const UnitRelicBonuses();

    int atk = 0;
    int def = 0;
    int hp = 0;
    int spd = 0;
    double critRate = 0.0;
    double critDmg = 0.0;
    double lifesteal = 0.0;
    double armorPen = 0.0;
    double ultCharge = 0.0;
    double ultDmg = 0.0;
    double accuracy = 0.0;
    int cinderPerAtk = 0;
    int startingCinders = 0;
    double aoeDmg = 0.0;
    double healPower = 0.0;

    final Map<RelicSetType, int> setCounts = {};

    for (final relic in equipped) {
      atk += relic.totalAttack;
      def += relic.totalDefense;
      hp += relic.totalHp;
      spd += relic.totalSpeed;
      critRate += relic.totalCritRate;
      critDmg += relic.totalCritDamage;
      lifesteal += relic.totalSubLifesteal;
      armorPen += relic.totalArmorPenetration;
      ultCharge += relic.totalUltimateCharge;
      ultDmg += relic.totalUltimateDamage;
      accuracy += relic.totalDebuffAccuracy;
      cinderPerAtk += relic.totalCinderPerAttack;
      aoeDmg += relic.totalAoeDamage;
      healPower += relic.totalHealShieldPower;

      setCounts[relic.setType] = (setCounts[relic.setType] ?? 0) + 1;
    }

    final List<RelicSetType> activeSets = [];

    // Crafted 2-5 piece sets
    if ((setCounts[RelicSetType.bloodleech] ?? 0) >= 2) {
      lifesteal += 0.15;
      activeSets.add(RelicSetType.bloodleech);
    }
    if ((setCounts[RelicSetType.bloodleech] ?? 0) >= 3) {
      atk += 20;
      critRate += 0.05;
    }
    if ((setCounts[RelicSetType.bloodleech] ?? 0) >= 4) {
      lifesteal += 0.10;
      atk += 20;
    }
    if ((setCounts[RelicSetType.bloodleech] ?? 0) >= 5) {
      lifesteal += 0.10;
      atk += 25;
      critDmg += 0.15;
    }

    if ((setCounts[RelicSetType.ironclad] ?? 0) >= 2) {
      def += (def * 0.20).round() + 25;
      activeSets.add(RelicSetType.ironclad);
    }
    if ((setCounts[RelicSetType.ironclad] ?? 0) >= 3) {
      hp += 180;
      def += 15;
    }
    if ((setCounts[RelicSetType.ironclad] ?? 0) >= 4) {
      hp += 220;
      def += 25;
    }
    if ((setCounts[RelicSetType.ironclad] ?? 0) >= 5) {
      hp += 300;
      def += 35;
      healPower += 0.10;
    }

    if ((setCounts[RelicSetType.tempest] ?? 0) >= 2) {
      spd += 12;
      activeSets.add(RelicSetType.tempest);
    }
    if ((setCounts[RelicSetType.shadowstalker] ?? 0) >= 2) {
      critRate += 0.15;
      spd += 10;
      activeSets.add(RelicSetType.shadowstalker);
    }
    if ((setCounts[RelicSetType.bonepiercer] ?? 0) >= 2) {
      armorPen += 0.20;
      activeSets.add(RelicSetType.bonepiercer);
    }
    if ((setCounts[RelicSetType.soulbinder] ?? 0) >= 2) {
      ultCharge += 0.25;
      activeSets.add(RelicSetType.soulbinder);
    }
    if ((setCounts[RelicSetType.hexseeker] ?? 0) >= 2) {
      accuracy += 0.20;
      activeSets.add(RelicSetType.hexseeker);
    }

    if ((setCounts[RelicSetType.executioner] ?? 0) >= 2) {
      critRate += 0.08;
      atk += 15;
      activeSets.add(RelicSetType.executioner);
    }
    if ((setCounts[RelicSetType.executioner] ?? 0) >= 3) {
      critDmg += 0.15;
      armorPen += 0.10;
    }
    if ((setCounts[RelicSetType.executioner] ?? 0) >= 4) {
      critDmg += 0.30;
      critRate += 0.10;
    }
    if ((setCounts[RelicSetType.executioner] ?? 0) >= 5) {
      critDmg += 0.25;
      armorPen += 0.15;
      atk += 25;
    }

    if ((setCounts[RelicSetType.blightweaver] ?? 0) >= 4) {
      atk += (atk * 0.15).round() + 20;
      activeSets.add(RelicSetType.blightweaver);
    }
    if ((setCounts[RelicSetType.dreadnought] ?? 0) >= 4) {
      hp += (hp * 0.30).round() + 150;
      activeSets.add(RelicSetType.dreadnought);
    }
    if ((setCounts[RelicSetType.cataclysm] ?? 0) >= 4) {
      ultDmg += 0.40;
      activeSets.add(RelicSetType.cataclysm);
    }

    if ((setCounts[RelicSetType.cinderforged] ?? 0) >= 2) {
      cinderPerAtk += 4;
      atk += 15;
      activeSets.add(RelicSetType.cinderforged);
    }
    if ((setCounts[RelicSetType.cinderforged] ?? 0) >= 3) {
      atk += 15;
      ultCharge += 0.08;
    }
    if ((setCounts[RelicSetType.cinderforged] ?? 0) >= 4) {
      cinderPerAtk += 6;
      startingCinders += 15;
    }
    if ((setCounts[RelicSetType.cinderforged] ?? 0) >= 5) {
      cinderPerAtk += 4;
      startingCinders += 10;
      aoeDmg += 0.15;
    }

    if ((setCounts[RelicSetType.pyrebound] ?? 0) >= 2) {
      aoeDmg += 0.20;
      atk += 15;
      activeSets.add(RelicSetType.pyrebound);
    }
    if ((setCounts[RelicSetType.pyrebound] ?? 0) >= 3) {
      atk += 15;
      critRate += 0.06;
    }
    if ((setCounts[RelicSetType.pyrebound] ?? 0) >= 4) {
      aoeDmg += 0.25;
    }
    if ((setCounts[RelicSetType.pyrebound] ?? 0) >= 5) {
      aoeDmg += 0.20;
      critDmg += 0.15;
      cinderPerAtk += 2;
    }

    if ((setCounts[RelicSetType.sanctified] ?? 0) >= 2) {
      healPower += 0.25;
      hp += 120;
      activeSets.add(RelicSetType.sanctified);
    }
    if ((setCounts[RelicSetType.sanctified] ?? 0) >= 3) {
      def += 20;
      ultCharge += 0.08;
    }
    if ((setCounts[RelicSetType.sanctified] ?? 0) >= 4) {
      healPower += 0.25;
    }
    if ((setCounts[RelicSetType.sanctified] ?? 0) >= 5) {
      healPower += 0.20;
      hp += 220;
      cinderPerAtk += 2;
    }

    return UnitRelicBonuses(
      bonusAttack: atk,
      bonusDefense: def,
      bonusHp: hp,
      bonusSpeed: spd,
      bonusCritRate: critRate,
      bonusCritDamage: critDmg,
      bonusLifesteal: lifesteal,
      bonusArmorPenetration: armorPen,
      bonusUltimateCharge: ultCharge,
      bonusUltimateDamage: ultDmg,
      bonusDebuffAccuracy: accuracy,
      bonusCinderPerAttack: cinderPerAtk,
      bonusStartingCinders: startingCinders,
      bonusAoeDamage: aoeDmg,
      bonusHealShieldPotency: healPower,
      activeSetBonuses: activeSets,
    );
  }

  /// Forges a new random relic from Crucible Ichor with Mission-specific Sets & World Tier depth gating.
  RelicEntity forgeRandomRelic({
    RelicRarity? rarity,
    int chapter = 1,
    int stageDepth = 1,
    int sculptorLevel = 1,
    RelicSetType? forcedSetType,
    RelicSlot? forcedSlot,
    RelicJewelType? socketedJewel,
    RelicInscriptionType? inscription,
  }) {
    final newRelic = generateRelic(
      rarity: rarity,
      chapter: chapter,
      stageDepth: stageDepth,
      sculptorLevel: sculptorLevel,
      forcedSetType: forcedSetType,
      forcedSlot: forcedSlot,
      socketedJewel: socketedJewel,
      inscription: inscription,
    );
    _relics.add(newRelic);
    notifyListeners();
    return newRelic;
  }

  /// Adds an externally obtained relic (e.g. extracted from a Catacomb Delve) to the armory.
  void addRelic(RelicEntity relic) {
    if (_relics.any((r) => r.id == relic.id)) return;
    _relics.add(relic);
    notifyListeners();
  }

  /// Generates a relic without immediately inserting it into the armory inventory.
  RelicEntity generateRelic({
    RelicRarity? rarity,
    int chapter = 1,
    int stageDepth = 1,
    int sculptorLevel = 1,
    RelicSetType? forcedSetType,
    RelicSlot? forcedSlot,
    RelicJewelType? socketedJewel,
    RelicInscriptionType? inscription,
  }) {
    const slots = RelicSlotArmature.activeSlots;
    // Mission-specific equipment sets: each chapter features distinct thematic gear
    final allowedSets = RelicEntity.setsForChapter(chapter);

    final slot = forcedSlot ?? slots[_rng.nextInt(slots.length)];
    final setType = forcedSetType ?? allowedSets[_rng.nextInt(allowedSets.length)];

    RelicRarity rollRarity;
    if (rarity != null) {
      rollRarity = rarity;
    } else {
      // Depth-gated rarity progression:
      // Early depth (1-4): 75% Common, 25% Rare, 0% Epic, 0% Legendary
      // Mid depth (5-8): 35% Common, 50% Rare, 15% Epic, 0% Legendary
      // Deep depth (9-10): 10% Common, 40% Rare, 35% Epic, 15% Legendary
      final int roll = _rng.nextInt(100);
      if (chapter == 1 && stageDepth <= 4) {
        rollRarity = roll < 75 ? RelicRarity.common : RelicRarity.rare;
      } else if (chapter == 1 && stageDepth <= 8) {
        rollRarity = roll < 35 ? RelicRarity.common : (roll < 85 ? RelicRarity.rare : RelicRarity.epic);
      } else if (chapter == 1) {
        rollRarity = roll < 15 ? RelicRarity.common : (roll < 55 ? RelicRarity.rare : (roll < 85 ? RelicRarity.epic : RelicRarity.legendary));
      } else {
        // Later chapters naturally bias towards high-tier relics
        rollRarity = roll < 10 ? RelicRarity.common : (roll < 45 ? RelicRarity.rare : (roll < 80 ? RelicRarity.epic : RelicRarity.legendary));
      }
    }

    final baseRarityMult = rollRarity == RelicRarity.legendary
        ? 2.2
        : (rollRarity == RelicRarity.epic ? 1.6 : (rollRarity == RelicRarity.rare ? 1.0 : 0.65));
    final forgeTierMult = RelicEntity.forgeTierStatMultiplier(
      RelicEntity.forgeTierForLevel(sculptorLevel),
    );
    final multiplier = baseRarityMult * forgeTierMult;

    int atk = 0;
    int def = 0;
    int hp = 0;
    int spd = 0;
    double crit = 0.0;

    switch (slot) {
      case RelicSlot.weapon:
        // Slot 1: Fixed Flat ATK
        atk = (40 * multiplier).round();
        break;
      case RelicSlot.armor:
        // Slot 2: Fixed Flat HP
        hp = (240 * multiplier).round();
        break;
      case RelicSlot.offhand:
        // Slot 3: Fixed Flat DEF
        def = (35 * multiplier).round();
        break;
      case RelicSlot.boots:
        // Slot 4: Speed (Flat) or HP or DEF
        final opt = _rng.nextInt(3);
        if (opt == 0) {
          spd = (8 * multiplier).round();
        } else if (opt == 1) {
          hp = (180 * multiplier).round();
        } else {
          def = (25 * multiplier).round();
        }
        break;
      case RelicSlot.talisman:
        // Slot 5: Crit Rate% or Crit DMG% (stored via critRate/subStats) or ATK
        final opt = _rng.nextInt(3);
        if (opt == 0) {
          crit = 0.06 * multiplier;
        } else if (opt == 1) {
          atk = (30 * multiplier).round();
        } else {
          hp = (180 * multiplier).round();
        }
        break;
      case RelicSlot.sigil:
        // Slot 6: ATK or HP or DEF
        final opt = _rng.nextInt(3);
        if (opt == 0) {
          atk = (30 * multiplier).round();
        } else if (opt == 1) {
          hp = (180 * multiplier).round();
        } else {
          def = (25 * multiplier).round();
        }
        break;
      case RelicSlot.totem:
        // Slot 7: Hybrid Power, Speed & Set Completion
        final opt = _rng.nextInt(3);
        if (opt == 0) {
          atk = (26 * multiplier).round();
          spd = (6 * multiplier).round();
        } else if (opt == 1) {
          hp = (190 * multiplier).round();
          def = (22 * multiplier).round();
        } else {
          crit = 0.05 * multiplier;
          atk = (22 * multiplier).round();
        }
        break;
    }

    // Generate initial sub-stats based on relic rarity:
    // Common: 0, Rare: 1, Epic: 2, Legendary: 3
    final int initialSubStatCount = rollRarity == RelicRarity.legendary
        ? 3
        : (rollRarity == RelicRarity.epic ? 2 : (rollRarity == RelicRarity.rare ? 1 : 0));

    final List<RelicSubStat> initialSubStats = [];
    final Set<RelicSubStatType> usedTypes = {};
    final RelicSubStatType? forcedSubStat = switch (forcedSetType) {
      RelicSetType.cinderforged => RelicSubStatType.cinderPerAttack,
      RelicSetType.executioner => RelicSubStatType.critDamage,
      RelicSetType.pyrebound => RelicSubStatType.aoeDamage,
      RelicSetType.sanctified => RelicSubStatType.healShieldPower,
      RelicSetType.ironclad => RelicSubStatType.defense,
      RelicSetType.bloodleech => RelicSubStatType.lifesteal,
      _ => null,
    };
    for (int i = 0; i < initialSubStatCount; i++) {
      RelicSubStatType type;
      if (i == 0 && forcedSubStat != null) {
        type = forcedSubStat;
      } else {
        int attempts = 0;
        do {
          type = _randomSubStatType();
          attempts++;
        } while (usedTypes.contains(type) && attempts < 10);
      }
      usedTypes.add(type);
      initialSubStats.add(RelicSubStat(type: type, value: _randomSubStatValue(type)));
    }

    return RelicEntity(
      id: 'relic_${DateTime.now().millisecondsSinceEpoch}_${_rng.nextInt(9999)}',
      name: '${rollRarity.name.toUpperCase()} ${_slotPrefix(slot)} of ${RelicEntity.setName(setType)}',
      slot: slot,
      rarity: rollRarity,
      setType: setType,
      bonusAttack: atk,
      bonusDefense: def,
      bonusHp: hp,
      bonusSpeed: spd,
      bonusCritRate: crit,
      subStats: initialSubStats,
      socketedJewel: socketedJewel,
      inscription: inscription,
      description: 'Forged in the Ashen Crucible from concentrated ichor.',
    );
  }

  static String _slotPrefix(RelicSlot slot) {
    switch (slot) {
      case RelicSlot.weapon:
        return 'Blade';
      case RelicSlot.armor:
        return 'Cuirass';
      case RelicSlot.offhand:
        return 'Ward';
      case RelicSlot.boots:
        return 'Greaves';
      case RelicSlot.talisman:
        return 'Pendant';
      case RelicSlot.sigil:
        return 'Sigil';
      case RelicSlot.totem:
        return 'Totem';
    }
  }

  static List<RelicEntity> createStarterRelics() {
    return [
      const RelicEntity(
        id: 'starter_relic_01',
        name: 'Bloodhound Weapon Edge',
        slot: RelicSlot.weapon,
        rarity: RelicRarity.rare,
        setType: RelicSetType.bloodleech,
        bonusAttack: 40,
        bonusCritRate: 0.05,
        subStats: [
          RelicSubStat(type: RelicSubStatType.critRate, value: 0.04),
        ],
        description: 'Jagged bone knife saturated with dark vampiric ichor.',
      ),
      const RelicEntity(
        id: 'starter_relic_02',
        name: 'Sanguine Chalice Talisman',
        slot: RelicSlot.talisman,
        rarity: RelicRarity.rare,
        setType: RelicSetType.bloodleech,
        bonusHp: 160,
        bonusSpeed: 6,
        subStats: [
          RelicSubStat(type: RelicSubStatType.speed, value: 3.0),
        ],
        description: 'Vessel humming with ancestral essence.',
      ),
      const RelicEntity(
        id: 'starter_relic_03',
        name: 'Ironclad Core Plating',
        slot: RelicSlot.armor,
        rarity: RelicRarity.rare,
        setType: RelicSetType.ironclad,
        bonusDefense: 35,
        bonusHp: 200,
        subStats: [
          RelicSubStat(type: RelicSubStatType.defense, value: 18.0),
        ],
        description: 'Heavy beaten iron forged to withstand crushing strikes.',
      ),
      const RelicEntity(
        id: 'starter_relic_04',
        name: 'Bulwark Crest Sigil',
        slot: RelicSlot.sigil,
        rarity: RelicRarity.rare,
        setType: RelicSetType.ironclad,
        bonusDefense: 25,
        bonusAttack: 15,
        subStats: [
          RelicSubStat(type: RelicSubStatType.hp, value: 80.0),
        ],
        description: 'Embossed insignia of the Iron Justiciar.',
      ),
    ];
  }
}

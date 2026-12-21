import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AshenFamiliarType {
  cinderHound,
  boneRaven,
  mireToad,
  sanctuaryOwl,
  abyssalDrake,
}

extension AshenFamiliarMeta on AshenFamiliarType {
  String get displayName {
    switch (this) {
      case AshenFamiliarType.cinderHound:
        return 'Cinder Hound';
      case AshenFamiliarType.boneRaven:
        return 'Bone Raven';
      case AshenFamiliarType.mireToad:
        return 'Mire Toad';
      case AshenFamiliarType.sanctuaryOwl:
        return 'Sanctuary Owl';
      case AshenFamiliarType.abyssalDrake:
        return 'Abyssal Drake';
    }
  }

  String get rarityLabel {
    switch (this) {
      case AshenFamiliarType.cinderHound:
        return 'UNCOMMON';
      case AshenFamiliarType.boneRaven:
      case AshenFamiliarType.mireToad:
        return 'RARE';
      case AshenFamiliarType.sanctuaryOwl:
        return 'EPIC';
      case AshenFamiliarType.abyssalDrake:
        return 'LEGENDARY';
    }
  }

  Color get color {
    switch (this) {
      case AshenFamiliarType.cinderHound:
        return const Color(0xFFFF7043);
      case AshenFamiliarType.boneRaven:
        return const Color(0xFFB39DDB);
      case AshenFamiliarType.mireToad:
        return const Color(0xFF69F0AE);
      case AshenFamiliarType.sanctuaryOwl:
        return const Color(0xFF4FC3F7);
      case AshenFamiliarType.abyssalDrake:
        return const Color(0xFFFFD54F);
    }
  }

  IconData get icon {
    switch (this) {
      case AshenFamiliarType.cinderHound:
        return Icons.local_fire_department;
      case AshenFamiliarType.boneRaven:
        return Icons.air;
      case AshenFamiliarType.mireToad:
        return Icons.coronavirus;
      case AshenFamiliarType.sanctuaryOwl:
        return Icons.visibility;
      case AshenFamiliarType.abyssalDrake:
        return Icons.whatshot;
    }
  }

  String bonusSummaryForRank(int rank) {
    final mult = 1.0 + (rank - 1) * 0.25;
    switch (this) {
      case AshenFamiliarType.cinderHound:
        return '+${(4 * mult).round()} Cinder/Atk & +${(6 * mult).round()}% ATK';
      case AshenFamiliarType.boneRaven:
        return '+${(6 * mult).round()}% Crit Rate & +${(10 * mult).round()} SPD';
      case AshenFamiliarType.mireToad:
        return '+${(12 * mult).round()}% Debuff Acc & +${(15 * mult).round()} ATK';
      case AshenFamiliarType.sanctuaryOwl:
        return '+${(14 * mult).round()}% Heal/Shield & +${(25 * mult).round()} Armor';
      case AshenFamiliarType.abyssalDrake:
        return '+${(12 * mult).round()}% AoE DMG, +${(6 * mult).round()} Cinder/Atk & +${(8 * mult).round()}% Crit';
    }
  }
}

/// Manages summonable Ashen Familiars ("Pets") with duplicate Rank-Up (1..5)
/// and an active companion slot that grants battle passives to your Ash Sculptor.
class FamiliarService extends ChangeNotifier {
  static const String _prefsKey = 'ashen_familiars_v1';
  static const int summonGoldCost = 250;

  final Map<AshenFamiliarType, int> _ownedRanks = {};
  AshenFamiliarType? _activeFamiliar;
  int _familiarCores = 0;

  Map<AshenFamiliarType, int> get ownedRanks => Map.unmodifiable(_ownedRanks);
  AshenFamiliarType? get activeFamiliar => _activeFamiliar;
  int get familiarCores => _familiarCores;

  int rankOf(AshenFamiliarType type) => _ownedRanks[type] ?? 0;

  int get activeRank =>
      _activeFamiliar == null ? 0 : (_ownedRanks[_activeFamiliar] ?? 1);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final ranks = map['ranks'] as Map<String, dynamic>? ?? {};
      _ownedRanks.clear();
      for (final entry in ranks.entries) {
        final type = AshenFamiliarType.values
            .where((e) => e.name == entry.key)
            .firstOrNull;
        if (type != null) {
          _ownedRanks[type] = ((entry.value as num?)?.toInt() ?? 1).clamp(1, 5);
        }
      }
      final activeName = map['active'] as String?;
      _activeFamiliar = activeName == null
          ? null
          : AshenFamiliarType.values
              .where((e) => e.name == activeName)
              .firstOrNull;
      _familiarCores = (map['cores'] as num?)?.toInt() ?? 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'ranks': _ownedRanks.map((k, v) => MapEntry(k.name, v)),
          'active': _activeFamiliar?.name,
          'cores': _familiarCores,
        }),
      );
    } catch (_) {}
  }

  void addFamiliarCores(int amount) {
    if (amount <= 0) return;
    _familiarCores += amount;
    _save();
    notifyListeners();
  }

  /// Summons a random Familiar; duplicates automatically rank up (1 -> 5).
  ({AshenFamiliarType familiar, int newRank, bool isNew}) summonRandomFamiliar({
    Random? rng,
    bool consumeCore = false,
  }) {
    if (consumeCore) {
      if (_familiarCores <= 0) {
        throw StateError('Requires 1 Familiar Core from Ashen Tower / Delve Bosses.');
      }
      _familiarCores--;
    }
    final random = rng ?? Random();
    final roll = random.nextInt(100);
    final AshenFamiliarType picked;
    if (roll < 38) {
      picked = AshenFamiliarType.cinderHound;
    } else if (roll < 64) {
      picked = AshenFamiliarType.boneRaven;
    } else if (roll < 84) {
      picked = AshenFamiliarType.mireToad;
    } else if (roll < 95) {
      picked = AshenFamiliarType.sanctuaryOwl;
    } else {
      picked = AshenFamiliarType.abyssalDrake;
    }

    final int prevRank = _ownedRanks[picked] ?? 0;
    final bool isNew = prevRank == 0;
    final int nextRank = (prevRank + 1).clamp(1, 5);
    _ownedRanks[picked] = nextRank;
    _activeFamiliar ??= picked;
    _save();
    notifyListeners();
    return (familiar: picked, newRank: nextRank, isNew: isNew);
  }

  void equipFamiliar(AshenFamiliarType? type) {
    if (type != null && (_ownedRanks[type] ?? 0) <= 0) return;
    _activeFamiliar = type;
    _save();
    notifyListeners();
  }
}

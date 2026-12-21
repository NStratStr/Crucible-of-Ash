import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/combat_math.dart';
import '../../shared/models/unit_entity.dart';
import '../combat_spatial/models/crucible_skill_tree_models.dart';
import '../persistence/cloud_auth_service.dart';
import '../relics/relic_service.dart';

/// Snapshot of a single player's Ash Sculptor published for Async Co-op Delves.
/// Enforces one Sculptor per player (keyed by [friendCode]).
class CoopSculptorProfile {
  final String friendCode;
  final String ownerName;
  final SculptorClassArchetype classArchetype;
  final int level;
  final int maxHp;
  final int attack;
  final int defense;
  final int speed;
  final double critRate;
  final List<String> equippedSkillIds;
  final int updatedAtMs;

  const CoopSculptorProfile({
    required this.friendCode,
    required this.ownerName,
    required this.classArchetype,
    required this.level,
    required this.maxHp,
    required this.attack,
    required this.defense,
    required this.speed,
    required this.critRate,
    required this.equippedSkillIds,
    required this.updatedAtMs,
  });

  String get classDisplayName {
    switch (classArchetype) {
      case SculptorClassArchetype.forgeBerserker:
        return 'Forge Berserker';
      case SculptorClassArchetype.ironcladWarden:
        return 'Ironclad Warden';
      case SculptorClassArchetype.bloodAlchemist:
        return 'Blood Alchemist';
    }
  }

  String get speciesId =>
      CrucibleSkillTreeState.heroKeyFor(classArchetype, SculptorGender.male);

  String get avatarAsset =>
      CrucibleSkillTreeState.portraitAssetFor(classArchetype, SculptorGender.male);

  Archetype get combatArchetype {
    switch (classArchetype) {
      case SculptorClassArchetype.forgeBerserker:
        return Archetype.skirmisher;
      case SculptorClassArchetype.ironcladWarden:
        return Archetype.juggernaut;
      case SculptorClassArchetype.bloodAlchemist:
        return Archetype.occultist;
    }
  }

  /// Converts this friend's Sculptor snapshot into a battle-ready [UnitEntity].
  UnitEntity toPartyUnit({required FormationSlot slot}) {
    return UnitEntity(
      id: 'coop_${friendCode.toLowerCase()}',
      speciesId: speciesId,
      name: '$ownerName ($classDisplayName)',
      customAvatarAsset: avatarAsset,
      generation: 3,
      rarity: UnitRarity.epic,
      archetype: combatArchetype,
      slot: slot,
      level: level,
      maxLevel: CrucibleSkillTreeState.maxSculptorLevel,
      currentHp: maxHp,
      maxHp: maxHp,
      attack: attack,
      defense: defense,
      speed: speed,
      critRate: critRate,
      nativeTraitId: classArchetype == SculptorClassArchetype.ironcladWarden
          ? 'iron_bastion'
          : (classArchetype == SculptorClassArchetype.bloodAlchemist
              ? 'sanguine_siphon'
              : 'cinder_fury'),
      lineageAncestors: const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'friendCode': friendCode,
        'ownerName': ownerName,
        'classArchetype': classArchetype.name,
        'level': level,
        'maxHp': maxHp,
        'attack': attack,
        'defense': defense,
        'speed': speed,
        'critRate': critRate,
        'equippedSkillIds': equippedSkillIds,
        'updatedAtMs': updatedAtMs,
      };

  factory CoopSculptorProfile.fromJson(Map<String, dynamic> json) {
    final className = json['classArchetype'] as String? ?? 'forgeBerserker';
    final parsedClass = SculptorClassArchetype.values
            .where((e) => e.name == className)
            .firstOrNull ??
        SculptorClassArchetype.forgeBerserker;
    return CoopSculptorProfile(
      friendCode: (json['friendCode'] as String? ?? 'ASH000').toUpperCase(),
      ownerName: json['ownerName'] as String? ?? 'Allied Sculptor',
      classArchetype: parsedClass,
      level: (json['level'] as num?)?.toInt() ?? 1,
      maxHp: (json['maxHp'] as num?)?.toInt() ?? 900,
      attack: (json['attack'] as num?)?.toInt() ?? 140,
      defense: (json['defense'] as num?)?.toInt() ?? 100,
      speed: (json['speed'] as num?)?.toInt() ?? 105,
      critRate: (json['critRate'] as num?)?.toDouble() ?? 0.15,
      equippedSkillIds: (json['equippedSkillIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Async Co-op registry allowing players to publish their single Ash Sculptor
/// under a 6-character Friend Code and invite other players' Sculptors into Delve runs.
class CoopSculptorRegistryService {
  static final CoopSculptorRegistryService _instance =
      CoopSculptorRegistryService._internal();
  factory CoopSculptorRegistryService() => _instance;
  CoopSculptorRegistryService._internal();

  static const String _localRegistryKey = 'coop_sculptor_registry_v1';
  static const String _localMyCodeKey = 'coop_my_friend_code_v1';
  static final Map<String, CoopSculptorProfile> _memoryCache = {};

  /// Built-in sample Friend Codes so players can test 3-Sculptor Co-op Delves solo.
  static final Map<String, CoopSculptorProfile> sampleTestFriends = {
    'WARD01': CoopSculptorProfile(
      friendCode: 'WARD01',
      ownerName: 'Aldric (Test)',
      classArchetype: SculptorClassArchetype.ironcladWarden,
      level: 5,
      maxHp: 1350,
      attack: 155,
      defense: 185,
      speed: 100,
      critRate: 0.14,
      equippedSkillIds: const ['iron_slam', 'iron_shockwave', 'vitae_bloom'],
      updatedAtMs: 0,
    ),
    'ALCH02': CoopSculptorProfile(
      friendCode: 'ALCH02',
      ownerName: 'Vesper (Test)',
      classArchetype: SculptorClassArchetype.bloodAlchemist,
      level: 5,
      maxHp: 1080,
      attack: 195,
      defense: 110,
      speed: 118,
      critRate: 0.20,
      equippedSkillIds: const ['sanguine_rend', 'mire_brand', 'sanguine_vortex'],
      updatedAtMs: 0,
    ),
    'BERS03': CoopSculptorProfile(
      friendCode: 'BERS03',
      ownerName: 'Kael (Test)',
      classArchetype: SculptorClassArchetype.forgeBerserker,
      level: 5,
      maxHp: 1200,
      attack: 215,
      defense: 105,
      speed: 112,
      critRate: 0.22,
      equippedSkillIds: const ['ash_cleave', 'ash_brand', 'calamity_fire_barrage'],
      updatedAtMs: 0,
    ),
  };

  bool get _isFirebaseAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Returns a stable 6-character Friend Code for the current player.
  Future<String> getMyFriendCode() async {
    final uid = CloudAuthService().currentUser?.uid;
    if (uid != null && uid.length >= 6) {
      return uid.substring(0, 6).toUpperCase();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_localMyCodeKey);
      if (existing != null && existing.length == 6) {
        return existing;
      }
      final generated =
          'ASH${(DateTime.now().millisecondsSinceEpoch % 1000).toString().padLeft(3, '0')}';
      await prefs.setString(_localMyCodeKey, generated);
      return generated;
    } catch (_) {
      return 'ASH101';
    }
  }

  /// Publishes the player's single active Ash Sculptor snapshot to Firestore
  /// (and local cache) under their unique Friend Code.
  Future<CoopSculptorProfile> publishMySculptor({
    required UnitEntity sculptor,
    CrucibleSkillTreeState? skillTree,
    RelicService? relicService,
  }) async {
    final code = await getMyFriendCode();
    final bonuses = relicService?.calculateBonusesForRelics(
      relicService.getRelicsForUnit(sculptor.id),
    );
    final int totalHp = sculptor.maxHp + (bonuses?.bonusHp ?? 0);
    final int totalAtk = sculptor.attack + (bonuses?.bonusAttack ?? 0);
    final int totalDef = sculptor.defense + (bonuses?.bonusDefense ?? 0);
    final int totalSpd = sculptor.speed + (bonuses?.bonusSpeed ?? 0);
    final double totalCrit =
        (sculptor.critRate + (bonuses?.bonusCritRate ?? 0.0)).clamp(0.05, 0.85);

    final profile = CoopSculptorProfile(
      friendCode: code,
      ownerName: CloudAuthService().userIdentifier,
      classArchetype:
          skillTree?.activeClass ?? SculptorClassArchetype.forgeBerserker,
      level: skillTree?.sculptorLevel ?? sculptor.level,
      maxHp: totalHp,
      attack: totalAtk,
      defense: totalDef,
      speed: totalSpd,
      critRate: totalCrit,
      equippedSkillIds:
          List<String>.from(skillTree?.equippedSkillIds ?? const []),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    await _saveLocalProfile(profile);

    if (_isFirebaseAvailable) {
      try {
        await FirebaseFirestore.instance
            .collection('coop_sculptors')
            .doc(code)
            .set(profile.toJson());
      } catch (e) {
        debugPrint('[CoopSculptorRegistry] Firestore publish skipped: $e');
      }
    }

    return profile;
  }

  /// Fetches another player's published Sculptor by their 6-char Friend Code.
  Future<CoopSculptorProfile?> fetchByFriendCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.isEmpty) return null;

    if (_isFirebaseAvailable) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('coop_sculptors')
            .doc(code)
            .get();
        if (doc.exists && doc.data() != null) {
          final profile = CoopSculptorProfile.fromJson(doc.data()!);
          await _saveLocalProfile(profile);
          return profile;
        }
      } catch (e) {
        debugPrint('[CoopSculptorRegistry] Firestore fetch fallback: $e');
      }
    }

    if (_memoryCache.containsKey(code)) {
      return _memoryCache[code];
    }
    if (sampleTestFriends.containsKey(code)) {
      return sampleTestFriends[code];
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final rawMap = prefs.getString(_localRegistryKey);
      if (rawMap != null) {
        final decoded = jsonDecode(rawMap) as Map<String, dynamic>;
        final entry = decoded[code];
        if (entry is Map<String, dynamic>) {
          return CoopSculptorProfile.fromJson(entry);
        }
      }
    } catch (_) {}

    return null;
  }

  /// Stores a profile into the local cache (useful for offline/unit testing).
  Future<void> saveProfileForTesting(CoopSculptorProfile profile) =>
      _saveLocalProfile(profile);

  Future<void> _saveLocalProfile(CoopSculptorProfile profile) async {
    _memoryCache[profile.friendCode] = profile;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawMap = prefs.getString(_localRegistryKey);
      final Map<String, dynamic> decoded =
          rawMap != null ? (jsonDecode(rawMap) as Map<String, dynamic>) : {};
      decoded[profile.friendCode] = profile.toJson();
      await prefs.setString(_localRegistryKey, jsonEncode(decoded));
    } catch (_) {}
  }
}

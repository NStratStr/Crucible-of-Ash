import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';
import '../campaign/endgame_gauntlet_dialog.dart';
import '../generals/general_command_service.dart';

class GameSaveData {
  static const int currentSchemaVersion = 2;

  final int schemaVersion;
  final int totalIchor;
  final int cursedOre;
  final int bloodlineSigils;
  final int brimSlagCores;
  final int solarIron;
  final int quicksilver;
  final int crucibleTier;
  final int forgeTier;
  final int hospiceTier;
  final int spindleTier;
  final GeneralType activeGeneralType;
  final Map<GeneralType, int> phylacteryRanks;
  final int currentChapter;
  final int maxUnlockedChapter;
  final int currentAscension;
  final int maxUnlockedAscension;
  final int completedLinearStages;
  final Map<int, int> completedStagesByChapter;
  final String? ftueStageName;
  final bool hasCompletedAwakening;
  final List<UnitEntity> allies;
  final List<UnitEntity> reserveInventory;
  final List<RelicEntity> relics;
  final Set<EndgameTrialType> clearedGauntletTrials;
  final Map<GeneralType, List<String>> customGrimoires;
  final Map<String, int> stageStars;
  final Set<String> claimedThreeStarStages;
  final Set<String> claimedBountyIds;
  final Map<String, dynamic>? skillTreeJson;
  final int lastSavedTimestamp;

  const GameSaveData({
    this.schemaVersion = currentSchemaVersion,
    required this.totalIchor,
    required this.cursedOre,
    required this.bloodlineSigils,
    this.brimSlagCores = 2,
    this.solarIron = 2,
    this.quicksilver = 2,
    this.crucibleTier = 1,
    this.forgeTier = 1,
    this.hospiceTier = 1,
    this.spindleTier = 1,
    required this.activeGeneralType,
    required this.phylacteryRanks,
    required this.currentChapter,
    required this.maxUnlockedChapter,
    this.currentAscension = 0,
    this.maxUnlockedAscension = 0,
    this.completedLinearStages = 0,
    this.completedStagesByChapter = const {},
    this.ftueStageName,
    this.hasCompletedAwakening = false,
    required this.allies,
    required this.reserveInventory,
    required this.relics,
    required this.clearedGauntletTrials,
    this.customGrimoires = const {},
    this.stageStars = const {},
    this.claimedThreeStarStages = const {},
    this.claimedBountyIds = const {},
    this.skillTreeJson,
    required this.lastSavedTimestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'version': schemaVersion,
      'totalIchor': totalIchor,
      'cursedOre': cursedOre,
      'bloodlineSigils': bloodlineSigils,
      'brimSlagCores': brimSlagCores,
      'solarIron': solarIron,
      'quicksilver': quicksilver,
      'crucibleTier': crucibleTier,
      'forgeTier': forgeTier,
      'hospiceTier': hospiceTier,
      'spindleTier': spindleTier,
      'activeGeneralType': activeGeneralType.name,
      'phylacteryRanks': phylacteryRanks.map((k, v) => MapEntry(k.name, v)),
      'currentChapter': currentChapter,
      'maxUnlockedChapter': maxUnlockedChapter,
      'currentAscension': currentAscension,
      'maxUnlockedAscension': maxUnlockedAscension,
      'completedLinearStages': completedLinearStages,
      'completedStagesByChapter': completedStagesByChapter.map((k, v) => MapEntry(k.toString(), v)),
      'ftueStageName': ftueStageName,
      'hasCompletedAwakening': hasCompletedAwakening,
      'allies': allies.map((u) => u.toJson()).toList(),
      'reserveInventory': reserveInventory.map((u) => u.toJson()).toList(),
      'relics': relics.map((r) => r.toJson()).toList(),
      'clearedGauntletTrials': clearedGauntletTrials.map((t) => t.name).toList(),
      'customGrimoires': customGrimoires.map((k, v) => MapEntry(k.name, v)),
      'stageStars': stageStars,
      'claimedThreeStarStages': claimedThreeStarStages.toList(),
      'claimedBountyIds': claimedBountyIds.toList(),
      'skillTreeJson': skillTreeJson,
      'lastSavedTimestamp': lastSavedTimestamp,
    };
  }

  static dynamic _cloneJsonValue(dynamic value) {
    if (value is Map) {
      return value.map(
        (k, v) => MapEntry(k.toString(), _cloneJsonValue(v)),
      );
    }
    if (value is List) {
      return value.map(_cloneJsonValue).toList();
    }
    return value;
  }

  /// Pure, idempotent schema migrator bringing legacy v1 saves cleanly up to [currentSchemaVersion].
  static Map<String, dynamic> migrateJson(Map<String, dynamic> raw) {
    final Map<String, dynamic> json = Map<String, dynamic>.from(
      _cloneJsonValue(raw) as Map,
    );
    final int version = (json['version'] as num?)?.toInt() ?? 1;

    if (version < 2) {
      // 1. Reconcile starter units & sanitize removed iron_arbalest.png avatars
      for (final listKey in const ['allies', 'reserveInventory']) {
        final rawList = json[listKey];
        if (rawList is List) {
          for (final entry in rawList) {
            if (entry is Map<String, dynamic>) {
              final avatar = entry['customAvatarAsset'];
              if (avatar is String && avatar.contains('iron_arbalest.png')) {
                entry['customAvatarAsset'] = 'assets/images/marksman_base.png';
              }
              final int level = (entry['level'] as num?)?.toInt() ?? 1;
              if (level == 1) {
                final String? unitId = entry['id'] as String?;
                final int? maxHp = (entry['maxHp'] as num?)?.toInt();
                if ((unitId == 'ash_sculptor' || unitId == 'ash_sculptor_01') && maxHp != 820) {
                  entry['maxHp'] = 820;
                  entry['currentHp'] = 820;
                  entry['attack'] = 135;
                  entry['defense'] = 68;
                } else if (unitId == 'iron_footman_starter' && maxHp != 620) {
                  entry['maxHp'] = 620;
                  entry['currentHp'] = 620;
                  entry['attack'] = 100;
                  entry['defense'] = 85;
                } else if (unitId == 'grave_duelist_starter' && maxHp != 480) {
                  entry['maxHp'] = 480;
                  entry['currentHp'] = 480;
                  entry['attack'] = 135;
                  entry['defense'] = 48;
                }
              }
            }
          }
        }
      }

      // 2. Ensure Dungeon Catalysts & Warband Bounties defaults exist
      json['brimSlagCores'] ??= 2;
      json['solarIron'] ??= 2;
      json['quicksilver'] ??= 2;
      json['claimedBountyIds'] ??= <dynamic>[];

      // 3. Ensure skillTreeJson attribute allocation counters exist
      final rawTree = json['skillTreeJson'];
      if (rawTree is Map<String, dynamic>) {
        rawTree['statVitality'] ??= 0;
        rawTree['statMight'] ??= 0;
        rawTree['statBulwark'] ??= 0;
        rawTree['statAgility'] ??= 0;
      }

      json['version'] = currentSchemaVersion;
    }

    return json;
  }

  factory GameSaveData.fromJson(Map<String, dynamic> rawJson) {
    final json = migrateJson(rawJson);
    final rawGeneral = json['activeGeneralType'] as String?;
    final generalType = GeneralType.values.firstWhere(
      (g) => g.name == rawGeneral,
      orElse: () => GeneralType.vladislav,
    );

    final rawRanks = json['phylacteryRanks'] as Map<String, dynamic>? ?? {};
    final ranks = <GeneralType, int>{};
    for (final g in GeneralType.values) {
      ranks[g] = (rawRanks[g.name] as num?)?.toInt() ?? 1;
    }

    final rawAllies = json['allies'] as List<dynamic>? ?? [];
    final allies = rawAllies
        .map((e) => UnitEntity.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawInventory = json['reserveInventory'] as List<dynamic>? ?? [];
    final reserveInventory = rawInventory
        .map((e) => UnitEntity.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawRelics = json['relics'] as List<dynamic>? ?? [];
    final relics = rawRelics
        .map((e) => RelicEntity.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawTrials = json['clearedGauntletTrials'] as List<dynamic>? ?? [];
    final clearedTrials = <EndgameTrialType>{};
    for (final tStr in rawTrials) {
      final match = EndgameTrialType.values.where((t) => t.name == tStr).firstOrNull;
      if (match != null) {
        clearedTrials.add(match);
      }
    }

    final rawGrimoires = json['customGrimoires'] as Map<String, dynamic>? ?? {};
    final customGrimoires = <GeneralType, List<String>>{};
    for (final g in GeneralType.values) {
      if (rawGrimoires.containsKey(g.name)) {
        final list = rawGrimoires[g.name];
        if (list is List) {
          customGrimoires[g] = list.map((e) => e.toString()).toList();
        }
      }
    }

    final rawChapterStages = json['completedStagesByChapter'] as Map<String, dynamic>?;
    final Map<int, int> completedStagesByChapter = {};
    if (rawChapterStages != null) {
      rawChapterStages.forEach((k, v) {
        final ch = int.tryParse(k);
        if (ch != null) completedStagesByChapter[ch] = (v as num).toInt();
      });
    } else {
      final legacyCurrentCh = (json['currentChapter'] as num?)?.toInt() ?? 1;
      final legacyMaxCh = (json['maxUnlockedChapter'] as num?)?.toInt() ?? 1;
      final legacyCompleted = (json['completedLinearStages'] as num?)?.toInt() ?? 0;
      for (int c = 1; c < legacyMaxCh; c++) {
        completedStagesByChapter[c] = 10;
      }
      if (legacyCompleted > 0) {
        completedStagesByChapter[legacyCurrentCh] = legacyCompleted;
      }
    }

    return GameSaveData(
      schemaVersion: (json['version'] as num?)?.toInt() ?? currentSchemaVersion,
      totalIchor: (json['totalIchor'] as num?)?.toInt() ?? 450,
      cursedOre: (json['cursedOre'] as num?)?.toInt() ?? 75,
      bloodlineSigils: (json['bloodlineSigils'] as num?)?.toInt() ?? 2,
      brimSlagCores: (json['brimSlagCores'] as num?)?.toInt() ?? 2,
      solarIron: (json['solarIron'] as num?)?.toInt() ?? 2,
      quicksilver: (json['quicksilver'] as num?)?.toInt() ?? 2,
      crucibleTier: (json['crucibleTier'] as num?)?.toInt() ?? 1,
      forgeTier: (json['forgeTier'] as num?)?.toInt() ?? 1,
      hospiceTier: (json['hospiceTier'] as num?)?.toInt() ?? 1,
      spindleTier: (json['spindleTier'] as num?)?.toInt() ?? 1,
      activeGeneralType: generalType,
      phylacteryRanks: ranks,
      currentChapter: (json['currentChapter'] as num?)?.toInt() ?? 1,
      maxUnlockedChapter: (json['maxUnlockedChapter'] as num?)?.toInt() ?? 1,
      currentAscension: (json['currentAscension'] as num?)?.toInt() ?? 0,
      maxUnlockedAscension: (json['maxUnlockedAscension'] as num?)?.toInt() ?? 0,
      completedLinearStages: (json['completedLinearStages'] as num?)?.toInt() ?? 0,
      completedStagesByChapter: completedStagesByChapter,
      ftueStageName: json['ftueStageName'] as String?,
      hasCompletedAwakening: (json['hasCompletedAwakening'] as bool?) ?? false,
      allies: allies,
      reserveInventory: reserveInventory,
      relics: relics,
      clearedGauntletTrials: clearedTrials,
      customGrimoires: customGrimoires,
      stageStars: (json['stageStars'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          ) ??
          const {},
      claimedThreeStarStages: ((json['claimedThreeStarStages'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toSet(),
      claimedBountyIds: ((json['claimedBountyIds'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toSet(),
      skillTreeJson: json['skillTreeJson'] as Map<String, dynamic>?,
      lastSavedTimestamp: (json['lastSavedTimestamp'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}

class GameStatePersistenceService {
  static const String _storageKey = 'ashen_crucible_save_v1';
  static GameSaveData? _inMemoryFallback;

  static Future<SharedPreferences?> _getPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      // Fallback gracefully if SharedPreferences channels are not registered
      return null;
    }
  }

  /// Saves the complete game progression state to persistent storage.
  static Future<bool> save(GameSaveData data) async {
    _inMemoryFallback = data;
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        final serialized = jsonEncode(data.toJson());
        return await prefs.setString(_storageKey, serialized);
      }
    } catch (e) {
      debugPrint('GameStatePersistenceService.save error: $e');
    }
    return true;
  }

  /// Loads the persisted game state if it exists.
  static Future<GameSaveData?> load() async {
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        final raw = prefs.getString(_storageKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;
          final int rawVersion = (decoded['version'] as num?)?.toInt() ?? 1;
          final parsed = GameSaveData.fromJson(decoded);
          _inMemoryFallback = parsed;
          if (rawVersion < GameSaveData.currentSchemaVersion) {
            await prefs.setString(_storageKey, jsonEncode(parsed.toJson()));
          }
          return parsed;
        }
      }
    } catch (e) {
      debugPrint('GameStatePersistenceService.load error: $e');
    }
    return _inMemoryFallback;
  }

  /// Whether a saved game state exists in persistent storage.
  static Future<bool> hasSave() async {
    if (_inMemoryFallback != null) return true;
    try {
      final prefs = await _getPrefs();
      return prefs?.containsKey(_storageKey) ?? false;
    } catch (_) {
      return _inMemoryFallback != null;
    }
  }

  /// Erases the saved state (for new game / reset).
  static Future<void> clear() async {
    _inMemoryFallback = null;
    try {
      final prefs = await _getPrefs();
      await prefs?.remove(_storageKey);
    } catch (_) {}
  }
}

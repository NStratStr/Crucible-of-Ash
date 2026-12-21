import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/models/unit_entity.dart';

enum RefineryVeinType {
  goldSmeltery,
  cursedOreQuarry,
  catalystCondenser,
}

class RefineryClaimResult {
  final int gold;
  final int ore;
  final int brimSlag;
  final int solarIron;
  final int quicksilver;

  const RefineryClaimResult({
    this.gold = 0,
    this.ore = 0,
    this.brimSlag = 0,
    this.solarIron = 0,
    this.quicksilver = 0,
  });

  bool get isEmpty =>
      gold == 0 && ore == 0 && brimSlag == 0 && solarIron == 0 && quicksilver == 0;
}

/// Sanctuary Ashen Refinery: lets players station undeployed Reserve units
/// in 3 resource veins to passively harvest Gold, Cursed Ore, and Catalysts.
class AshenRefineryService extends ChangeNotifier {
  static const String _prefsKey = 'ashen_refinery_v1';
  static const int maxHoursCap = 8;

  final Map<RefineryVeinType, String?> _stationedUnitIds = {
    RefineryVeinType.goldSmeltery: null,
    RefineryVeinType.cursedOreQuarry: null,
    RefineryVeinType.catalystCondenser: null,
  };

  int _lastClaimMs = DateTime.now().millisecondsSinceEpoch;

  String? stationedUnitIdFor(RefineryVeinType vein) => _stationedUnitIds[vein];

  int get stationedCount =>
      _stationedUnitIds.values.where((id) => id != null).length;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _lastClaimMs = (map['lastClaimMs'] as num?)?.toInt() ?? _lastClaimMs;
      final stations = map['stations'] as Map<String, dynamic>? ?? {};
      for (final vein in RefineryVeinType.values) {
        _stationedUnitIds[vein] = stations[vein.name] as String?;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'lastClaimMs': _lastClaimMs,
          'stations': _stationedUnitIds.map((k, v) => MapEntry(k.name, v)),
        }),
      );
    } catch (_) {}
  }

  void assignWorker(RefineryVeinType vein, String? unitId) {
    if (unitId != null) {
      // Remove from any other vein first so each Reserve unit works 1 station
      for (final v in RefineryVeinType.values) {
        if (_stationedUnitIds[v] == unitId) {
          _stationedUnitIds[v] = null;
        }
      }
    }
    _stationedUnitIds[vein] = unitId;
    _save();
    notifyListeners();
  }

  /// Removes any stationed unit IDs that are no longer in [reserves] (e.g., empowered/salvaged/deployed).
  void pruneMissingWorkers(List<UnitEntity> reserves) {
    final validIds = reserves.map((u) => u.id).toSet();
    bool changed = false;
    for (final vein in RefineryVeinType.values) {
      final id = _stationedUnitIds[vein];
      if (id != null && !validIds.contains(id)) {
        _stationedUnitIds[vein] = null;
        changed = true;
      }
    }
    if (changed) {
      _save();
      notifyListeners();
    }
  }

  RefineryClaimResult previewAccrued(
    List<UnitEntity> reserves, {
    int? nowMs,
  }) {
    final currentMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final double elapsedHours =
        ((currentMs - _lastClaimMs).clamp(0, maxHoursCap * 3600 * 1000)) /
            (3600.0 * 1000.0);
    // Minimum 0.25h preview floor when at least 1 worker is freshly stationed? No, exact elapsed:
    if (elapsedHours <= 0) return const RefineryClaimResult();

    UnitEntity? findUnit(RefineryVeinType v) {
      final id = _stationedUnitIds[v];
      if (id == null) return null;
      return reserves.where((u) => u.id == id).firstOrNull;
    }

    final goldWorker = findUnit(RefineryVeinType.goldSmeltery);
    final oreWorker = findUnit(RefineryVeinType.cursedOreQuarry);
    final catWorker = findUnit(RefineryVeinType.catalystCondenser);

    final int gold = goldWorker == null
        ? 0
        : max(1, (elapsedHours * 35 * goldWorker.generation).round());
    final int ore = oreWorker == null
        ? 0
        : max(1, (elapsedHours * 9 * oreWorker.generation).round());
    final int catTicks = catWorker == null
        ? 0
        : (elapsedHours / 3.0 * (1 + (catWorker.generation - 1) * 0.25)).floor();

    int slag = 0;
    int solar = 0;
    int quick = 0;
    for (int i = 0; i < catTicks; i++) {
      final roll = (currentMs ~/ 1000 + i) % 3;
      if (roll == 0) {
        slag++;
      } else if (roll == 1) {
        solar++;
      } else {
        quick++;
      }
    }

    return RefineryClaimResult(
      gold: gold,
      ore: ore,
      brimSlag: slag,
      solarIron: solar,
      quicksilver: quick,
    );
  }

  RefineryClaimResult claimAll(
    List<UnitEntity> reserves, {
    int? nowMs,
  }) {
    final currentMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final result = previewAccrued(reserves, nowMs: currentMs);
    if (!result.isEmpty) {
      _lastClaimMs = currentMs;
      _save();
      notifyListeners();
    }
    return result;
  }

  /// Test helper to fast-forward elapsed time.
  void setLastClaimMsForTesting(int ms) {
    _lastClaimMs = ms;
  }
}

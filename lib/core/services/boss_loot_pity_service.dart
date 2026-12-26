import 'package:shared_preferences/shared_preferences.dart';

/// Tracks boss clear streak without a rare/forged bonus drop and guarantees
/// an upgraded bonus reward when pity reaches [pityThreshold].
class BossLootPityService {
  BossLootPityService._();
  static final BossLootPityService instance = BossLootPityService._();
  factory BossLootPityService() => instance;

  static const int pityThreshold = 5;
  static const String _keyCounter = 'boss_loot_pity_count_v1';

  int _clearsWithoutRare = 0;
  bool _initialized = false;

  int get clearsWithoutRare => _clearsWithoutRare;
  int get remainingUntilGuarantee => (pityThreshold - _clearsWithoutRare).clamp(0, pityThreshold);
  bool get isGuaranteeActive => _clearsWithoutRare >= pityThreshold - 1;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _clearsWithoutRare = (prefs.getInt(_keyCounter) ?? 0).clamp(0, pityThreshold - 1);
      _initialized = true;
    } catch (_) {}
  }

  Future<void> _persist() async {
    if (!_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyCounter, _clearsWithoutRare);
    } catch (_) {}
  }

  /// Records a rewarded boss attempt.
  /// Returns `true` if this attempt triggers the pity guarantee (caller should
  /// upgrade/grant a bonus Epic+ relic or Forge Core).
  bool recordBossAttempt({required bool wonBonusRelic}) {
    if (wonBonusRelic) {
      _clearsWithoutRare = 0;
      _persist();
      return false;
    }
    _clearsWithoutRare++;
    if (_clearsWithoutRare >= pityThreshold) {
      _clearsWithoutRare = 0;
      _persist();
      return true;
    }
    _persist();
    return false;
  }

  void resetForTesting() {
    _clearsWithoutRare = 0;
    _initialized = false;
  }
}

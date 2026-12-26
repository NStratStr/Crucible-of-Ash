import 'package:shared_preferences/shared_preferences.dart';

/// Tracks daily rewarded run caps for endgame modes so players can always
/// practice, while progression materials are paced across days/weeks.
class DailyRewardLimitsService {
  DailyRewardLimitsService._();
  static final DailyRewardLimitsService instance = DailyRewardLimitsService._();
  factory DailyRewardLimitsService() => instance;

  static const int maxTowerRewardsPerDay = 2;
  static const int maxDelveRewardsPerDay = 3;
  static const int maxArenaRewardsPerDay = 5;

  static const String _keyDate = 'daily_limits_date';
  static const String _keyTowerUsed = 'daily_tower_used';
  static const String _keyDelveUsed = 'daily_delve_used';
  static const String _keyArenaUsed = 'daily_arena_used';

  String _lastDate = '';
  int _towerUsed = 0;
  int _delveUsed = 0;
  int _arenaUsed = 0;
  bool _initialized = false;

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  void _rolloverIfNeeded() {
    final today = _todayString();
    if (_lastDate != today) {
      _lastDate = today;
      _towerUsed = 0;
      _delveUsed = 0;
      _arenaUsed = 0;
      if (_initialized) {
        _persist();
      }
    }
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastDate = prefs.getString(_keyDate) ?? '';
      _towerUsed = prefs.getInt(_keyTowerUsed) ?? 0;
      _delveUsed = prefs.getInt(_keyDelveUsed) ?? 0;
      _arenaUsed = prefs.getInt(_keyArenaUsed) ?? 0;
      _initialized = true;
      _rolloverIfNeeded();
    } catch (_) {}
  }

  Future<void> _persist() async {
    if (!_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyDate, _lastDate);
      await prefs.setInt(_keyTowerUsed, _towerUsed);
      await prefs.setInt(_keyDelveUsed, _delveUsed);
      await prefs.setInt(_keyArenaUsed, _arenaUsed);
    } catch (_) {}
  }

  int get towerRemaining {
    _rolloverIfNeeded();
    return (maxTowerRewardsPerDay - _towerUsed).clamp(0, maxTowerRewardsPerDay);
  }

  int get delveRemaining {
    _rolloverIfNeeded();
    return (maxDelveRewardsPerDay - _delveUsed).clamp(0, maxDelveRewardsPerDay);
  }

  int get arenaRemaining {
    _rolloverIfNeeded();
    return (maxArenaRewardsPerDay - _arenaUsed).clamp(0, maxArenaRewardsPerDay);
  }

  /// Consumes 1 daily Tower reward slot. Returns true if rewards should be granted.
  bool consumeTowerReward() {
    _rolloverIfNeeded();
    if (_towerUsed >= maxTowerRewardsPerDay) return false;
    _towerUsed++;
    _persist();
    return true;
  }

  /// Consumes 1 daily Delve reward slot. Returns true if rewards should be granted.
  bool consumeDelveReward() {
    _rolloverIfNeeded();
    if (_delveUsed >= maxDelveRewardsPerDay) return false;
    _delveUsed++;
    _persist();
    return true;
  }

  /// Consumes 1 daily Arena reward slot. Returns true if rewards should be granted.
  bool consumeArenaReward() {
    _rolloverIfNeeded();
    if (_arenaUsed >= maxArenaRewardsPerDay) return false;
    _arenaUsed++;
    _persist();
    return true;
  }

  /// Human-readable countdown until local midnight daily reset (e.g. "4h 12m").
  static String formattedTimeUntilReset({DateTime? now}) {
    final current = now ?? DateTime.now();
    final nextMidnight = DateTime(current.year, current.month, current.day + 1);
    final diff = nextMidnight.difference(current);
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }
}

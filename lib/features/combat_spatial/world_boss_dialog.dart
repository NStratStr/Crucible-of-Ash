import 'package:flutter/material.dart';
import '../../core/services/boss_loot_pity_service.dart';
import 'world_boss_service.dart';

class WorldBossDialog extends StatefulWidget {
  final int sculptorLevel;
  final VoidCallback onChallenge;

  const WorldBossDialog({
    super.key,
    required this.sculptorLevel,
    required this.onChallenge,
  });

  static Future<void> show(
    BuildContext context, {
    required int sculptorLevel,
    required VoidCallback onChallenge,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => WorldBossDialog(
        sculptorLevel: sculptorLevel,
        onChallenge: onChallenge,
      ),
    );
  }

  @override
  State<WorldBossDialog> createState() => _WorldBossDialogState();
}

class _WorldBossDialogState extends State<WorldBossDialog> {
  int _activeTab = 0; // 0 = Rewards & Odds, 1 = Leaderboard
  Future<List<WorldBossLeaderboardEntry>>? _leaderboardFuture;

  @override
  void initState() {
    super.initState();
    _leaderboardFuture = WorldBossService().fetchTopScores(boss: WorldBossService.activeBoss);
  }

  String _fmtNum(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final remaining = s.length - i;
      buf.write(s[i]);
      if (remaining > 1 && remaining % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final svc = WorldBossService();
    final boss = WorldBossService.activeBoss;
    final bestDmg = svc.bestDamage;
    final currentTier = WorldBossService.tierForDamage(bestDmg);
    final remaining = svc.attemptsRemaining;
    final pity = BossLootPityService();

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 530,
        constraints: const BoxConstraints(maxHeight: 540),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF221417), Color(0xFF0E0C12)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: boss.accentColor.withValues(alpha: 0.72), width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Boss Header
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: boss.accentColor.withValues(alpha: 0.8), width: 1.3),
                    color: const Color(0xFF141118),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    boss.avatarAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(Icons.whatshot, color: boss.accentColor, size: 24),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              boss.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: boss.accentColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: boss.accentColor.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: boss.accentColor.withValues(alpha: 0.55)),
                            ),
                            child: Text(
                              boss.titleTag,
                              style: TextStyle(
                                color: boss.accentColor,
                                fontSize: 8.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_fmtNum(WorldBossService.bossMaxHp)} HP • ${WorldBossService.raidDurationSeconds}s Raid • Daily Rewards: $remaining/${WorldBossService.maxDailyRewards}',
                        style: const TextStyle(color: Colors.white60, fontSize: 9.5),
                      ),
                      Text(
                        '${boss.affixLabel} • ${boss.weaknessLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFFFE082), fontSize: 9.0),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Status Strip: Best Damage + Pity Counter + Rotation Preview
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                _statusChip(
                  icon: Icons.military_tech,
                  color: currentTier.color,
                  label: 'BEST: ${_fmtNum(bestDmg)} (${currentTier.label})',
                ),
                _statusChip(
                  icon: Icons.auto_awesome,
                  color: pity.isGuaranteeActive ? const Color(0xFFFFD54F) : const Color(0xFFBA68C8),
                  label: pity.isGuaranteeActive
                      ? 'PITY READY: EPIC+ RELIC NEXT!'
                      : 'PITY: ${pity.clearsWithoutRare}/${BossLootPityService.pityThreshold} (Epic+ Guarantee)',
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Tab Switcher
            Row(
              children: [
                Expanded(
                  child: _tabButton(
                    index: 0,
                    icon: Icons.card_giftcard,
                    label: 'REWARDS & ODDS',
                    accent: boss.accentColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _tabButton(
                    index: 1,
                    icon: Icons.leaderboard,
                    label: 'TOP RAIDERS',
                    accent: boss.accentColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Tab Body
            Flexible(
              child: _activeTab == 0 ? _buildRewardsTab(bestDmg) : _buildLeaderboardTab(boss),
            ),
            const SizedBox(height: 8),

            // Rotation Strip
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('ROTATION: ', style: TextStyle(color: Colors.white38, fontSize: 8.5, fontWeight: FontWeight.bold)),
                ...WorldBossService.rotation.map((r) {
                  final bool isToday = r.id == boss.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: isToday ? r.accentColor.withValues(alpha: 0.22) : const Color(0xFF15131B),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: isToday ? r.accentColor : Colors.white12),
                      ),
                      child: Text(
                        r.id == 'ashen_pyre'
                            ? 'Pyre'
                            : (r.id == 'blighted_marrow'
                                ? 'Marrow'
                                : (r.id == 'abyssal_eclipse' ? 'Eclipse' : r.titleTag)),
                        style: TextStyle(
                          color: isToday ? r.accentColor : Colors.white54,
                          fontSize: 8.0,
                          fontWeight: isToday ? FontWeight.w900 : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
            const SizedBox(height: 10),

            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onChallenge();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: remaining > 0 ? boss.accentColor : const Color(0xFF37474F),
                foregroundColor: remaining > 0 ? Colors.black : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.whatshot, size: 18),
              label: Text(
                remaining > 0
                    ? 'CHALLENGE ${boss.titleTag} ($remaining/${WorldBossService.maxDailyRewards} REWARDS)'
                    : 'PRACTICE ${boss.titleTag} (0/${WorldBossService.maxDailyRewards} REWARDS)',
                style: const TextStyle(fontSize: 11.0, fontWeight: FontWeight.w900, letterSpacing: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip({required IconData icon, required Color color, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 8.8, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _tabButton({
    required int index,
    required IconData icon,
    required String label,
    required Color accent,
  }) {
    final bool selected = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.2) : const Color(0xFF14121A),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: selected ? accent : Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: selected ? accent : Colors.white54),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: selected ? accent : Colors.white60,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardsTab(int bestDmg) {
    return ListView.separated(
      shrinkWrap: true,
      itemCount: WorldBossService.tiers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 5),
      itemBuilder: (context, idx) {
        final t = WorldBossService.tiers[idx];
        final bool reached = bestDmg >= t.minDamage && (bestDmg > 0 || t.minDamage == 0);
        final List<String> guar = [
          '${t.guaranteedGold}G',
          '${t.guaranteedOre} Ore',
          if (t.guaranteedSigils > 0) '${t.guaranteedSigils} Sigil${t.guaranteedSigils > 1 ? "s" : ""}',
          if (t.guaranteedCatalysts > 0) '${t.guaranteedCatalysts} Cat.',
        ];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
          decoration: BoxDecoration(
            color: reached ? t.color.withValues(alpha: 0.12) : const Color(0xFF14121A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: reached ? t.color.withValues(alpha: 0.65) : Colors.white12,
              width: reached ? 1.2 : 0.8,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 68,
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: t.color.withValues(alpha: 0.55)),
                ),
                child: Text(
                  t.label,
                  style: TextStyle(color: t.color, fontSize: 8.8, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${t.minDamage == 0 ? "Any DMG (Guaranteed)" : "${_fmtNum(t.minDamage)}+ DMG"} • ${guar.join(" • ")}',
                      style: const TextStyle(color: Colors.white, fontSize: 9.8, fontWeight: FontWeight.bold),
                    ),
                    Text(t.poolSummary, style: const TextStyle(color: Colors.white60, fontSize: 8.8)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLeaderboardTab(WorldBossDefinition boss) {
    return FutureBuilder<List<WorldBossLeaderboardEntry>>(
      future: _leaderboardFuture,
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final entries = snap.data ?? const [];
        if (entries.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No scores recorded for ${boss.name} yet.\nBe the first to claim the top rank!',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 10.5),
              ),
            ),
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 5),
          itemBuilder: (_, idx) {
            final e = entries[idx];
            final tier = WorldBossService.tierForDamage(e.damage);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: e.isCurrentUser ? boss.accentColor.withValues(alpha: 0.14) : const Color(0xFF14121A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: e.isCurrentUser ? boss.accentColor.withValues(alpha: 0.7) : Colors.white12,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '#${idx + 1}',
                      style: TextStyle(
                        color: idx == 0 ? const Color(0xFFFFD54F) : Colors.white70,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      e.playerName + (e.isCurrentUser ? ' (YOU)' : ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10.5),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: tier.color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      e.tierLabel,
                      style: TextStyle(color: tier.color, fontSize: 8.2, fontWeight: FontWeight.w900),
                    ),
                  ),
                  Text(
                    '${_fmtNum(e.damage)} DMG',
                    style: const TextStyle(color: Color(0xFFFFE082), fontWeight: FontWeight.w900, fontSize: 10),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

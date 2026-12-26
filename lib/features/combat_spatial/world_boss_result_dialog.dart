import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/services/boss_loot_pity_service.dart';
import '../../shared/models/relic_entity.dart';
import 'models/spatial_combat_models.dart';
import 'world_boss_service.dart';

class WorldBossResultDialog extends StatelessWidget {
  final WorldBossDefinition boss;
  final WorldBossPayout payout;
  final RelicEntity? forgedRelic;
  final bool triggeredPity;
  final int pityClears;
  final int attemptsRemaining;
  final int rageStacksReached;
  final bool endedByTimer;
  final bool bossDefeated;
  final BattlePerformanceSummary? report;
  final VoidCallback? onChallengeAgain;

  const WorldBossResultDialog({
    super.key,
    required this.boss,
    required this.payout,
    this.forgedRelic,
    this.triggeredPity = false,
    required this.pityClears,
    required this.attemptsRemaining,
    this.rageStacksReached = 0,
    this.endedByTimer = false,
    this.bossDefeated = false,
    this.report,
    this.onChallengeAgain,
  });

  static Future<void> show(
    BuildContext context, {
    required WorldBossDefinition boss,
    required WorldBossPayout payout,
    RelicEntity? forgedRelic,
    bool triggeredPity = false,
    required int pityClears,
    required int attemptsRemaining,
    int rageStacksReached = 0,
    bool endedByTimer = false,
    bool bossDefeated = false,
    BattlePerformanceSummary? report,
    VoidCallback? onChallengeAgain,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => WorldBossResultDialog(
        boss: boss,
        payout: payout,
        forgedRelic: forgedRelic,
        triggeredPity: triggeredPity,
        pityClears: pityClears,
        attemptsRemaining: attemptsRemaining,
        rageStacksReached: rageStacksReached,
        endedByTimer: endedByTimer,
        bossDefeated: bossDefeated,
        report: report,
        onChallengeAgain: onChallengeAgain,
      ),
    );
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

  Color _relicColor(RelicRarity rarity) {
    switch (rarity) {
      case RelicRarity.legendary:
        return const Color(0xFFFFD54F);
      case RelicRarity.epic:
        return const Color(0xFFCE93D8);
      case RelicRarity.rare:
        return const Color(0xFF64B5F6);
      default:
        return const Color(0xFFB0BEC5);
    }
  }

  String _relicStatSummary(RelicEntity relic) {
    final stats = <String>[
      if (relic.bonusAttack > 0) '+${relic.bonusAttack} ATK',
      if (relic.bonusDefense > 0) '+${relic.bonusDefense} DEF',
      if (relic.bonusHp > 0) '+${relic.bonusHp} HP',
      if (relic.bonusSpeed > 0) '+${relic.bonusSpeed} SPD',
      if (relic.bonusCritRate > 0) '+${(relic.bonusCritRate * 100).round()}% CRIT',
    ];
    return stats.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final tier = payout.tier;
    final tiers = WorldBossService.tiers;
    final int mythicCap = tiers.last.minDamage;
    final double ratio = (payout.damageDealt / mythicCap).clamp(0.0, 1.0);
    final nextTier = tiers.where((t) => t.minDamage > payout.damageDealt).firstOrNull;
    final String nextLabel = nextTier != null
        ? '+${_fmtNum(nextTier.minDamage - payout.damageDealt)} to ${nextTier.label}'
        : 'MAX TIER ACHIEVED!';

    final String headline = bossDefeated
        ? 'WORLD BOSS SLAIN!'
        : (endedByTimer ? 'RAID TIMER COMPLETE' : 'WORLD BOSS RECKONING');

    final String? durationStr = report != null ? '${report!.durationSeconds.round()}s' : null;
    final String subtitle = [
      boss.name,
      ?durationStr,
      'Rage x$rageStacksReached',
    ].join(' • ');

    final List<CombatUnitPerformance> sortedUnits = report != null
        ? (List<CombatUnitPerformance>.from(report!.unitStats)
          ..sort((a, b) => b.damageDealt.compareTo(a.damageDealt)))
        : const [];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Container(
        width: 540,
        constraints: const BoxConstraints(maxHeight: 580),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF241418), Color(0xFF0E0C12)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tier.color.withValues(alpha: 0.85), width: 1.8),
          boxShadow: [
            BoxShadow(color: tier.color.withValues(alpha: 0.25), blurRadius: 24, spreadRadius: 2),
            const BoxShadow(color: Colors.black87, blurRadius: 20),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header Bar
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tier.color, width: 1.5),
                    color: const Color(0xFF141118),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    boss.avatarAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(Icons.whatshot, color: tier.color, size: 22),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        style: TextStyle(
                          color: tier.color,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1622),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '$attemptsRemaining/${WorldBossService.maxDailyRewards} Daily',
                    style: const TextStyle(color: Colors.white70, fontSize: 9.0, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Scrollable body for landscape mobile safety (852x393)
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 2. Hero Tier & Damage Card
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tier.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tier.color.withValues(alpha: 0.65), width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: tier.color.withValues(alpha: 0.24),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: tier.color, width: 1.2),
                                ),
                                child: Text(
                                  tier.label,
                                  style: TextStyle(
                                    color: tier.color,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${_fmtNum(payout.damageDealt)} DMG',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              if (payout.isNewBest)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFD54F).withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFFFD54F)),
                                  ),
                                  child: const Text(
                                    '★ NEW BEST!',
                                    style: TextStyle(
                                      color: Color(0xFFFFD54F),
                                      fontSize: 9.0,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LayoutBuilder(
                            builder: (ctx, box) {
                              final w = box.maxWidth;
                              return Stack(
                                children: [
                                  Container(
                                    height: 8,
                                    width: w,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF282026),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  Container(
                                    height: 8,
                                    width: w * ratio,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [const Color(0xFFCD7F32), tier.color],
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  ...tiers.skip(1).map((t) {
                                    final x = (t.minDamage / mythicCap).clamp(0.0, 1.0) * w;
                                    return Positioned(
                                      left: (x - 1).clamp(0.0, max(0.0, w - 2)),
                                      top: 0,
                                      bottom: 0,
                                      child: Container(
                                        width: 2,
                                        color: payout.damageDealt >= t.minDamage ? Colors.white : Colors.white38,
                                      ),
                                    );
                                  }),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${(tier.poolBonusChance * 100).round()}% Bonus Pool Odds',
                                style: const TextStyle(color: Colors.white60, fontSize: 9.0, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                nextLabel,
                                style: TextStyle(
                                  color: nextTier == null ? const Color(0xFFFFD54F) : Colors.white70,
                                  fontSize: 9.0,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 3. Guaranteed Tier Rewards
                    if (payout.isPracticeRun)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF181924),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: const Text(
                          'PRACTICE RUN — Daily rewards (2/2) already claimed today. Personal Best & Leaderboard updated!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 10.0, fontWeight: FontWeight.bold),
                        ),
                      )
                    else ...[
                      const Text(
                        'GUARANTEED REWARDS',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _rewardChip(Icons.monetization_on, '+${_fmtNum(payout.gold)} Gold', const Color(0xFFFFD54F)),
                          _rewardChip(Icons.diamond_outlined, '+${_fmtNum(payout.ore)} Cursed Ore', const Color(0xFF26A69A)),
                          if (payout.sigils > 0)
                            _rewardChip(
                              Icons.military_tech,
                              '+${payout.sigils} Sigil${payout.sigils > 1 ? "s" : ""}',
                              const Color(0xFFFF80AB),
                            ),
                          if (payout.catalysts > 0)
                            _rewardChip(
                              Icons.science_outlined,
                              '+${payout.catalysts} Catalyst${payout.catalysts > 1 ? "s" : ""}',
                              const Color(0xFFFF9100),
                            ),
                          if (payout.familiarCores > 0)
                            _rewardChip(
                              Icons.pets,
                              '+${payout.familiarCores} Familiar Core${payout.familiarCores > 1 ? "s" : ""}',
                              const Color(0xFFBA68C8),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // 4. Bonus Loot Pool Reveal Card
                      _buildBonusPoolCard(),
                    ],

                    // 5. Squad Performance Breakdown
                    if (sortedUnits.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF13111A),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'SQUAD PERFORMANCE',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 5),
                            ...sortedUnits.map((u) {
                              final totalDmg = report!.totalDamageDealt;
                              final share = totalDmg > 0 ? (u.damageDealt / totalDmg).clamp(0.0, 1.0) : 0.0;
                              final support = u.healingDone + u.shieldingDone;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 96,
                                      child: Text(
                                        u.unitName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white70, fontSize: 9.0, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: LinearProgressIndicator(
                                          value: share,
                                          backgroundColor: const Color(0xFF262333),
                                          valueColor: AlwaysStoppedAnimation<Color>(tier.color),
                                          minHeight: 5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${_fmtNum(u.damageDealt)} (${(share * 100).round()}%)',
                                      style: const TextStyle(color: Color(0xFF80D8FF), fontSize: 8.5, fontWeight: FontWeight.bold),
                                    ),
                                    if (support > 0) ...[
                                      const SizedBox(width: 5),
                                      Text(
                                        '+${_fmtNum(support)} SUP',
                                        style: const TextStyle(color: Color(0xFF69F0AE), fontSize: 8.0, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 6. Footer Action Buttons
            Row(
              children: [
                if (onChallengeAgain != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onChallengeAgain!();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFFE082),
                        side: BorderSide(color: boss.accentColor.withValues(alpha: 0.75)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(
                        attemptsRemaining > 0
                            ? 'CHALLENGE AGAIN ($attemptsRemaining/${WorldBossService.maxDailyRewards})'
                            : 'PRACTICE AGAIN',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.0, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tier.color,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: const Icon(Icons.check_circle, size: 16),
                    label: const Text(
                      'CLAIM & CONTINUE',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rewardChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }

  Widget _buildBonusPoolCard() {
    if (forgedRelic != null) {
      final accent = _relicColor(forgedRelic!.rarity);
      final badge = triggeredPity ? '★ PITY 5/5 GUARANTEE' : '★ BONUS POOL WIN';
      final stats = _relicStatSummary(forgedRelic!);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent.withValues(alpha: 0.85), width: 1.3),
        ),
        child: Row(
          children: [
            Icon(Icons.auto_awesome, color: accent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    badge,
                    style: TextStyle(color: accent, fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
                  ),
                  Text(
                    forgedRelic!.name,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                  Text(
                    '${forgedRelic!.rarity.name.toUpperCase()} • ${forgedRelic!.slot.armatureSlotName}${stats.isNotEmpty ? " • $stats" : ""}',
                    style: const TextStyle(color: Colors.white70, fontSize: 9.0),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (payout.bonusItemLabel.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFBA68C8).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFBA68C8).withValues(alpha: 0.75)),
        ),
        child: Row(
          children: [
            const Icon(Icons.card_giftcard, color: Color(0xFFCE93D8), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '★ BONUS POOL WIN: ${payout.bonusItemLabel}',
                style: const TextStyle(color: Color(0xFFE1BEE7), fontSize: 10.5, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF15131C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_bottom, color: Colors.white38, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Bonus Pool (${(payout.tier.poolBonusChance * 100).round()}% odds) — No extra pool drop this run',
              style: const TextStyle(color: Colors.white54, fontSize: 9.5),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFBA68C8).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFFBA68C8).withValues(alpha: 0.5)),
            ),
            child: Text(
              'Pity: $pityClears/${BossLootPityService.pityThreshold} toward Epic+ Relic',
              style: const TextStyle(color: Color(0xFFCE93D8), fontSize: 8.2, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

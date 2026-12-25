import 'package:flutter/material.dart';
import 'world_boss_service.dart';

class WorldBossDialog extends StatelessWidget {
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
    final bestDmg = svc.bestDamage;
    final currentTier = WorldBossService.tierForDamage(bestDmg);
    final remaining = svc.attemptsRemaining;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 520),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF241311), Color(0xFF0E0C12)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.7), width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.whatshot, color: Color(0xFFFF9100), size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'WORLD BOSS • DAMAGE TRIAL',
                        style: TextStyle(
                          color: Color(0xFFFFAB40),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      Text(
                        '${WorldBossService.bossName} • ${_fmtNum(WorldBossService.bossMaxHp)} HP • Daily Rewards: $remaining/${WorldBossService.maxDailyRewards}',
                        style: const TextStyle(color: Colors.white60, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF281812),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: currentTier.color.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    'BEST: ${_fmtNum(bestDmg)} (${currentTier.label})',
                    style: TextStyle(
                      color: currentTier.color,
                      fontSize: 9.0,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Deal as much damage as possible before falling or time runs out. Every attempt grants your tier\'s guaranteed payout plus a chance at bonus loot pool items!',
              style: TextStyle(color: Colors.white70, fontSize: 10.5),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: WorldBossService.tiers.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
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
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
                          width: 72,
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.color.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: t.color.withValues(alpha: 0.55)),
                          ),
                          child: Text(
                            t.label,
                            style: TextStyle(
                              color: t.color,
                              fontSize: 9.0,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${t.minDamage == 0 ? "Any Damage (Guaranteed)" : "${_fmtNum(t.minDamage)}+ DMG"} • ${guar.join(" • ")}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.0,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                t.poolSummary,
                                style: const TextStyle(color: Colors.white60, fontSize: 9.0),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                onChallenge();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: remaining > 0 ? const Color(0xFFE65100) : const Color(0xFF37474F),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.whatshot, size: 18),
              label: Text(
                remaining > 0
                    ? 'CHALLENGE WORLD BOSS ($remaining/${WorldBossService.maxDailyRewards} REWARDS)'
                    : 'PRACTICE WORLD BOSS (0/${WorldBossService.maxDailyRewards} REWARDS)',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

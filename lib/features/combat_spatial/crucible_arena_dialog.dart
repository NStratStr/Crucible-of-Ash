import 'package:flutter/material.dart';
import '../../core/services/daily_reward_limits_service.dart';
import '../../core/combat_math.dart';
import '../../shared/models/unit_entity.dart';

class ArenaChallengerTeam {
  final String id;
  final String title;
  final String subtitle;
  final int recommendedLevel;
  final int rewardGold;
  final int rewardSigils;
  final List<UnitEntity> enemies;

  const ArenaChallengerTeam({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.recommendedLevel,
    required this.rewardGold,
    required this.rewardSigils,
    required this.enemies,
  });
}

class CrucibleArenaDialog extends StatelessWidget {
  final int sculptorLevel;
  final int pvpWins;
  final int pvpLosses;
  final void Function(ArenaChallengerTeam challenger) onChallenge;

  const CrucibleArenaDialog({
    super.key,
    required this.sculptorLevel,
    this.pvpWins = 0,
    this.pvpLosses = 0,
    required this.onChallenge,
  });

  static List<ArenaChallengerTeam> buildChallengers() {
    return [
      ArenaChallengerTeam(
        id: 'pvp_initiate_trio',
        title: 'INITIATE VANGUARD (TEENY PVP TEAM)',
        subtitle: 'Lv.3 Rival Sculptor + Iron Footman • Warm-up Arena Duel',
        recommendedLevel: 3,
        rewardGold: 180,
        rewardSigils: 1,
        enemies: [
          UnitEntity(
            id: 'pvp_rival_warden_1',
            speciesId: 'ironclad_warden_male',
            name: 'Rival Warden',
            customAvatarAsset: 'assets/images/sculptors/ironclad_warden_male.png',
            generation: 2,
            rarity: UnitRarity.rare,
            archetype: Archetype.juggernaut,
            slot: FormationSlot.front1,
            level: 3,
            maxLevel: 30,
            currentHp: 850,
            maxHp: 850,
            attack: 115,
            defense: 130,
            speed: 98,
            critRate: 0.12,
            nativeTraitId: 'iron_bastion',
            lineageAncestors: const [],
          ),
          UnitEntity(
            id: 'pvp_rival_footman_1',
            speciesId: 'iron_footman',
            name: 'Rival Footman',
            customAvatarAsset: 'assets/images/iron_footman_idle.png',
            generation: 1,
            rarity: UnitRarity.uncommon,
            archetype: Archetype.juggernaut,
            slot: FormationSlot.front2,
            level: 3,
            maxLevel: 10,
            currentHp: 680,
            maxHp: 680,
            attack: 95,
            defense: 110,
            speed: 92,
            nativeTraitId: 'iron_bastion',
            lineageAncestors: const [],
          ),
        ],
      ),
      ArenaChallengerTeam(
        id: 'pvp_sanguine_duelists',
        title: 'SANGUINE CONCLAVE (MID PVP)',
        subtitle: 'Lv.7 Blood Alchemist + Pyre Lancer • High Crit & Drain',
        recommendedLevel: 7,
        rewardGold: 360,
        rewardSigils: 2,
        enemies: [
          UnitEntity(
            id: 'pvp_rival_alchemist_2',
            speciesId: 'blood_alchemist_male',
            name: 'Rival Alchemist',
            customAvatarAsset: 'assets/images/sculptors/blood_alchemist_male.png',
            generation: 3,
            rarity: UnitRarity.epic,
            archetype: Archetype.occultist,
            slot: FormationSlot.back1,
            level: 7,
            maxLevel: 30,
            currentHp: 1350,
            maxHp: 1350,
            attack: 195,
            defense: 120,
            speed: 116,
            critRate: 0.20,
            nativeTraitId: 'sanguine_siphon',
            lineageAncestors: const [],
          ),
          UnitEntity(
            id: 'pvp_rival_lancer_2',
            speciesId: 'pyre_lancer',
            name: 'Rival Pyre Lancer',
            customAvatarAsset: 'assets/images/pyre_lancer.png',
            generation: 2,
            rarity: UnitRarity.rare,
            archetype: Archetype.skirmisher,
            slot: FormationSlot.front1,
            level: 7,
            maxLevel: 20,
            currentHp: 1250,
            maxHp: 1250,
            attack: 175,
            defense: 115,
            speed: 112,
            nativeTraitId: 'cinder_fury',
            lineageAncestors: const [],
          ),
        ],
      ),
    ];
  }

  static Future<void> show(
    BuildContext context, {
    required int sculptorLevel,
    int pvpWins = 0,
    int pvpLosses = 0,
    required void Function(ArenaChallengerTeam challenger) onChallenge,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => CrucibleArenaDialog(
        sculptorLevel: sculptorLevel,
        pvpWins: pvpWins,
        pvpLosses: pvpLosses,
        onChallenge: onChallenge,
      ),
    );
  }

  String get _rankTitle {
    if (pvpWins >= 10) return 'ASHEN CHAMPION';
    if (pvpWins >= 5) return 'WARLORD';
    if (pvpWins >= 2) return 'GLADIATOR';
    return 'INITIATE';
  }

  @override
  Widget build(BuildContext context) {
    final challengers = buildChallengers();
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1F141A), Color(0xFF0E0D14)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFF5252).withValues(alpha: 0.65), width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.sports_kabaddi, color: Color(0xFFFF5252), size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CRUCIBLE ARENA (ASYNC PVP)',
                        style: TextStyle(color: Color(0xFFFF8A80), fontSize: 13.5, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                      ),
                      Text(
                        'Daily Rewards: ${DailyRewardLimitsService().arenaRemaining}/${DailyRewardLimitsService.maxArenaRewardsPerDay} (practice anytime)',
                        style: const TextStyle(color: Colors.white60, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF281820),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    '$_rankTitle • ${pvpWins}W-${pvpLosses}L',
                    style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...challengers.map((c) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF28161C), Color(0xFF14131C)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: const Color(0xFFFF5252).withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.title, style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 11, fontWeight: FontWeight.w900)),
                          Text(c.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
                          const SizedBox(height: 3),
                          Text(
                            'Reward: +${c.rewardGold} Gold • +${c.rewardSigils} Sigil(s)',
                            style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 9.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onChallenge(c);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB3261E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      child: const Text('DUEL', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

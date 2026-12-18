import 'package:flutter/material.dart';

class SanctuaryBountyItem {
  final String id;
  final String title;
  final String requirementText;
  final String rewardSummary;
  final bool isCompleted;
  final int gold;
  final int ore;
  final int sigils;
  final int brimSlag;
  final int solarIron;
  final int quicksilver;
  final bool grantCinderforgedRelic;

  const SanctuaryBountyItem({
    required this.id,
    required this.title,
    required this.requirementText,
    required this.rewardSummary,
    required this.isCompleted,
    this.gold = 0,
    this.ore = 0,
    this.sigils = 0,
    this.brimSlag = 0,
    this.solarIron = 0,
    this.quicksilver = 0,
    this.grantCinderforgedRelic = false,
  });
}

class SanctuaryBountyDialog extends StatefulWidget {
  final int completedStages;
  final int sculptorLevel;
  final int refinedRelicCount;
  final bool hasTier2Building;
  final Set<String> claimedBountyIds;
  final void Function(SanctuaryBountyItem bounty) onClaimBounty;

  const SanctuaryBountyDialog({
    super.key,
    required this.completedStages,
    required this.sculptorLevel,
    required this.refinedRelicCount,
    required this.hasTier2Building,
    required this.claimedBountyIds,
    required this.onClaimBounty,
  });

  static List<SanctuaryBountyItem> buildBounties({
    required int completedStages,
    required int sculptorLevel,
    required int refinedRelicCount,
    required bool hasTier2Building,
  }) {
    return [
      SanctuaryBountyItem(
        id: 'bounty_vanguard_march',
        title: 'Vanguard March',
        requirementText: 'Clear 2 Campaign Stages ($completedStages / 2)',
        rewardSummary: '+250 Gold • +40 Cursed Ore • +1 Brim-Slag Core',
        isCompleted: completedStages >= 2,
        gold: 250,
        ore: 40,
        brimSlag: 1,
      ),
      SanctuaryBountyItem(
        id: 'bounty_forgemaster_discipline',
        title: "Forgemaster's Discipline",
        requirementText: 'Reach Sculptor Lv. 3 or Refine 1 Relic (Lv.$sculptorLevel • $refinedRelicCount refined)',
        rewardSummary: '+200 Gold • +50 Cursed Ore • +1 Solar-Iron',
        isCompleted: sculptorLevel >= 3 || refinedRelicCount >= 1,
        gold: 200,
        ore: 50,
        solarIron: 1,
      ),
      SanctuaryBountyItem(
        id: 'bounty_catacomb_expedition',
        title: 'Catacomb Expedition',
        requirementText: 'Clear 4 Campaign Stages or Upgrade Any Building to Tier II',
        rewardSummary: '+300 Gold • +1 Bloodline Sigil • +1 Quicksilver',
        isCompleted: completedStages >= 4 || hasTier2Building,
        gold: 300,
        sigils: 1,
        quicksilver: 1,
      ),
      SanctuaryBountyItem(
        id: 'bounty_crucible_trial',
        title: 'Crucible Trial',
        requirementText: 'Reach Sculptor Lv. 4 or Clear 5 Campaign Stages',
        rewardSummary: 'Guaranteed Epic Cinderforged Relic • +400 Gold',
        isCompleted: sculptorLevel >= 4 || completedStages >= 5,
        gold: 400,
        grantCinderforgedRelic: true,
      ),
    ];
  }

  static Future<void> show(
    BuildContext context, {
    required int completedStages,
    required int sculptorLevel,
    required int refinedRelicCount,
    required bool hasTier2Building,
    required Set<String> claimedBountyIds,
    required void Function(SanctuaryBountyItem bounty) onClaimBounty,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => SanctuaryBountyDialog(
        completedStages: completedStages,
        sculptorLevel: sculptorLevel,
        refinedRelicCount: refinedRelicCount,
        hasTier2Building: hasTier2Building,
        claimedBountyIds: claimedBountyIds,
        onClaimBounty: onClaimBounty,
      ),
    );
  }

  @override
  State<SanctuaryBountyDialog> createState() => _SanctuaryBountyDialogState();
}

class _SanctuaryBountyDialogState extends State<SanctuaryBountyDialog> {
  late Set<String> _claimed;

  @override
  void initState() {
    super.initState();
    _claimed = Set<String>.from(widget.claimedBountyIds);
  }

  @override
  Widget build(BuildContext context) {
    final bounties = SanctuaryBountyDialog.buildBounties(
      completedStages: widget.completedStages,
      sculptorLevel: widget.sculptorLevel,
      refinedRelicCount: widget.refinedRelicCount,
      hasTier2Building: widget.hasTier2Building,
    );

    return Dialog(
      backgroundColor: const Color(0xFF0C0D15),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFFFD54F), width: 1.5),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF13141F),
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.assignment_turned_in, color: Color(0xFFFFD54F), size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'SANCTUARY WARBAND BOUNTIES',
                      style: TextStyle(
                        fontFamily: 'serif',
                        color: Color(0xFFFFD54F),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Text(
                'Complete expedition & training milestones to earn Building Catalysts, Cursed Ore, and Cinderforged Relics.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: bounties.length,
                itemBuilder: (context, idx) {
                  final b = bounties[idx];
                  final bool isClaimed = _claimed.contains(b.id);
                  final bool canClaim = b.isCompleted && !isClaimed;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isClaimed
                          ? const Color(0xFF0B0E12)
                          : (canClaim ? const Color(0xFF171E18) : const Color(0xFF12131C)),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isClaimed
                            ? Colors.white12
                            : (canClaim ? const Color(0xFF69F0AE) : Colors.white24),
                        width: canClaim ? 1.4 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.title.toUpperCase(),
                                style: TextStyle(
                                  color: isClaimed ? Colors.white54 : const Color(0xFFFFD54F),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                b.requirementText,
                                style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Rewards: ${b.rewardSummary}',
                                style: TextStyle(
                                  color: b.grantCinderforgedRelic ? const Color(0xFFFF9100) : const Color(0xFF80CBC4),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (isClaimed)
                          const Chip(
                            label: Text('CLAIMED', style: TextStyle(fontSize: 9, color: Colors.white54, fontWeight: FontWeight.bold)),
                            backgroundColor: Color(0xFF181A24),
                          )
                        else
                          ElevatedButton(
                            onPressed: canClaim
                                ? () {
                                    setState(() => _claimed.add(b.id));
                                    widget.onClaimBounty(b);
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: canClaim ? const Color(0xFF00E676) : Colors.white10,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            child: Text(
                              canClaim ? 'CLAIM' : 'LOCKED',
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

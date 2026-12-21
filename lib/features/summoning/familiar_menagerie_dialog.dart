import 'package:flutter/material.dart';
import '../../core/audio/global_audio_service.dart';
import 'familiar_service.dart';

class FamiliarMenagerieDialog extends StatefulWidget {
  final FamiliarService familiarService;
  final int totalGold;
  final ValueChanged<int> onGoldChanged;

  const FamiliarMenagerieDialog({
    super.key,
    required this.familiarService,
    required this.totalGold,
    required this.onGoldChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required FamiliarService familiarService,
    required int totalGold,
    required ValueChanged<int> onGoldChanged,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => FamiliarMenagerieDialog(
        familiarService: familiarService,
        totalGold: totalGold,
        onGoldChanged: onGoldChanged,
      ),
    );
  }

  @override
  State<FamiliarMenagerieDialog> createState() => _FamiliarMenagerieDialogState();
}

class _FamiliarMenagerieDialogState extends State<FamiliarMenagerieDialog> {
  late int _gold;

  @override
  void initState() {
    super.initState();
    _gold = widget.totalGold;
    widget.familiarService.addListener(_onUpdate);
  }

  @override
  void dispose() {
    widget.familiarService.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cores = widget.familiarService.familiarCores;
    final canAfford = _gold >= FamiliarService.summonGoldCost && cores >= 1;
    final active = widget.familiarService.activeFamiliar;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1626), Color(0xFF0E0D14)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE040FB).withValues(alpha: 0.55), width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.pets, color: Color(0xFFE040FB), size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ASHEN FAMILIAR MENAGERIE',
                        style: TextStyle(color: Color(0xFFE040FB), fontSize: 13.5, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                      ),
                      Text(
                        'Cores: $cores • Gold: $_gold (Earn Cores in Ashen Tower / Delve F2+)',
                        style: const TextStyle(color: Colors.white60, fontSize: 9.5),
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
            const SizedBox(height: 12),
            SizedBox(
              height: 275,
              child: ListView(
                children: AshenFamiliarType.values.map((fam) {
                  final rank = widget.familiarService.rankOf(fam);
                  final owned = rank > 0;
                  final isEquipped = active == fam;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          owned ? fam.color.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.03),
                          const Color(0xFF14131C),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: isEquipped ? fam.color : (owned ? fam.color.withValues(alpha: 0.45) : Colors.white12),
                        width: isEquipped ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(fam.icon, color: owned ? fam.color : Colors.white24, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    fam.displayName,
                                    style: TextStyle(
                                      color: owned ? Colors.white : Colors.white38,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    owned ? 'RANK $rank/5' : fam.rarityLabel,
                                    style: TextStyle(
                                      color: owned ? fam.color : Colors.white38,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                fam.bonusSummaryForRank(owned ? rank : 1),
                                style: TextStyle(color: owned ? Colors.white70 : Colors.white38, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                        if (owned)
                          ElevatedButton(
                            onPressed: isEquipped
                                ? () => widget.familiarService.equipFamiliar(null)
                                : () => widget.familiarService.equipFamiliar(fam),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isEquipped ? Colors.white12 : fam.color,
                              foregroundColor: isEquipped ? Colors.white70 : Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            ),
                            child: Text(isEquipped ? 'UNEQUIP' : 'EQUIP', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900)),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: !canAfford
                  ? null
                  : () {
                      setState(() => _gold -= FamiliarService.summonGoldCost);
                      widget.onGoldChanged(_gold);
                      final res = widget.familiarService.summonRandomFamiliar(consumeCore: true);
                      GlobalAudioService().playSfx('sfx_summon.wav', volumeMultiplier: 0.65);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            res.isNew
                                ? 'Summoned new Familiar: ${res.familiar.displayName} (Rank 1)!'
                                : 'Duplicate ${res.familiar.displayName} ranked up to Rank ${res.newRank}/5!',
                          ),
                          backgroundColor: const Color(0xFF4A148C),
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE040FB),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.auto_awesome, size: 18),
              label: Text(
                'SUMMON FAMILIAR (1 CORE • ${FamiliarService.summonGoldCost} GOLD)',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

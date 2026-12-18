import 'package:flutter/material.dart';
import '../../shared/models/unit_entity.dart';

enum DungeonDifficultyTier {
  initiate,
  standard,
  tormentI,
  tormentII,
  tormentIII,
}

extension DungeonDifficultyTierMeta on DungeonDifficultyTier {
  String get label {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 'INITIATE';
      case DungeonDifficultyTier.standard:
        return 'STANDARD';
      case DungeonDifficultyTier.tormentI:
        return 'TORMENT I';
      case DungeonDifficultyTier.tormentII:
        return 'TORMENT II';
      case DungeonDifficultyTier.tormentIII:
        return 'TORMENT III';
    }
  }

  double get enemyHpMult {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0.50;
      case DungeonDifficultyTier.standard:
        return 1.0;
      case DungeonDifficultyTier.tormentI:
        return 1.45;
      case DungeonDifficultyTier.tormentII:
        return 2.0;
      case DungeonDifficultyTier.tormentIII:
        return 2.75;
    }
  }

  double get enemyAtkMult {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0.65;
      case DungeonDifficultyTier.standard:
        return 1.0;
      case DungeonDifficultyTier.tormentI:
        return 1.25;
      case DungeonDifficultyTier.tormentII:
        return 1.55;
      case DungeonDifficultyTier.tormentIII:
        return 1.95;
    }
  }

  double get enemyDefMult {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0.65;
      case DungeonDifficultyTier.standard:
        return 1.0;
      case DungeonDifficultyTier.tormentI:
        return 1.20;
      case DungeonDifficultyTier.tormentII:
        return 1.45;
      case DungeonDifficultyTier.tormentIII:
        return 1.75;
    }
  }

  double get rewardMult {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0.65;
      case DungeonDifficultyTier.standard:
        return 1.0;
      case DungeonDifficultyTier.tormentI:
        return 1.5;
      case DungeonDifficultyTier.tormentII:
        return 2.25;
      case DungeonDifficultyTier.tormentIII:
        return 3.25;
    }
  }

  int get bonusSigils {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0;
      case DungeonDifficultyTier.standard:
        return 0;
      case DungeonDifficultyTier.tormentI:
        return 1;
      case DungeonDifficultyTier.tormentII:
        return 2;
      case DungeonDifficultyTier.tormentIII:
        return 3;
    }
  }

  int get catalystCount {
    switch (this) {
      case DungeonDifficultyTier.initiate:
      case DungeonDifficultyTier.standard:
        return 1;
      case DungeonDifficultyTier.tormentI:
      case DungeonDifficultyTier.tormentII:
        return 2;
      case DungeonDifficultyTier.tormentIII:
        return 3;
    }
  }

  Color get color {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return const Color(0xFF69F0AE);
      case DungeonDifficultyTier.standard:
        return const Color(0xFF80D8FF);
      case DungeonDifficultyTier.tormentI:
        return const Color(0xFFFFB74D);
      case DungeonDifficultyTier.tormentII:
        return const Color(0xFFAB47BC);
      case DungeonDifficultyTier.tormentIII:
        return const Color(0xFFFF5252);
    }
  }

  int get requiredSculptorLevel {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 1;
      case DungeonDifficultyTier.standard:
        return 3;
      case DungeonDifficultyTier.tormentI:
        return 5;
      case DungeonDifficultyTier.tormentII:
        return 8;
      case DungeonDifficultyTier.tormentIII:
        return 12;
    }
  }

  int get requiredStages {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 0;
      case DungeonDifficultyTier.standard:
        return 4;
      case DungeonDifficultyTier.tormentI:
        return 8;
      case DungeonDifficultyTier.tormentII:
      case DungeonDifficultyTier.tormentIII:
        return 10;
    }
  }

  int get requiredChapter {
    switch (this) {
      case DungeonDifficultyTier.initiate:
      case DungeonDifficultyTier.standard:
      case DungeonDifficultyTier.tormentI:
        return 1;
      case DungeonDifficultyTier.tormentII:
        return 2;
      case DungeonDifficultyTier.tormentIII:
        return 3;
    }
  }

  String get requirementLabel {
    switch (this) {
      case DungeonDifficultyTier.initiate:
        return 'Lv.1+';
      case DungeonDifficultyTier.standard:
        return 'Lv.3 & Stage 1-4';
      case DungeonDifficultyTier.tormentI:
        return 'Lv.5 & Stage 1-8';
      case DungeonDifficultyTier.tormentII:
        return 'Lv.8 & Ch.2';
      case DungeonDifficultyTier.tormentIII:
        return 'Lv.12 & Ch.3';
    }
  }

  bool isUnlocked({
    required int sculptorLevel,
    required int completedStages,
    required int maxUnlockedChapter,
  }) {
    if (sculptorLevel < requiredSculptorLevel) return false;
    if (maxUnlockedChapter > requiredChapter) return true;
    if (maxUnlockedChapter < requiredChapter) return false;
    return requiredChapter > 1 || completedStages >= requiredStages;
  }
}

enum EndgameTrialType {
  worldTitan,
  lineageCrypt,
  deathlessCrypt,
  abyssalDescent,
  abyssalDescentII,
  abyssalDescentIII,
}

class EndgameTrialDefinition {
  final EndgameTrialType type;
  final String title;
  final String subtitle;
  final String description;
  final String modifier;
  final String rewardsText;
  final IconData icon;
  final Color themeColor;
  final int requiredSculptorLevel;
  final int requiredStages;
  final int requiredChapter;
  final String requirementLabel;

  const EndgameTrialDefinition({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.modifier,
    required this.rewardsText,
    required this.icon,
    required this.themeColor,
    this.requiredSculptorLevel = 1,
    this.requiredStages = 0,
    this.requiredChapter = 1,
    this.requirementLabel = 'Lv.1+',
  });

  bool isUnlocked({
    required int sculptorLevel,
    required int completedStages,
    required int maxUnlockedChapter,
  }) {
    if (sculptorLevel < requiredSculptorLevel) return false;
    if (maxUnlockedChapter > requiredChapter) return true;
    if (maxUnlockedChapter < requiredChapter) return false;
    return requiredChapter > 1 || completedStages >= requiredStages;
  }
}

class EndgameGauntletDialog extends StatefulWidget {
  final List<UnitEntity>? activeSquad;
  final Set<EndgameTrialType> clearedTrials;
  final int sculptorLevel;
  final int completedStages;
  final int maxUnlockedChapter;

  const EndgameGauntletDialog({
    super.key,
    this.activeSquad,
    this.clearedTrials = const {},
    this.sculptorLevel = 1,
    this.completedStages = 0,
    this.maxUnlockedChapter = 1,
  });

  static const List<EndgameTrialDefinition> trials = [
    EndgameTrialDefinition(
      type: EndgameTrialType.worldTitan,
      title: 'THE ASHEN WORLD TITAN',
      subtitle: 'Chapter-Capping Colossus Siege',
      description: 'Face the colossal Generation 4 Pureblood Titan with 4,500 HP, backed by Void Archons and Iron Harbingers.',
      modifier: 'TITANIC FURY: Boss attacks strike all frontline Vanguard units simultaneously.',
      rewardsText: 'Solar-Iron (Relic Forge) • Legendary Relic • +2,000 Gold',
      icon: Icons.shield,
      themeColor: Color(0xFFD32F2F),
      requiredSculptorLevel: 4,
      requiredStages: 7,
      requiredChapter: 1,
      requirementLabel: 'Lv.4 & Stage 1-7',
    ),
    EndgameTrialDefinition(
      type: EndgameTrialType.lineageCrypt,
      title: 'LINEAGE CRYPT: DEN OF FANGS',
      subtitle: 'Beastline Lineage Trial (2+ Beasts or Skirmishers Required)',
      description: 'A dark cavern teeming with Cerberus Alpha and stealth predators that inflict heavy bleed afflictions.',
      modifier: 'BLOOD MOON: All critical strike damage is amplified by +50%.',
      rewardsText: 'Brim-Slag Cores (Great Crucible) • +800 Gold • +800 Brigade XP',
      icon: Icons.pets,
      themeColor: Color(0xFFFB8C00),
      requiredSculptorLevel: 2,
      requiredStages: 3,
      requiredChapter: 1,
      requirementLabel: 'Lv.2 & Stage 1-3',
    ),
    EndgameTrialDefinition(
      type: EndgameTrialType.deathlessCrypt,
      title: 'LINEAGE CRYPT: TOMB OF THE DEATHLESS',
      subtitle: 'Undead & Occultist Trial (2+ Undead/Occultists Required)',
      description: 'Ancient sepulcher guarded by deathless sorcerers who wield soul-siphoning curses and necrotic rot.',
      modifier: 'GRAVE CHILL: Fallen enemies explode in frigid miasma; healing potency reduced by 25%.',
      rewardsText: 'Quicksilver (Quicksilver Spindle) • +900 Gold • +2 Bloodline Sigils',
      icon: Icons.brightness_3,
      themeColor: Color(0xFF7E57C2),
      requiredSculptorLevel: 3,
      requiredStages: 5,
      requiredChapter: 1,
      requirementLabel: 'Lv.3 & Stage 1-5',
    ),
    EndgameTrialDefinition(
      type: EndgameTrialType.abyssalDescent,
      title: 'ABYSSAL DESCENT: TORMENT I',
      subtitle: 'Affinity Shift Trial',
      description: 'Descend into the dark abyss where Arch-Lich Malgok wields toxic miasma and resurrective thralls.',
      modifier: 'CORROSIVE MIASMA: Non-Occultist units suffer 30 poison damage at start of turn.',
      rewardsText: 'Epic Relic • +1,200 Gold • +1,000 Brigade XP',
      icon: Icons.dark_mode,
      themeColor: Color(0xFF8E24AA),
      requiredSculptorLevel: 5,
      requiredStages: 8,
      requiredChapter: 1,
      requirementLabel: 'Lv.5 & Stage 1-8',
    ),
    EndgameTrialDefinition(
      type: EndgameTrialType.abyssalDescentII,
      title: 'ABYSSAL DESCENT: TORMENT II',
      subtitle: 'Void Corruption Trial',
      description: 'Mutated abyss where void-warped champions deal heavy rot and occult strikes automatically blight.',
      modifier: 'VOID CORRUPTION: Non-Occultists take 45 poison at turn start; Occultist strikes apply Blight.',
      rewardsText: 'Epic/Legendary Relic • +1,600 Gold • +2 Bloodline Sigils',
      icon: Icons.grain,
      themeColor: Color(0xFF5E35B1),
      requiredSculptorLevel: 8,
      requiredStages: 10,
      requiredChapter: 2,
      requirementLabel: 'Lv.8 & Ch.2',
    ),
    EndgameTrialDefinition(
      type: EndgameTrialType.abyssalDescentIII,
      title: 'ABYSSAL DESCENT: TORMENT III',
      subtitle: 'Abyssal Eclipse Siege',
      description: 'Pinnacle abyssal nightmare where the Colossal Void Archon and Arch-Lich unleash dual catastrophic modifiers.',
      modifier: 'ABYSSAL ECLIPSE: Boss cleaves all frontline Vanguard units AND non-Occultists suffer 40 poison damage.',
      rewardsText: 'Guaranteed Legendary Relic • +2,500 Gold • +3 Bloodline Sigils',
      icon: Icons.brightness_auto,
      themeColor: Color(0xFFB71C1C),
      requiredSculptorLevel: 12,
      requiredStages: 10,
      requiredChapter: 3,
      requirementLabel: 'Lv.12 & Ch.3',
    ),
  ];

  static Future<({EndgameTrialType type, DungeonDifficultyTier tier})?> show(
    BuildContext context, {
    List<UnitEntity>? activeSquad,
    Set<EndgameTrialType> clearedTrials = const {},
    int sculptorLevel = 1,
    int completedStages = 0,
    int maxUnlockedChapter = 1,
  }) {
    return showModalBottomSheet<({EndgameTrialType type, DungeonDifficultyTier tier})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EndgameGauntletDialog(
        activeSquad: activeSquad,
        clearedTrials: clearedTrials,
        sculptorLevel: sculptorLevel,
        completedStages: completedStages,
        maxUnlockedChapter: maxUnlockedChapter,
      ),
    );
  }

  @override
  State<EndgameGauntletDialog> createState() => _EndgameGauntletDialogState();
}

class _EndgameGauntletDialogState extends State<EndgameGauntletDialog> {
  DungeonDifficultyTier _selectedTier = DungeonDifficultyTier.initiate;

  List<UnitEntity>? get activeSquad => widget.activeSquad;
  Set<EndgameTrialType> get clearedTrials => widget.clearedTrials;

  int get _beastAndSkirmisherCount {
    if (activeSquad == null) return 2;
    return activeSquad!.where((u) => u.hasBeastLineage).length;
  }

  int get _undeadAndOccultistCount {
    if (activeSquad == null) return 2;
    return activeSquad!.where((u) => u.hasUndeadLineage).length;
  }

  void _onEngageTrial(BuildContext context, EndgameTrialDefinition trial) {
    final bool progUnlocked = trial.isUnlocked(
      sculptorLevel: widget.sculptorLevel,
      completedStages: widget.completedStages,
      maxUnlockedChapter: widget.maxUnlockedChapter,
    );
    if (!progUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${trial.title} requires ${trial.requirementLabel} (Your Sculptor: Lv.${widget.sculptorLevel})!'),
          backgroundColor: const Color(0xFF37474F),
        ),
      );
      return;
    }
    if (!_selectedTier.isUnlocked(
      sculptorLevel: widget.sculptorLevel,
      completedStages: widget.completedStages,
      maxUnlockedChapter: widget.maxUnlockedChapter,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_selectedTier.label} tier requires ${_selectedTier.requirementLabel}!'),
          backgroundColor: const Color(0xFF37474F),
        ),
      );
      return;
    }
    if (trial.type == EndgameTrialType.lineageCrypt) {
      final count = _beastAndSkirmisherCount;
      if (count < 2) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF14141A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFFB8C00), width: 1.5),
            ),
            title: const Row(
              children: [
                Icon(Icons.lock, color: Color(0xFFFB8C00), size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'LINEAGE BARRIER SEALED',
                    style: TextStyle(
                      color: Color(0xFFFB8C00),
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              'The Den of Fangs strictly permits only feral beasts and skirmishers to tread its hallowed earth.\n\nYour active squad has $count / 2 required units. Please configure at least 2 Beast or Skirmisher units in your brigade.',
              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('UNDERSTOOD', style: TextStyle(color: Color(0xFFFB8C00))),
              ),
            ],
          ),
        );
        return;
      }
    } else if (trial.type == EndgameTrialType.deathlessCrypt) {
      final count = _undeadAndOccultistCount;
      if (count < 2) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF14141A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFF7E57C2), width: 1.5),
            ),
            title: const Row(
              children: [
                Icon(Icons.lock, color: Color(0xFF7E57C2), size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'SEPULCHRAL BARRIER SEALED',
                    style: TextStyle(
                      color: Color(0xFF7E57C2),
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              'The Tomb of the Deathless strictly permits only undead and occultist soul-binders to cross its threshold.\n\nYour active squad has $count / 2 required units. Please configure at least 2 Undead or Occultist units in your brigade.',
              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('UNDERSTOOD', style: TextStyle(color: Color(0xFF7E57C2))),
              ),
            ],
          ),
        );
        return;
      }
    }

    Navigator.pop(context, (type: trial.type, tier: _selectedTier));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF101015),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: const Color(0xFFB3261E), width: 1.5),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB3261E).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFB3261E)),
                  ),
                  child: const Icon(Icons.workspace_premium, color: Color(0xFFE5A93C), size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'THE ENDGAME GAUNTLET',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Section 2.3 Macro-Loop: Mastery & Retention',
                        style: TextStyle(
                          color: Color(0xFF8E8EA0),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Difficulty Tier Selector Bar (Higher-Stat Dungeon Modes)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFF15141D),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'DUNGEON STAT TIER:',
                      style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                    ),
                    Text(
                      '${_selectedTier.enemyHpMult.toStringAsFixed(2)}× HP • ${_selectedTier.enemyAtkMult.toStringAsFixed(2)}× ATK • ${_selectedTier.rewardMult.toStringAsFixed(2)}× Loot${_selectedTier.bonusSigils > 0 ? " +${_selectedTier.bonusSigils} Sigils" : ""}',
                      style: TextStyle(color: _selectedTier.color, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: DungeonDifficultyTier.values.map((tier) {
                      final bool isSelected = _selectedTier == tier;
                      final bool tierUnlocked = tier.isUnlocked(
                        sculptorLevel: widget.sculptorLevel,
                        completedStages: widget.completedStages,
                        maxUnlockedChapter: widget.maxUnlockedChapter,
                      );
                      return Padding(
                        padding: EdgeInsets.only(right: tier != DungeonDifficultyTier.tormentIII ? 6 : 0),
                        child: InkWell(
                          onTap: () {
                            if (!tierUnlocked) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${tier.label} tier requires ${tier.requirementLabel} (Your Sculptor: Lv.${widget.sculptorLevel})!'),
                                  backgroundColor: const Color(0xFF37474F),
                                ),
                              );
                              return;
                            }
                            setState(() => _selectedTier = tier);
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? tier.color.withValues(alpha: 0.18)
                                  : (tierUnlocked ? const Color(0xFF0C0B10) : const Color(0xFF08080C)),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isSelected ? tier.color : (tierUnlocked ? Colors.white24 : Colors.white10),
                                width: isSelected ? 1.5 : 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!tierUnlocked) ...[
                                  const Icon(Icons.lock_outline, size: 11, color: Colors.white38),
                                  const SizedBox(width: 4),
                                ],
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tier.label,
                                      style: TextStyle(
                                        color: isSelected ? tier.color : (tierUnlocked ? Colors.white70 : Colors.white38),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    if (!tierUnlocked)
                                      Text(
                                        tier.requirementLabel,
                                        style: const TextStyle(color: Color(0xFFFF8A80), fontSize: 7.5, fontWeight: FontWeight.bold),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Trial Cards
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildGauntletHeroBanner(),
                ...EndgameGauntletDialog.trials.map((t) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildTrialCard(context, t),
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGauntletHeroBanner() {
    final int masteredCount = clearedTrials.length;
    final int totalCount = EndgameGauntletDialog.trials.length;
    final bool isTorment1 = clearedTrials.contains(EndgameTrialType.abyssalDescent);
    final bool isTorment2 = clearedTrials.contains(EndgameTrialType.abyssalDescentII);
    final bool isTorment3 = clearedTrials.contains(EndgameTrialType.abyssalDescentIII);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      height: 96,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFB3261E), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFB3261E).withValues(alpha: 0.3),
            blurRadius: 8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/flayed_butcher.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFF1B1B22)),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.92),
                      Colors.black.withValues(alpha: 0.50),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Text(
                        'THE MACRO TRIALS',
                        style: TextStyle(
                          color: Color(0xFFE5A93C),
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1B22),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: masteredCount > 0 ? const Color(0xFF81C784) : const Color(0xFFE5A93C),
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.emoji_events,
                              size: 10,
                              color: masteredCount > 0 ? const Color(0xFF81C784) : const Color(0xFFE5A93C),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'MASTERY: $masteredCount/$totalCount',
                              style: TextStyle(
                                color: masteredCount > 0 ? const Color(0xFF81C784) : const Color(0xFFE5A93C),
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Text(
                    'ENDGAME SIEGE & LINEAGE CRYPTS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Row(
                    children: [
                      _buildTormentBadge('TORMENT I', isTorment1, const Color(0xFF8E24AA)),
                      const SizedBox(width: 6),
                      _buildTormentBadge('TORMENT II', isTorment2, const Color(0xFF5E35B1)),
                      const SizedBox(width: 6),
                      _buildTormentBadge('TORMENT III', isTorment3, const Color(0xFFB71C1C)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTormentBadge(String label, bool isCleared, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isCleared ? accentColor.withValues(alpha: 0.4) : Colors.black54,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: isCleared ? accentColor : Colors.white24,
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isCleared ? Icons.military_tech : Icons.lock_outline,
            size: 10,
            color: isCleared ? const Color(0xFFFFD54F) : Colors.white38,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.bold,
              color: isCleared ? Colors.white : Colors.white38,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrialCard(BuildContext context, EndgameTrialDefinition trial) {
    final bool isLineageCrypt = trial.type == EndgameTrialType.lineageCrypt;
    final bool isDeathlessCrypt = trial.type == EndgameTrialType.deathlessCrypt;
    final int beastCount = _beastAndSkirmisherCount;
    final int undeadCount = _undeadAndOccultistCount;
    final bool lineageRestricted = (isLineageCrypt && beastCount < 2) || (isDeathlessCrypt && undeadCount < 2);
    final bool progLocked = !trial.isUnlocked(
      sculptorLevel: widget.sculptorLevel,
      completedStages: widget.completedStages,
      maxUnlockedChapter: widget.maxUnlockedChapter,
    );
    final bool isBlocked = lineageRestricted || progLocked;
    final bool isConquered = clearedTrials.contains(trial.type);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF16161E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isConquered ? const Color(0xFF81C784).withValues(alpha: 0.8) : trial.themeColor.withValues(alpha: 0.7),
          width: isConquered ? 1.5 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: trial.themeColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: trial.themeColor),
                  ),
                  child: Icon(trial.icon, color: trial.themeColor, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trial.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trial.subtitle,
                        style: TextStyle(
                          color: trial.themeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isConquered)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B5E20).withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF81C784), width: 1.0),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.emoji_events, size: 11, color: Color(0xFFFFD54F)),
                        SizedBox(width: 3),
                        Text(
                          'CONQUERED',
                          style: TextStyle(
                            color: Color(0xFF81C784),
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              trial.description,
              style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.3),
            ),
            const SizedBox(height: 8),

            // Lineage Restriction info badge if applicable
            if (isLineageCrypt) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: beastCount < 2
                      ? const Color(0xFF2E1010)
                      : const Color(0xFF102810),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: beastCount < 2 ? const Color(0xFFE53935) : const Color(0xFF43A047),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      beastCount < 2 ? Icons.lock : Icons.check_circle,
                      size: 13,
                      color: beastCount < 2 ? const Color(0xFFE53935) : const Color(0xFF43A047),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        beastCount < 2
                            ? 'RESTRICTION: 2+ Beasts/Skirmishers Required ($beastCount / 2 in squad)'
                            : 'RESTRICTION MET: $beastCount Beasts/Skirmishers Ready',
                        style: TextStyle(
                          color: beastCount < 2 ? const Color(0xFFE57373) : const Color(0xFF81C784),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (isDeathlessCrypt) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: undeadCount < 2
                      ? const Color(0xFF2E1010)
                      : const Color(0xFF102810),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: undeadCount < 2 ? const Color(0xFFE53935) : const Color(0xFF43A047),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      undeadCount < 2 ? Icons.lock : Icons.check_circle,
                      size: 13,
                      color: undeadCount < 2 ? const Color(0xFFE53935) : const Color(0xFF43A047),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        undeadCount < 2
                            ? 'RESTRICTION: 2+ Undead/Occultists Required ($undeadCount / 2 in squad)'
                            : 'RESTRICTION MET: $undeadCount Undead/Occultists Ready',
                        style: TextStyle(
                          color: undeadCount < 2 ? const Color(0xFFE57373) : const Color(0xFF81C784),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Modifier badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF101014),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: trial.themeColor.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 14, color: trial.themeColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      trial.modifier,
                      style: TextStyle(
                        color: trial.themeColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Rewards
            Row(
              children: [
                const Icon(Icons.card_giftcard, size: 13, color: Color(0xFFE5A93C)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Yield: ${trial.rewardsText}',
                    style: const TextStyle(color: Color(0xFFE5A93C), fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: Icon(
                  isBlocked
                      ? Icons.lock_outline
                      : (isConquered ? Icons.emoji_events : Icons.sports_kabaddi),
                  size: 16,
                ),
                label: Text(
                  progLocked
                      ? 'REQUIRES ${trial.requirementLabel.toUpperCase()}'
                      : (lineageRestricted
                          ? (isDeathlessCrypt ? 'SEPULCHRE SEALED' : 'LINEAGE SEALED')
                          : (isConquered ? 'REPLAY CONQUERED TRIAL' : 'ENGAGE TRIAL')),
                  style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.0),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isBlocked
                      ? const Color(0xFF424242)
                      : (isConquered ? const Color(0xFF2E7D32) : trial.themeColor),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _onEngageTrial(context, trial),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

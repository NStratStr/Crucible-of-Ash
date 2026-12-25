import 'package:flutter/material.dart';
import '../../shared/models/unit_entity.dart';
import '../relics/relic_service.dart';
import 'models/crucible_skill_tree_models.dart';
import 'models/spatial_combat_models.dart';
import 'spatial_combat_engine.dart';

enum CrucibleHubTab {
  skillTree,
  unitUpgrades,
  squadRoster,
}

class CrucibleSkillTreeDialog extends StatefulWidget {
  final SpatialCombatEngine engine;
  final CrucibleHubTab initialTab;
  final bool embedded;
  final List<UnitEntity>? currentSquadUnits;
  final List<UnitEntity>? reserveUnits;
  final RelicService? relicService;
  final void Function(List<UnitEntity> updatedSquad, List<UnitEntity> updatedReserves)? onSquadUpdated;
  final VoidCallback? onOpenSummoning;
  final VoidCallback? onCommanderIdentityChanged;
  final int maxDeployableUnits;

  const CrucibleSkillTreeDialog({
    super.key,
    required this.engine,
    this.initialTab = CrucibleHubTab.skillTree,
    this.embedded = false,
    this.currentSquadUnits,
    this.reserveUnits,
    this.relicService,
    this.onSquadUpdated,
    this.onOpenSummoning,
    this.onCommanderIdentityChanged,
    this.maxDeployableUnits = 3,
  });

  static Future<void> show(
    BuildContext context,
    SpatialCombatEngine engine, {
    CrucibleHubTab initialTab = CrucibleHubTab.skillTree,
    List<UnitEntity>? currentSquadUnits,
    List<UnitEntity>? reserveUnits,
    RelicService? relicService,
    void Function(List<UnitEntity> updatedSquad, List<UnitEntity> updatedReserves)? onSquadUpdated,
    VoidCallback? onOpenSummoning,
    VoidCallback? onCommanderIdentityChanged,
    int maxDeployableUnits = 3,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CrucibleSkillTreeDialog(
        engine: engine,
        initialTab: initialTab,
        currentSquadUnits: currentSquadUnits,
        reserveUnits: reserveUnits,
        relicService: relicService,
        onSquadUpdated: onSquadUpdated,
        onOpenSummoning: onOpenSummoning,
        onCommanderIdentityChanged: onCommanderIdentityChanged,
        maxDeployableUnits: maxDeployableUnits,
      ),
    );
  }

  @override
  State<CrucibleSkillTreeDialog> createState() => _CrucibleSkillTreeDialogState();
}

class _CrucibleSkillTreeDialogState extends State<CrucibleSkillTreeDialog> {
  late CrucibleHubTab _activeHubTab;
  CrucibleSkillBranch _selectedBranch = CrucibleSkillBranch.wrath;
  String? _selectedSkillId;
  int _selectedCompanionSlot = 1;
  int _laneFilter = 0; // 0 = All, 1 = Top Branch, 2 = Bottom Branch

  @override
  void initState() {
    super.initState();
    _activeHubTab = widget.initialTab;
    final state = widget.engine.skillTreeState;
    final unlocked = state.allSkills.values.where((s) => s.isUnlocked).toList();
    final visibleBranches = state.visibleBranchesForActiveClass;
    if (state.availableSkillPoints > 0 && unlocked.length <= 1 && unlocked.isNotEmpty) {
      _selectedBranch = visibleBranches.contains(unlocked.first.branch)
          ? unlocked.first.branch
          : visibleBranches.first;
      final branchSkills = state.getSkillsForBranch(_selectedBranch);
      final nextUnlockable = branchSkills.where((s) => !s.isUnlocked && state.canUpgradeSkill(s.id)).firstOrNull;
      _selectedSkillId = nextUnlockable?.id ?? unlocked.first.id;
    } else {
      if (!visibleBranches.contains(_selectedBranch) && visibleBranches.isNotEmpty) {
        _selectedBranch = visibleBranches.first;
      }
      final branchSkills = state.getSkillsForBranch(_selectedBranch);
      _selectedSkillId = unlocked.isNotEmpty ? unlocked.first.id : (branchSkills.firstOrNull?.id ?? 'ash_cleave');
    }
  }

  bool _isFirstSkillTutorial(CrucibleSkillTreeState state) {
    return state.availableSkillPoints > 0 &&
        state.allSkills.values.where((s) => s.isUnlocked).length <= 1;
  }

  Color _getBranchColor(CrucibleSkillBranch b) {
    switch (b) {
      case CrucibleSkillBranch.wrath:
        return const Color(0xFFFF5252); // Crimson / Fire
      case CrucibleSkillBranch.bastion:
        return const Color(0xFF00E5FF); // Cyan / Cold Iron / Shield
      case CrucibleSkillBranch.resonance:
        return const Color(0xFFE040FB); // Amethyst / Sanguine Drain
      case CrucibleSkillBranch.miasma:
        return const Color(0xFF69F0AE); // Virulent Emerald / Plague AoE
      case CrucibleSkillBranch.vitae:
        return const Color(0xFF00E676); // Emerald / Life Vitae
      case CrucibleSkillBranch.calamity:
        return const Color(0xFFFF9100); // Amber / Volcanic Calamity
      case CrucibleSkillBranch.apex:
        return const Color(0xFFFFD54F); // Molten Gold
    }
  }

  String _getBranchTitle(CrucibleSkillBranch b) {
    switch (b) {
      case CrucibleSkillBranch.wrath:
        return 'WRATH (ATK)';
      case CrucibleSkillBranch.bastion:
        return 'BASTION (DEF)';
      case CrucibleSkillBranch.resonance:
        return 'SANGUINE (DRAIN)';
      case CrucibleSkillBranch.miasma:
        return 'MIASMA (AOE)';
      case CrucibleSkillBranch.vitae:
        return 'VITAE (HEAL)';
      case CrucibleSkillBranch.calamity:
        return 'CALAMITY (AOE)';
      case CrucibleSkillBranch.apex:
        return 'APEX (ULT)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.engine.skillTreeState;
    final skillsInBranch = state.getSkillsForBranch(_selectedBranch);
    final selectedSkill = _selectedSkillId != null ? state.allSkills[_selectedSkillId] : skillsInBranch.firstOrNull;
    final mq = MediaQuery.of(context);
    final bool isPhone = mq.size.width < 640 || mq.size.height < 540;

    final Widget contentBody = Column(
      children: [
        // Unified Header Bar (Mode Switcher + SP/Gold/Ore Wallet + Respec + Close)
        _buildHeader(state, isPhone: isPhone),

        if (_activeHubTab == CrucibleHubTab.unitUpgrades)
          Expanded(
            child: _buildUnifiedWarbandUpgradesView(isCompact: isPhone),
          )
        else if (_activeHubTab == CrucibleHubTab.squadRoster)
          Expanded(
            child: _buildUnifiedSquadRosterView(isCompact: isPhone),
          )
        else ...[
          // 5 Equipped Slots Bar (compact & scrollable on mobile)
          if (mq.size.height >= 340)
            _buildEquippedSlotsRow(state, isPhone: isPhone),

          // Level-Up Stat Point Allocation Bar
          _buildStatAllocationBar(state, isPhone: isPhone),

          if (_isFirstSkillTutorial(state) && mq.size.height >= 500)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF10241C),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF69F0AE), width: 1.2),
              ),
              child: const Row(
                children: [
                  Icon(Icons.auto_fix_high, color: Color(0xFF69F0AE), size: 15),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Select a glowing skill below and tap [UNLOCK / UPGRADE] to equip your next Skill Slot!',
                      style: TextStyle(
                        color: Color(0xFF69F0AE),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Branch Archetype Tabs + Crown Apex
          _buildBranchTabs(state),

          // Main Body: Branch Pathway & Keystone + Skill Inspector
          Expanded(
            child: Row(
              children: [
                // Left: Branch Skills & Keystone Card
                Expanded(
                  flex: 5,
                  child: _buildBranchSkillPathway(skillsInBranch, state),
                ),

                // Divider
                Container(width: 1, color: Colors.white12),

                // Right: Skill Detail Inspector & Upgrade / Equip Panel
                Expanded(
                  flex: 4,
                  child: _buildSkillDetailInspector(selectedSkill, state, isCompact: isPhone),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    if (widget.embedded) {
      return ColoredBox(
        color: const Color(0xFF10121A),
        child: contentBody,
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isPhone ? 6 : 16,
        vertical: isPhone ? 6 : 24,
      ),
      child: Container(
        width: isPhone ? mq.size.width : 860,
        height: isPhone ? mq.size.height : 620,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF151320), Color(0xFF0C0B12)],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _getBranchColor(_selectedBranch).withValues(alpha: 0.65), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: _getBranchColor(_selectedBranch).withValues(alpha: 0.25),
              blurRadius: 20,
              spreadRadius: 2,
            ),
            const BoxShadow(color: Colors.black87, blurRadius: 24),
          ],
        ),
        child: contentBody,
      ),
    );
  }

  Widget _buildHeader(CrucibleSkillTreeState state, {bool isPhone = false}) {
    final engine = widget.engine;
    final bool isSkillsTab = _activeHubTab == CrucibleHubTab.skillTree;
    final bool isUpgradesTab = _activeHubTab == CrucibleHubTab.unitUpgrades;
    final bool isSquadTab = _activeHubTab == CrucibleHubTab.squadRoster;
    final bool hasSquadTab = widget.currentSquadUnits != null;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isPhone ? 10 : 16, vertical: isPhone ? 6 : 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C1928), Color(0xFF111018)],
        ),
        borderRadius: widget.embedded ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(9)),
        border: Border(
          bottom: BorderSide(color: const Color(0xFFD4AF37).withValues(alpha: 0.35), width: 1.1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Unified Mode Pill 1: Commander Skill Tree
                  InkWell(
                    onTap: () => setState(() => _activeHubTab = CrucibleHubTab.skillTree),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: isSkillsTab ? const Color(0xFF162B20) : const Color(0xFF10121A),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: isSkillsTab ? const Color(0xFF69F0AE) : Colors.white24,
                          width: isSkillsTab ? 1.3 : 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.account_tree_rounded,
                            size: 13,
                            color: isSkillsTab ? const Color(0xFF69F0AE) : Colors.white54,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            state.availableSkillPoints > 0
                                ? 'SKILL TREE (${state.availableSkillPoints}★)'
                                : 'SKILL TREE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: isSkillsTab ? const Color(0xFF69F0AE) : Colors.white70,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Unified Mode Pill 2: Commander & Unit Stat Upgrades
                  InkWell(
                    onTap: () => setState(() => _activeHubTab = CrucibleHubTab.unitUpgrades),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: isUpgradesTab ? const Color(0xFF2D1E12) : const Color(0xFF10121A),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: isUpgradesTab ? const Color(0xFFFFAB40) : Colors.white24,
                          width: isUpgradesTab ? 1.3 : 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shield_rounded,
                            size: 13,
                            color: isUpgradesTab ? const Color(0xFFFFAB40) : Colors.white54,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'UNIT & STAT UPGRADES',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: isUpgradesTab ? const Color(0xFFFFAB40) : Colors.white70,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (hasSquadTab) ...[
                    const SizedBox(width: 6),
                    // Unified Mode Pill 3: Active Squad & Recruited Companions
                    InkWell(
                      onTap: () => setState(() => _activeHubTab = CrucibleHubTab.squadRoster),
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: isSquadTab ? const Color(0xFF102430) : const Color(0xFF10121A),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: isSquadTab ? const Color(0xFF00E5FF) : Colors.white24,
                            width: isSquadTab ? 1.3 : 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.groups_rounded,
                              size: 14,
                              color: isSquadTab ? const Color(0xFF00E5FF) : Colors.white54,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'SQUAD & COMPANIONS',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: isSquadTab ? const Color(0xFF00E5FF) : Colors.white70,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 10),
                  // Shared Currencies: SP + GOLD + ORE
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF263238),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFFFD54F), width: 0.9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.stars, color: Color(0xFFFFD54F), size: 12),
                        const SizedBox(width: 3),
                        Text(
                          '${state.availableSkillPoints} SP',
                          style: const TextStyle(
                            fontSize: 9.2,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFFD54F),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C0A12),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.45), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.monetization_on, size: 12, color: Color(0xFFFFD54F)),
                        const SizedBox(width: 3),
                        Text(
                          '${engine.unboundAshWallet} GOLD',
                          style: const TextStyle(fontSize: 9.0, fontWeight: FontWeight.bold, color: Color(0xFFFFE082)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C0A12),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF80CBC4).withValues(alpha: 0.5), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.diamond_outlined, size: 12, color: Color(0xFF80CBC4)),
                        const SizedBox(width: 3),
                        Text(
                          '${engine.distilledVitaeWallet} ORE',
                          style: const TextStyle(fontSize: 9.0, fontWeight: FontWeight.bold, color: Color(0xFF80CBC4)),
                        ),
                      ],
                    ),
                  ),
                  if (isSkillsTab) ...[
                    const SizedBox(width: 6),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF37474F),
                        foregroundColor: const Color(0xFFFFD54F),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                          side: const BorderSide(color: Color(0xFFFFD54F), width: 0.8),
                        ),
                      ),
                      icon: const Icon(Icons.restart_alt, size: 12, color: Color(0xFFFFD54F)),
                      label: Text(
                        'RESPEC (${SpatialCombatEngine.fullRespecGoldFee}G)',
                        style: const TextStyle(fontSize: 8.8, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () async {
                        const int fee = SpatialCombatEngine.fullRespecGoldFee;
                        if (engine.unboundAshWallet < fee) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Requires $fee Gold to respec Skills & Attributes.'),
                              backgroundColor: Color(0xFFB3261E),
                              duration: Duration(seconds: 2),
                            ),
                          );
                          return;
                        }
                        final bool? confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dCtx) => AlertDialog(
                            backgroundColor: const Color(0xFF14131B),
                            title: const Text(
                              'RESPEC SKILLS & ATTRIBUTES',
                              style: TextStyle(color: Color(0xFFFFD54F), fontSize: 13, fontWeight: FontWeight.w900),
                            ),
                            content: const Text(
                              'Pay $fee Gold to refund all Skill Points, exclusive path locks, Skill Gold/Ore, and Attribute Points so you can test a new build?',
                              style: TextStyle(color: Colors.white70, fontSize: 11.5),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(dCtx).pop(false),
                                child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE5A93C), foregroundColor: Colors.black),
                                onPressed: () => Navigator.of(dCtx).pop(true),
                                child: const Text('RESPEC ($fee G)', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !mounted) return;
                        bool ok = false;
                        setState(() {
                          ok = engine.respecSkillsWithRefund(respecFeeGold: fee);
                        });
                        if (ok) {
                          widget.onCommanderIdentityChanged?.call();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Skills & Attributes respec complete ($fee Gold fee paid)!'),
                              backgroundColor: Color(0xFF2E7D32),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (!widget.embedded) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white70, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatAllocationBar(CrucibleSkillTreeState state, {bool isPhone = false}) {
    final bool hasPoints = state.availableStatPoints > 0;
    Widget buildStatChip({
      required String label,
      required String bonusText,
      required Color color,
      required String statKey,
      required String tooltip,
    }) {
      return Tooltip(
        message: tooltip,
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: hasPoints ? color.withValues(alpha: 0.7) : Colors.white12,
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$label ',
                style: TextStyle(
                  color: color,
                  fontSize: isPhone ? 9.0 : 10.0,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                bonusText,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: isPhone ? 8.5 : 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasPoints) ...[
                const SizedBox(width: 5),
                InkWell(
                  onTap: () {
                    setState(() {
                      if (state.allocateStatPoint(statKey)) {
                        widget.onCommanderIdentityChanged?.call();
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      '+',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 10.0,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF14131B),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: hasPoints ? const Color(0xFFFFD54F).withValues(alpha: 0.75) : Colors.white12,
          width: hasPoints ? 1.2 : 1.0,
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: hasPoints
                    ? const Color(0xFFFFD54F).withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'ATTRIBUTES • ${state.availableStatPoints} PTS (VIT=HP, MGT=ATK, BLK=DEF, AGI=SPD)',
                style: TextStyle(
                  color: hasPoints ? const Color(0xFFFFD54F) : Colors.white54,
                  fontSize: isPhone ? 8.5 : 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            buildStatChip(
              label: 'VIT',
              bonusText: '+${state.allocatedBonusHp} HP',
              color: const Color(0xFF69F0AE),
              statKey: 'vitality',
              tooltip: '+35 Max HP per point',
            ),
            buildStatChip(
              label: 'MGT',
              bonusText: '+${state.allocatedBonusAtk} ATK',
              color: const Color(0xFFFF5252),
              statKey: 'might',
              tooltip: '+8 ATK per point',
            ),
            buildStatChip(
              label: 'BLK',
              bonusText: '+${state.allocatedBonusDef} DEF',
              color: const Color(0xFF40C4FF),
              statKey: 'bulwark',
              tooltip: '+6 DEF per point',
            ),
            buildStatChip(
              label: 'AGI',
              bonusText: '+${state.allocatedBonusSpeed} SPD',
              color: const Color(0xFFFFD54F),
              statKey: 'agility',
              tooltip: '+3 SPD & +1% Crit per point',
            ),
            if (state.totalAllocatedStatPoints > 0)
              InkWell(
                onTap: () {
                  const int fee = SpatialCombatEngine.statResetGoldFee;
                  if (widget.engine.unboundAshWallet < fee) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Requires $fee Gold to reset Attribute Points.'),
                        backgroundColor: Color(0xFFB3261E),
                        duration: Duration(seconds: 2),
                      ),
                    );
                    return;
                  }
                  bool ok = false;
                  setState(() {
                    ok = widget.engine.resetAttributeStatsForGold(feeGold: fee);
                  });
                  if (ok) {
                    widget.onCommanderIdentityChanged?.call();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Attribute Points refunded ($fee Gold)!'),
                        backgroundColor: Color(0xFF2E7D32),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Text(
                    'RESET (${SpatialCombatEngine.statResetGoldFee}G)',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEquippedSlotsRow(CrucibleSkillTreeState state, {bool isPhone = false}) {
    Widget buildSlotBox(int slotIdx) {
      final skill = state.getSkillInSlot(slotIdx);
      final bool isSelected = skill != null && skill.id == _selectedSkillId;
      final Widget inner = Container(
        width: isPhone ? 108 : null,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
        decoration: BoxDecoration(
          color: skill != null ? skill.primaryColor.withValues(alpha: 0.15) : const Color(0xFF1A1C24),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFFFD54F)
                : (skill != null ? skill.borderColor.withValues(alpha: 0.6) : Colors.white12),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: InkWell(
          onTap: () {
            if (skill != null) {
              setState(() {
                _selectedSkillId = skill.id;
                _selectedBranch = skill.branch;
              });
            }
          },
          child: Row(
            children: [
              Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${slotIdx + 1}',
                  style: const TextStyle(fontSize: 8.0, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 4),
              if (skill != null) ...[
                _buildSkillVisualIcon(skill, size: 18),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        skill.name,
                        style: const TextStyle(fontSize: 8.0, color: Colors.white, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${skill.cinderCost}🔥 • R${skill.rank}',
                        style: TextStyle(fontSize: 6.8, color: skill.borderColor),
                      ),
                    ],
                  ),
                ),
              ] else
                const Expanded(
                  child: Text(
                    'EMPTY',
                    style: TextStyle(fontSize: 7.5, color: Colors.white24, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
      );
      final Widget dropTarget = DragTarget<String>(
        onWillAcceptWithDetails: (details) => state.allSkills[details.data]?.isUnlocked == true,
        onAcceptWithDetails: (details) {
          setState(() {
            state.equipSkill(slotIdx, details.data);
            _selectedSkillId = details.data;
          });
        },
        builder: (context, candidateData, rejectedData) => Container(
          decoration: candidateData.isNotEmpty
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF69F0AE), width: 1.5),
                )
              : null,
          child: inner,
        ),
      );
      return isPhone ? dropTarget : Expanded(child: dropTarget);
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isPhone ? 10 : 16, vertical: isPhone ? 5 : 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0C0E14),
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        children: [
          Text(
            isPhone ? 'TRAY (DRAG):' : 'ACTIVE TRAY (5 SLOTS — DRAG SKILLS HERE):',
            style: const TextStyle(
              fontSize: 9.0,
              fontWeight: FontWeight.w900,
              color: Colors.white60,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: isPhone
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: List.generate(5, buildSlotBox)),
                  )
                : Row(children: List.generate(5, buildSlotBox)),
          ),
        ],
      ),
    );
  }

  Widget _buildBranchTabs(CrucibleSkillTreeState state) {
    final bool canSwitchClass = widget.engine.isPreBattlePhase || widget.embedded;

    Widget buildClassPill(SculptorClassArchetype cls, String label, Color col) {
      final bool isActive = state.activeClass == cls;
      return Padding(
        padding: const EdgeInsets.only(right: 5),
        child: InkWell(
          onTap: !canSwitchClass
              ? null
              : () {
                  if (isActive) return;
                  setState(() {
                    state.switchSculptorClass(cls);
                    final sculptor = widget.engine.playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
                    if (sculptor != null) {
                      sculptor.customAssetPath = state.activePortraitAsset;
                    }
                    final branches = state.visibleBranchesForActiveClass;
                    _selectedBranch = branches.first;
                    _laneFilter = 0;
                    _selectedSkillId = state.getSkillsForBranch(_selectedBranch).firstOrNull?.id;
                  });
                  widget.onCommanderIdentityChanged?.call();
                },
          borderRadius: BorderRadius.circular(5),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
            decoration: BoxDecoration(
              color: isActive ? col.withValues(alpha: 0.22) : Colors.black38,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: isActive ? col : Colors.white24,
                width: isActive ? 1.4 : 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Image.asset(
                    CrucibleSkillTreeState.portraitAssetFor(cls, state.activeGender),
                    width: 17,
                    height: 17,
                    cacheWidth: 512,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.75),
                    errorBuilder: (_, _, _) => Icon(Icons.person, size: 12, color: col),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    color: isActive ? col : Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget buildGenderPill(SculptorGender gender, String label, IconData icon) {
      final bool isActive = state.activeGender == gender;
      return InkWell(
        onTap: () {
          if (isActive) return;
          setState(() {
            state.activeGender = gender;
            final sculptor = widget.engine.playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
            if (sculptor != null) {
              sculptor.customAssetPath = state.activePortraitAsset;
            }
          });
          widget.onCommanderIdentityChanged?.call();
        },
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFFD4AF37).withValues(alpha: 0.24) : Colors.black38,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: isActive ? const Color(0xFFFFD54F) : Colors.white24,
              width: isActive ? 1.3 : 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: isActive ? const Color(0xFFFFD54F) : Colors.white54),
              const SizedBox(width: 2.5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900,
                  color: isActive ? const Color(0xFFFFD54F) : Colors.white60,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFF141720),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 10),
            buildClassPill(SculptorClassArchetype.forgeBerserker, 'BERSERKER', const Color(0xFFFF7043)),
            buildClassPill(SculptorClassArchetype.ironcladWarden, 'WARDEN', const Color(0xFF42A5F5)),
            buildClassPill(SculptorClassArchetype.bloodAlchemist, 'ALCHEMIST', const Color(0xFFEC407A)),
            const SizedBox(width: 4),
            buildGenderPill(SculptorGender.male, 'M', Icons.male_rounded),
            const SizedBox(width: 4),
            buildGenderPill(SculptorGender.female, 'F', Icons.female_rounded),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: Colors.white12,
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1710),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.45), width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_tree_rounded, size: 14, color: Color(0xFFFFD54F)),
                  const SizedBox(width: 6),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LV. ${state.sculptorLevel}/${CrucibleSkillTreeState.maxSculptorLevel} • ${state.totalPointsSpent}/${state.activeClassTotalTreeRanks} TREE RANKS',
                        style: const TextStyle(
                          fontSize: 8.8,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFFD54F),
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        'LV.30 BUDGET ~35 SP • ${state.availableSkillPoints}★ AVAILABLE NOW',
                        style: TextStyle(
                          fontSize: 7.4,
                          fontWeight: FontWeight.bold,
                          color: state.availableSkillPoints > 0 ? const Color(0xFF69F0AE) : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildSkillVisualIcon(CrucibleSkillNode skill, {double size = 24, bool isLocked = false}) {
    if (skill.iconAsset != null) {
      return Opacity(
        opacity: isLocked ? 0.35 : 1.0,
        child: Image.asset(
          skill.iconAsset!,
          width: size,
          height: size,
          cacheWidth: 256,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(
            isLocked ? Icons.lock_outline : skill.icon,
            color: isLocked ? Colors.white38 : Colors.white,
            size: size * 0.65,
          ),
        ),
      );
    }
    return Icon(
      isLocked ? Icons.lock_outline : skill.icon,
      color: isLocked ? Colors.white38 : Colors.white,
      size: size * 0.65,
    );
  }

  String _tierShortHeader(int tier) {
    switch (tier) {
      case 1:
        return 'T1 • FOUNDATION';
      case 2:
        return 'T2 • SPECIALIZE';
      case 3:
        return 'T3 • MASTERY';
      default:
        return 'T4 • APEX CROWN';
    }
  }

  Widget? _buildKeystoneForBranch(
    CrucibleSkillBranch branch,
    CrucibleSkillTreeState state, {
    bool compact = false,
  }) {
    if (branch == CrucibleSkillBranch.wrath) {
      return _buildKeystoneCard(
        title: compact ? 'MOLTEN OVERDRIVE' : 'MOLTEN OVERDRIVE (KEYSTONE)',
        summary: 'Slaying any enemy grants the Ash Sculptor +15 Cinders and refunds +2,500 AP tempo.',
        pointsRequired: 3,
        currentPoints: state.wrathPointsSpent,
        isActive: state.isMoltenOverdriveActive,
        color: const Color(0xFFFF5252),
        icon: Icons.local_fire_department,
        iconAsset: 'assets/images/icons/skills/icon_keystone_anvil_sunder.png',
        compact: compact,
      );
    } else if (branch == CrucibleSkillBranch.bastion) {
      return _buildKeystoneCard(
        title: compact ? 'SLAG FORTRESS' : 'SLAG FORTRESS (KEYSTONE)',
        summary: 'While at least 1 minion is alive, all incoming squad damage is reduced by 20% and Aegis shields do not decay.',
        pointsRequired: 3,
        currentPoints: state.bastionPointsSpent,
        isActive: state.isSlagFortressActive,
        color: const Color(0xFF00E5FF),
        icon: Icons.shield,
        iconAsset: 'assets/images/icons/skills/icon_keystone_unyielding_strata.png',
        compact: compact,
      );
    } else if (branch == CrucibleSkillBranch.resonance) {
      return _buildKeystoneCard(
        title: compact ? 'CRUCIBLE SYMBIOSIS' : 'CRUCIBLE SYMBIOSIS (KEYSTONE)',
        summary: 'Whenever a retinue companion attacks or uses a skill, they channel +3 bonus Cinders to the Sculptor.',
        pointsRequired: 3,
        currentPoints: state.resonancePointsSpent,
        isActive: state.isCrucibleSymbiosisActive,
        color: const Color(0xFFE040FB),
        icon: Icons.all_inclusive,
        iconAsset: 'assets/images/icons/skills/icon_keystone_resonant_crucible.png',
        compact: compact,
      );
    } else if (branch == CrucibleSkillBranch.miasma) {
      return _buildKeystoneCard(
        title: compact ? 'PLAGUE CONTAGION' : 'PLAGUE CONTAGION (KEYSTONE)',
        summary: 'AoE & Blight skills inflict +1 extra Bleed & Poison on every hit enemy. Hitting 2+ foes on a single cast refunds +15 Cinders & heals 8% Max HP.',
        pointsRequired: 3,
        currentPoints: state.miasmaPointsSpent,
        isActive: state.isPlagueContagionActive,
        color: const Color(0xFF69F0AE),
        icon: Icons.coronavirus,
        iconAsset: 'assets/images/icons/skills/icon_keystone_plague_contagion.png',
        compact: compact,
      );
    } else if (branch == CrucibleSkillBranch.vitae) {
      return _buildKeystoneCard(
        title: compact ? 'FONT OF REBIRTH' : 'FONT OF REBIRTH (KEYSTONE)',
        summary: 'Spending Cinders radiates holy healing to squad (12% Max HP). All overhealing converts directly into Aegis Shield.',
        pointsRequired: 3,
        currentPoints: state.vitaePointsSpent,
        isActive: state.isFontOfRebirthActive,
        color: const Color(0xFF00E676),
        icon: Icons.favorite,
        iconAsset: 'assets/images/icons/skills/icon_keystone_font_rebirth.png',
        compact: compact,
      );
    } else if (branch == CrucibleSkillBranch.calamity) {
      return _buildKeystoneCard(
        title: compact ? 'SEISMIC CATACLYSM' : 'SEISMIC CATACLYSM (KEYSTONE)',
        summary: 'All Commander skills hit +1 extra adjacent tile. Striking 3+ enemies on a single cast instantly refunds +20 Cinders & +2,000 AP tempo.',
        pointsRequired: 3,
        currentPoints: state.calamityPointsSpent,
        isActive: state.isSeismicCataclysmActive,
        color: const Color(0xFFFF9100),
        icon: Icons.filter_hdr,
        iconAsset: 'assets/images/icons/skills/icon_keystone_seismic_cataclysm.png',
        compact: compact,
      );
    }
    return null;
  }

  List<CrucibleSkillNode> _apexSkillsForActiveClass(CrucibleSkillTreeState state) {
    final allApex = state.getSkillsForBranch(CrucibleSkillBranch.apex);
    return allApex.where((s) {
      if (s.id == 'passive_apex_mastery') return true;
      switch (state.activeClass) {
        case SculptorClassArchetype.forgeBerserker:
          return s.discipline == CrucibleSkillDiscipline.ash;
        case SculptorClassArchetype.ironcladWarden:
          return s.discipline == CrucibleSkillDiscipline.iron;
        case SculptorClassArchetype.bloodAlchemist:
          return s.discipline == CrucibleSkillDiscipline.sanguine ||
              s.discipline == CrucibleSkillDiscipline.mire;
      }
    }).toList();
  }

  Widget _buildBranchSkillPathway(List<CrucibleSkillNode> skills, CrucibleSkillTreeState state) {
    return _buildUnifiedClassTreeView(state);
  }

  Widget _buildUnifiedClassTreeView(CrucibleSkillTreeState state) {
    final branches = state.visibleBranchesForActiveClass;
    final topBranch = branches[0];
    final botBranch = branches[1];
    final topKeystone = _buildKeystoneForBranch(topBranch, state, compact: true);
    final botKeystone = _buildKeystoneForBranch(botBranch, state, compact: true);

    Widget buildLanePill(int idx, String label, Color color) {
      final bool active = _laneFilter == idx;
      return InkWell(
        onTap: () => setState(() => _laneFilter = idx),
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: active ? color.withValues(alpha: 0.22) : const Color(0xFF141620),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: active ? color : Colors.white12,
              width: active ? 1.3 : 0.9,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? color : Colors.white60,
              fontSize: 8.0,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              buildLanePill(0, 'ALL PATHS', const Color(0xFFFFD54F)),
              buildLanePill(1, _getBranchTitle(topBranch), _getBranchColor(topBranch)),
              buildLanePill(2, _getBranchTitle(botBranch), _getBranchColor(botBranch)),
            ],
          ),
          const SizedBox(height: 6),
          if (topKeystone != null && botKeystone != null && _laneFilter == 0) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: topKeystone),
                const SizedBox(width: 8),
                Expanded(child: botKeystone),
              ],
            ),
            const SizedBox(height: 8),
          ] else if (_laneFilter == 1 && topKeystone != null) ...[
            topKeystone,
            const SizedBox(height: 8),
          ] else if (_laneFilter == 2 && botKeystone != null) ...[
            botKeystone,
            const SizedBox(height: 8),
          ],
          _buildUnifiedClassTreeCanvas(state, topBranch, botBranch),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              _buildTreeLegendChip(const Color(0xFF00E676), 'READY / PATH MET'),
              _buildTreeLegendChip(const Color(0xFFFFD54F), 'ACTIVE / UNLOCKED'),
              _buildTreeLegendChip(const Color(0xFFFF5252), 'OR EXCLUSIVE FORK (RESPEC TO SWITCH)'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedClassTreeCanvas(
    CrucibleSkillTreeState state,
    CrucibleSkillBranch topBranch,
    CrucibleSkillBranch botBranch,
  ) {
    return LayoutBuilder(
      builder: (context, canvasConstraints) {
        final double availW = canvasConstraints.maxWidth;
        final bool isWideCanvas = availW > 560;
        const double padX = 16.0;
        final double nodeWidth = isWideCanvas ? (availW * 0.165).clamp(98.0, 146.0) : 94.0;
        final double nodeHeight = isWideCanvas ? (availW * 0.115).clamp(96.0, 118.0) : 96.0;
        final double colSpacing = isWideCanvas
            ? ((availW - padX * 2 - nodeWidth) / 3.0).clamp(142.0, 265.0)
            : 140.0;
        final double rowSpacing = nodeHeight + 16.0;
        const double headerHeight = 34.0;
        const double laneGap = 32.0;

    final topSkills = _laneFilter == 2 ? <CrucibleSkillNode>[] : state.getSkillsForBranch(topBranch);
    final botSkills = _laneFilter == 1 ? <CrucibleSkillNode>[] : state.getSkillsForBranch(botBranch);
    final apexSkills = _apexSkillsForActiveClass(state);
    final allVisibleSkills = [...topSkills, ...botSkills, ...apexSkills];

    Map<String, int> assignLaneRows(List<CrucibleSkillNode> laneSkills, Map<String, int> rowMap) {
      final tiers = [1, 2, 3];
      for (int t in tiers) {
        final list = laneSkills.where((s) => s.tier == t).toList();
        list.sort((a, b) {
          final aParentRow = a.prerequisiteSkillId != null ? rowMap[a.prerequisiteSkillId!] : null;
          final bParentRow = b.prerequisiteSkillId != null ? rowMap[b.prerequisiteSkillId!] : null;
          final aAnchor = aParentRow ?? (a.isPassive ? -10 : 100);
          final bAnchor = bParentRow ?? (b.isPassive ? -10 : 100);
          final anchorCmp = aAnchor.compareTo(bAnchor);
          if (anchorCmp != 0) return anchorCmp;
          if (a.isPassive != b.isPassive) return a.isPassive ? -1 : 1;
          return a.cinderCost.compareTo(b.cinderCost);
        });
        for (int r = 0; r < list.length; r++) {
          rowMap[list[r].id] = r;
        }
      }
      return rowMap;
    }

    final Map<String, int> rowMap = {};
    assignLaneRows(topSkills, rowMap);
    assignLaneRows(botSkills, rowMap);

    final bool hasSkipEdge = allVisibleSkills.any((s) {
      final pid = s.prerequisiteSkillId;
      if (pid == null) return false;
      final p = state.allSkills[pid];
      return p != null && (s.tier - p.tier) >= 2;
    });

    final double topGutter = hasSkipEdge ? 24.0 : 8.0;
    int topMaxRows = topSkills.isEmpty ? 0 : 1;
    for (final s in topSkills) {
      topMaxRows = topMaxRows > (rowMap[s.id]! + 1) ? topMaxRows : (rowMap[s.id]! + 1);
    }
    int botMaxRows = botSkills.isEmpty ? 0 : 1;
    for (final s in botSkills) {
      botMaxRows = botMaxRows > (rowMap[s.id]! + 1) ? botMaxRows : (rowMap[s.id]! + 1);
    }

    final double topLaneStartY = headerHeight + topGutter + 14.0;
    final double dividerY = topSkills.isEmpty
        ? topLaneStartY
        : topLaneStartY + topMaxRows * rowSpacing - 4.0;
    final double botLaneStartY = topSkills.isEmpty ? topLaneStartY : dividerY + laneGap;

    final Map<String, Rect> nodeRects = {};
    for (final s in topSkills) {
      final left = padX + (s.tier - 1) * colSpacing;
      final top = topLaneStartY + rowMap[s.id]! * rowSpacing;
      nodeRects[s.id] = Rect.fromLTWH(left, top, nodeWidth, nodeHeight);
    }
    for (final s in botSkills) {
      final left = padX + (s.tier - 1) * colSpacing;
      final top = botLaneStartY + rowMap[s.id]! * rowSpacing;
      nodeRects[s.id] = Rect.fromLTWH(left, top, nodeWidth, nodeHeight);
    }
    for (int i = 0; i < apexSkills.length; i++) {
      final s = apexSkills[i];
      final left = padX + 3 * colSpacing;
      final top = topLaneStartY + i * rowSpacing;
      nodeRects[s.id] = Rect.fromLTWH(left, top, nodeWidth, nodeHeight);
    }

    final double botEndY = botLaneStartY + botMaxRows * rowSpacing;
    final double apexEndY = topLaneStartY + apexSkills.length * rowSpacing;
    final double canvasHeight = (botEndY > apexEndY ? botEndY : apexEndY) + 8.0;
    final double canvasWidth = padX * 2 + 3 * colSpacing + nodeWidth;

    final List<_SkillTreeGraphEdge> edges = [];
    for (final child in allVisibleSkills) {
      final pid = child.prerequisiteSkillId;
      if (pid == null) continue;
      final fromRect = nodeRects[pid];
      final toRect = nodeRects[child.id];
      final parentNode = state.allSkills[pid];
      if (fromRect == null || toRect == null || parentNode == null) continue;

      final int minRank = child.tier <= 2 ? 1 : 2;
      final bool isMet = parentNode.rank >= minRank;
      final bool isSkip = (child.tier - parentNode.tier) >= 2;
      final start = Offset(fromRect.right + 2, fromRect.top + 34);
      final end = Offset(toRect.left - 2, toRect.top + 34);
      final gutterY = topLaneStartY - 12.0;

      final Offset badgePos = isSkip
          ? Offset((start.dx + end.dx) / 2, gutterY)
          : Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);

      edges.add(
        _SkillTreeGraphEdge(
          start: start,
          end: end,
          badgePos: badgePos,
          requiredRank: minRank,
          isMet: isMet,
          isSkipTier: isSkip,
          gutterY: gutterY,
        ),
      );
    }

    // Group mutual-exclusion pairs visible on the canvas
    final Map<String, List<CrucibleSkillNode>> exclGroups = {};
    for (final s in allVisibleSkills) {
      if (s.exclusiveGroupId != null && nodeRects.containsKey(s.id)) {
        exclGroups.putIfAbsent(s.exclusiveGroupId!, () => []).add(s);
      }
    }
    final List<_SkillTreeExclusiveLink> exclusiveLinks = [];
    for (final entry in exclGroups.entries) {
      final list = entry.value;
      if (list.length < 2) continue;
      list.sort((a, b) => nodeRects[a.id]!.top.compareTo(nodeRects[b.id]!.top));
      for (int i = 0; i < list.length - 1; i++) {
        final a = list[i];
        final b = list[i + 1];
        final ra = nodeRects[a.id]!;
        final rb = nodeRects[b.id]!;
        final bool sameColAdjacent = (ra.center.dx - rb.center.dx).abs() < 4 && (rb.top - ra.bottom) < 28;
        final Offset p1 = sameColAdjacent ? Offset(ra.center.dx, ra.bottom) : Offset(ra.right, ra.center.dy);
        final Offset p2 = sameColAdjacent ? Offset(rb.center.dx, rb.top) : Offset(rb.right, rb.center.dy);
        final Offset ctrl = sameColAdjacent
            ? Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2)
            : Offset(ra.right + 22, (p1.dy + p2.dy) / 2);
        final Offset pillPos = sameColAdjacent
            ? Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2)
            : Offset(ra.right + 12, dividerY + 12.0);
        exclusiveLinks.add(
          _SkillTreeExclusiveLink(
            start: p1,
            end: p2,
            control: ctrl,
            badgePos: pillPos,
            hasConflict: a.rank > 0 || b.rank > 0,
          ),
        );
      }
    }

    final topColor = _getBranchColor(topBranch);
    final botColor = _getBranchColor(botBranch);
    final apexColor = _getBranchColor(CrucibleSkillBranch.apex);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0E1018),
            Color(0xFF121420),
            Color(0xFF0A0C12),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.35), width: 1.2),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: canvasWidth,
          height: canvasHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Subtle Top & Bottom Lane Background Bands
              if (topSkills.isNotEmpty)
                Positioned(
                  left: 6,
                  right: colSpacing + nodeWidth + 8,
                  top: topLaneStartY - 12,
                  height: dividerY - (topLaneStartY - 12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: topColor.withValues(alpha: 0.045),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: topColor.withValues(alpha: 0.14), width: 0.8),
                    ),
                  ),
                ),
              if (botSkills.isNotEmpty)
                Positioned(
                  left: 6,
                  right: colSpacing + nodeWidth + 8,
                  top: botLaneStartY - 10,
                  height: canvasHeight - botLaneStartY + 2,
                  child: Container(
                    decoration: BoxDecoration(
                      color: botColor.withValues(alpha: 0.045),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: botColor.withValues(alpha: 0.14), width: 0.8),
                    ),
                  ),
                ),
              // Lane Headers
              if (topSkills.isNotEmpty)
                Positioned(
                  left: padX,
                  top: topLaneStartY - 10,
                  child: Text(
                    '${_getBranchTitle(topBranch)} PATH',
                    style: TextStyle(color: topColor.withValues(alpha: 0.85), fontSize: 7.5, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                  ),
                ),
              if (botSkills.isNotEmpty)
                Positioned(
                  left: padX,
                  top: topSkills.isEmpty ? topLaneStartY - 10 : dividerY + 6,
                  child: Text(
                    '${_getBranchTitle(botBranch)} PATH',
                    style: TextStyle(color: botColor.withValues(alpha: 0.85), fontSize: 7.5, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                  ),
                ),

              // 4 Tier Column Headers
              ...List.generate(4, (c) {
                final tierNum = c + 1;
                final reqLv = state.requiredSculptorLevelForTier(tierNum);
                final reqCastle = state.requiredCastleTierForSkillTier(tierNum);
                final bool tierUnlocked = state.sculptorLevel >= reqLv && state.castleCrucibleTier >= reqCastle;
                final double colX = padX + c * colSpacing;
                return Stack(
                  children: [
                    if (c > 0)
                      Positioned(
                        left: colX - 24,
                        top: 8,
                        bottom: 10,
                        child: Container(width: 1, color: Colors.white.withValues(alpha: 0.06)),
                      ),
                    Positioned(
                      left: colX - 4,
                      top: 6,
                      width: nodeWidth + 8,
                      child: Column(
                        children: [
                          Text(
                            _tierShortHeader(tierNum),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: tierNum == 4
                                  ? apexColor
                                  : (tierUnlocked ? const Color(0xFFFFD54F) : Colors.white38),
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
                          ),
                          if (tierNum > 1)
                            Text(
                              tierNum == 4 ? 'Lv.$reqLv • T$reqCastle • 3+ SP' : 'Lv.$reqLv • T$reqCastle',
                              style: TextStyle(
                                color: tierUnlocked ? const Color(0xFF69F0AE) : const Color(0xFFFF8A80),
                                fontSize: 7.3,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              }),

              Positioned.fill(
                child: CustomPaint(
                  painter: _SkillTreeConnectorPainter(
                    edges: edges,
                    exclusiveLinks: exclusiveLinks,
                    branchColor: topColor,
                  ),
                ),
              ),

              for (final edge in edges)
                Positioned(
                  left: edge.badgePos.dx - 13,
                  top: edge.badgePos.dy - 8,
                  child: IgnorePointer(
                    child: Container(
                      width: 26,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: edge.isMet ? const Color(0xFF15291E) : const Color(0xFF281718),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: edge.isMet ? const Color(0xFF69F0AE) : const Color(0xFFFFB74D),
                          width: 1.0,
                        ),
                      ),
                      child: Text(
                        'R${edge.requiredRank}+',
                        style: TextStyle(
                          fontSize: 7.5,
                          fontWeight: FontWeight.w900,
                          color: edge.isMet ? const Color(0xFF69F0AE) : const Color(0xFFFFB74D),
                        ),
                      ),
                    ),
                  ),
                ),

              for (final ex in exclusiveLinks)
                Positioned(
                  left: ex.badgePos.dx - 12,
                  top: ex.badgePos.dy - 8,
                  child: IgnorePointer(
                    child: Container(
                      width: 24,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ex.hasConflict ? const Color(0xFF421414) : const Color(0xFF281316),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFF5252), width: 1.1),
                      ),
                      child: const Text(
                        'OR',
                        style: TextStyle(
                          fontSize: 7.2,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFF8A80),
                        ),
                      ),
                    ),
                  ),
                ),

              for (final skill in allVisibleSkills)
                if (nodeRects.containsKey(skill.id))
                  Positioned.fromRect(
                    rect: nodeRects[skill.id]!,
                    child: _buildGraphSkillNode(
                      skill,
                      state,
                      nodeWidth: nodeWidth,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildTreeLegendChip(Color dotColor, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 8.0, fontWeight: FontWeight.w800, letterSpacing: 0.4),
        ),
      ],
    );
  }

  Widget _buildGraphSkillNode(
    CrucibleSkillNode skill,
    CrucibleSkillTreeState state, {
    double nodeWidth = 94.0,
  }) {
    final bool isWideNode = nodeWidth >= 122.0;
    final double visualIconSize = isWideNode ? 58.0 : 52.0;
    final double titleFontSize = isWideNode ? 10.6 : 8.8;
    final isSelected = skill.id == _selectedSkillId;
    final isEquipped = state.equippedSkillIds.contains(skill.id);
    final slotNumber = state.equippedSkillIds.indexOf(skill.id) + 1;
    final conflict = state.getConflictingExclusiveSkill(skill.id);
    final bool isPathLocked = conflict != null;
    final isPrereqMet = state.isSkillPrerequisiteMet(skill.id);
    final isReadyToUpgrade = widget.engine.canAffordSkillWithResources(skill.id);
    final isTutorialTarget = _isFirstSkillTutorial(state) && !skill.isUnlocked && state.canUpgradeSkill(skill.id);
    final bool isMaxed = skill.rank >= skill.maxRank;

    final Color borderColor = isSelected
        ? const Color(0xFFFFD54F)
        : (isPathLocked
            ? const Color(0xFF8E2424)
            : (isTutorialTarget || isReadyToUpgrade
                ? const Color(0xFF69F0AE)
                : (skill.isUnlocked ? skill.borderColor.withValues(alpha: 0.75) : Colors.white12)));

    final Color bgColor = isSelected
        ? skill.primaryColor.withValues(alpha: 0.24)
        : (isPathLocked
            ? const Color(0xFF1B1012)
            : (isReadyToUpgrade
                ? const Color(0xFF13251D)
                : (isPrereqMet ? const Color(0xFF181B26) : const Color(0xFF101218))));

    final Widget nodeWidget = InkWell(
      onTap: () {
        setState(() {
          _selectedSkillId = skill.id;
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 6, 5, 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: borderColor,
            width: (isSelected || isTutorialTarget || isReadyToUpgrade) ? 1.8 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFFFFD54F).withValues(alpha: 0.28),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : (isReadyToUpgrade
                  ? [
                      BoxShadow(
                        color: const Color(0xFF69F0AE).withValues(alpha: 0.20),
                        blurRadius: 8,
                      ),
                    ]
                  : null),
        ),
        child: Column(
          children: [
            SizedBox(
              width: visualIconSize + 4,
              height: visualIconSize + 2,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  _buildSkillVisualIcon(skill, size: visualIconSize, isLocked: !isPrereqMet),
                  if (!isPrereqMet)
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.78),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isPathLocked ? const Color(0xFFFF5252) : Colors.white24,
                          width: 0.9,
                        ),
                      ),
                      child: Icon(
                        isPathLocked ? Icons.block : Icons.lock,
                        size: 12,
                        color: isPathLocked ? const Color(0xFFFF5252) : const Color(0xFFFF8A80),
                      ),
                    ),
                  if (skill.exclusiveGroupId != null && !isPathLocked && skill.rank == 0)
                    Positioned(
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2D1215),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: const Color(0xFFFF5252), width: 0.8),
                        ),
                        child: const Text(
                          'OR',
                          style: TextStyle(fontSize: 6.5, color: Color(0xFFFF8A80), fontWeight: FontWeight.w900),
                        ),
                      ),
                    )
                  else if (skill.requiredCrossBranchPoints.isNotEmpty)
                    Positioned(
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2B122C),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: const Color(0xFFE040FB), width: 0.8),
                        ),
                        child: const Text(
                          'HYBRID',
                          style: TextStyle(fontSize: 6.5, color: Color(0xFFEA80FC), fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  if (isEquipped)
                    Positioned(
                      top: -3,
                      left: -6,
                      child: Container(
                        width: 17,
                        height: 17,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD54F),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black, width: 1.0),
                        ),
                        child: Text(
                          '$slotNumber',
                          style: const TextStyle(fontSize: 8.5, color: Colors.black, fontWeight: FontWeight.w900),
                        ),
                      ),
                    )
                  else if (skill.isPassive)
                    Positioned(
                      top: -3,
                      left: -6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3E1C4B),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(color: const Color(0xFFCE93D8), width: 0.8),
                        ),
                        child: const Text(
                          'P',
                          style: TextStyle(fontSize: 7.5, color: Color(0xFFEA80FC), fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  if (isReadyToUpgrade)
                    Positioned(
                      top: -3,
                      right: -6,
                      child: Container(
                        width: 17,
                        height: 17,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E676),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black, width: 1.0),
                        ),
                        child: const Text(
                          '+',
                          style: TextStyle(fontSize: 10.5, color: Colors.black, fontWeight: FontWeight.w900, height: 1.0),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: -2,
                    right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                      decoration: BoxDecoration(
                        color: isMaxed
                            ? const Color(0xFF00C853)
                            : (skill.isUnlocked ? const Color(0xFF2B2314) : const Color(0xFF1F2430)),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: isMaxed
                              ? const Color(0xFF69F0AE)
                              : (skill.isUnlocked ? const Color(0xFFFFD54F) : Colors.white24),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        '${skill.rank}/${skill.maxRank}',
                        style: TextStyle(
                          fontSize: 7.8,
                          color: isMaxed ? Colors.black : (skill.isUnlocked ? const Color(0xFFFFD54F) : Colors.white60),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Center(
                child: Text(
                  skill.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: titleFontSize,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    color: isPrereqMet ? (skill.isUnlocked ? Colors.white : Colors.white70) : Colors.white38,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!skill.isUnlocked || skill.isPassive) {
      return nodeWidget;
    }

    final Widget dragFeedback = Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xEE181A24),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFFFD54F), width: 1.5),
          boxShadow: const [
            BoxShadow(color: Colors.black87, blurRadius: 12, spreadRadius: 1),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSkillVisualIcon(skill, size: 26, isLocked: false),
            const SizedBox(width: 6),
            Text(
              skill.name,
              style: const TextStyle(
                color: Color(0xFFFFD54F),
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );

    final bool isDesktopLike = MediaQuery.of(context).size.width >= 700;
    if (isDesktopLike) {
      return Draggable<String>(
        data: skill.id,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: dragFeedback,
        childWhenDragging: Opacity(opacity: 0.45, child: nodeWidget),
        child: nodeWidget,
      );
    }
    return LongPressDraggable<String>(
      data: skill.id,
      delay: const Duration(milliseconds: 180),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: dragFeedback,
      childWhenDragging: Opacity(opacity: 0.45, child: nodeWidget),
      child: nodeWidget,
    );
  }

  Widget _buildKeystoneCard({
    required String title,
    required String summary,
    required int pointsRequired,
    required int currentPoints,
    required bool isActive,
    required Color color,
    required IconData icon,
    String? iconAsset,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.all(compact ? 7 : 10),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.15) : const Color(0xFF14121A),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isActive ? color : Colors.white24,
          width: isActive ? 1.4 : 0.8,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (iconAsset != null)
            Opacity(
              opacity: isActive ? 1.0 : 0.45,
              child: Image.asset(
                iconAsset,
                width: compact ? 26 : 34,
                height: compact ? 26 : 34,
                cacheWidth: 256,
                fit: BoxFit.contain,
              ),
            )
          else
            Icon(icon, color: isActive ? color : Colors.white38, size: compact ? 18 : 22),
          SizedBox(width: compact ? 6 : 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compact ? 9.0 : 10.5,
                          fontWeight: FontWeight.w900,
                          color: isActive ? Colors.white : Colors.white70,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: isActive ? color : const Color(0xFF263238),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        isActive ? '⚡ ACTIVE' : '$currentPoints/$pointsRequired PTS',
                        style: TextStyle(
                          fontSize: 7.2,
                          fontWeight: FontWeight.w900,
                          color: isActive ? Colors.black : Colors.white70,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  summary,
                  maxLines: compact ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 7.8 : 8.5,
                    color: isActive ? Colors.white70 : Colors.white38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkillDetailInspector(CrucibleSkillNode? skill, CrucibleSkillTreeState state, {bool isCompact = false}) {
    if (skill == null) {
      return const Center(
        child: Text(
          'Select a skill to inspect its upgrades and equip it into your active 5-slot loadout.',
          style: TextStyle(color: Colors.white38, fontSize: 11),
          textAlign: TextAlign.center,
        ),
      );
    }

    final isEquipped = state.equippedSkillIds.contains(skill.id);
    final currentSlot = state.equippedSkillIds.indexOf(skill.id) + 1;
    final nextEmptySlot = state.equippedSkillIds.indexWhere((id) => id.isEmpty);

    return Container(
      padding: EdgeInsets.all(isCompact ? 10 : 14),
      color: const Color(0xFF13151F),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Scrollable Detail + Rank Progression Area (prevents bottom overflow on portrait & landscape phones!)
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: isCompact ? 38 : 48,
                        height: isCompact ? 38 : 48,
                        decoration: BoxDecoration(
                          color: skill.iconAsset != null ? Colors.transparent : skill.primaryColor,
                          borderRadius: BorderRadius.circular(6),
                          border: skill.iconAsset != null ? null : Border.all(color: skill.borderColor, width: 1.2),
                        ),
                        alignment: Alignment.center,
                        child: _buildSkillVisualIcon(skill, size: isCompact ? 36 : 46),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              skill.name,
                              style: TextStyle(fontSize: isCompact ? 13.0 : 16.5, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                            Text(
                              skill.isPassive
                                  ? 'PASSIVE • Max Rank ${skill.maxRank} • ${_getBranchTitle(skill.branch)}'
                                  : 'Cost: ${skill.cinderCost}🔥 • CD: ${skill.effectiveCooldownSeconds.toStringAsFixed(1)}s • ${_getBranchTitle(skill.branch)}',
                              style: TextStyle(fontSize: isCompact ? 9.5 : 11.0, color: skill.borderColor, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isCompact ? 8 : 12),
                  Text(
                    skill.summary,
                    style: TextStyle(fontSize: isCompact ? 10.5 : 12.2, color: Colors.white70, height: 1.32),
                  ),
                  SizedBox(height: isCompact ? 8 : 12),
                  if (skill.rank < skill.maxRank) ...[
                    _buildUpgradeRequirementsCard(skill, state, isCompact: isCompact),
                    SizedBox(height: isCompact ? 8 : 12),
                  ],
                  Text(
                    'UPGRADE TIERS (RANK PROGRESSION):',
                    style: TextStyle(fontSize: isCompact ? 9.5 : 10.8, fontWeight: FontWeight.w900, color: const Color(0xFFFFD54F), letterSpacing: 0.6),
                  ),
                  const SizedBox(height: 5),
                  ...List.generate(skill.rankDescriptions.length, (idx) {
                    final tierNum = idx + 1;
                    final isCurrent = skill.rank == tierNum;
                    final isNext = skill.rank + 1 == tierNum;
                    final isUnlocked = skill.rank >= tierNum;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: EdgeInsets.all(isCompact ? 6 : 8),
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? skill.primaryColor.withValues(alpha: 0.16)
                            : (isNext
                                ? const Color(0xFF1F1A10)
                                : (isUnlocked ? const Color(0xFF1A1D28) : const Color(0xFF12141A))),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isCurrent
                              ? skill.borderColor
                              : (isNext ? const Color(0xFFFFD54F).withValues(alpha: 0.7) : (isUnlocked ? Colors.white24 : Colors.white10)),
                          width: (isCurrent || isNext) ? 1.2 : 0.8,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isUnlocked ? Icons.check_circle : (isNext ? Icons.arrow_circle_up : Icons.lock_outline),
                            size: 13,
                            color: isUnlocked ? const Color(0xFF00E676) : (isNext ? const Color(0xFFFFD54F) : Colors.white24),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (isCurrent || isNext)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text(
                                      isCurrent ? 'CURRENT RANK' : 'NEXT LEVEL',
                                      style: TextStyle(
                                        fontSize: 7.5,
                                        fontWeight: FontWeight.w900,
                                        color: isCurrent ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                Text(
                                  skill.rankDescriptions[idx],
                                  style: TextStyle(
                                    fontSize: isCompact ? 9.5 : 11.2,
                                    color: isUnlocked ? Colors.white : (isNext ? Colors.white70 : Colors.white38),
                                    fontWeight: (isCurrent || isNext) ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 6),

          // Pinned Action Buttons: Unlock/Upgrade (requires SP + Gold + Ore, auto-equips into next empty slot!) & Slot Picker 1..5
          Builder(
            builder: (context) {
              final engine = widget.engine;
              final int goldCost = engine.getSkillGoldCost(skill);
              final int oreCost = engine.getSkillOreCost(skill);
              final bool canAffordAll = engine.canAffordSkillWithResources(skill.id);
              final String costLabel = oreCost > 0
                  ? '1★ SP • $goldCost GOLD • $oreCost ORE'
                  : '1★ SP • $goldCost GOLD';

              String buttonLabel;
              if (!state.isSkillPrerequisiteMet(skill.id)) {
                buttonLabel = '🔒 LOCKED (CHECK REQUIREMENTS)';
              } else if (!skill.canUpgrade) {
                buttonLabel = 'MAX RANK REACHED';
              } else if (state.availableSkillPoints <= 0) {
                buttonLabel = 'NEED 1★ SP ($costLabel)';
              } else if (engine.unboundAshWallet < goldCost || engine.distilledVitaeWallet < oreCost) {
                buttonLabel = 'NEED RESOURCES ($costLabel)';
              } else if (!skill.isUnlocked) {
                buttonLabel = 'UNLOCK ($costLabel)';
              } else {
                buttonLabel = 'RANK ${skill.rank + 1} ($costLabel)';
              }

              return SizedBox(
                width: double.infinity,
                height: isCompact ? 34 : 38,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canAffordAll
                        ? const Color(0xFFFF6D00)
                        : const Color(0xFF263238),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                  ),
                  onPressed: canAffordAll
                      ? () {
                          setState(() {
                            final bool wasLocked = !skill.isUnlocked;
                            engine.upgradeSkillWithResources(skill.id);
                            if (wasLocked && !skill.isPassive && !state.equippedSkillIds.contains(skill.id)) {
                              final openIdx = state.equippedSkillIds.indexWhere((id) => id.isEmpty);
                              if (openIdx != -1) {
                                state.equipSkill(openIdx, skill.id);
                              }
                            }
                          });
                        }
                      : null,
                  child: Text(
                    buttonLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 6),

          // Equip to Slots 1..5
          Builder(
            builder: (context) {
              final bool promptEquip = skill.isUnlocked && !isEquipped && nextEmptySlot != -1;
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: isCompact ? 4 : 6),
                decoration: BoxDecoration(
                  color: promptEquip ? const Color(0xFF10241C) : const Color(0xFF181B26),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: promptEquip ? const Color(0xFF69F0AE) : Colors.white12,
                    width: promptEquip ? 1.4 : 1.0,
                  ),
                ),
                child: skill.isPassive
                    ? const Row(
                        children: [
                          Icon(Icons.auto_awesome, color: Color(0xFFCE93D8), size: 13),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'PASSIVE UPGRADE • ALWAYS ACTIVE',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFCE93D8),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: Text(
                              !skill.isUnlocked
                                  ? 'UNLOCK TO EQUIP'
                                  : (isEquipped ? 'SLOT $currentSlot (TAP TO MOVE):' : 'EQUIP TO SLOT:'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: promptEquip ? const Color(0xFF69F0AE) : Colors.white70,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(5, (slotIdx) {
                              final isThisSlot = isEquipped && (currentSlot - 1) == slotIdx;
                              final isSuggestedSlot = promptEquip && slotIdx == nextEmptySlot;
                              return Padding(
                                padding: EdgeInsets.only(left: slotIdx == 0 ? 0 : 4),
                                child: InkWell(
                                  onTap: skill.isUnlocked
                                      ? () {
                                          setState(() {
                                            state.equipSkill(slotIdx, skill.id);
                                          });
                                        }
                                      : null,
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: isThisSlot
                                          ? const Color(0xFFFFD54F)
                                          : (isSuggestedSlot ? const Color(0xFF00E676) : const Color(0xFF263238)),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: (isThisSlot || isSuggestedSlot) ? Colors.black : Colors.white24,
                                        width: isSuggestedSlot ? 1.5 : 1.0,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${slotIdx + 1}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: (isThisSlot || isSuggestedSlot)
                                            ? Colors.black
                                            : (skill.isUnlocked ? Colors.white : Colors.white30),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedWarbandUpgradesView({bool isCompact = false}) {
    final engine = widget.engine;
    final sculptor = engine.playerUnits.where((u) => u.isAshSculptor || u.id == 'ash_sculptor').firstOrNull;
    final minions = engine.playerUnits.where((u) => !u.isAshSculptor && u.id != 'ash_sculptor').toList();
    final bool canAscend = engine.unboundAshWallet >= SpatialCombatEngine.sculptorAscendGoldCost &&
        engine.distilledVitaeWallet >= SpatialCombatEngine.sculptorAscendOreCost;

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 14),
      children: [
        if (sculptor != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1622),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFF6D00), width: 1.2),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    engine.skillTreeState.activePortraitAsset,
                    width: 44,
                    height: 44,
                    cacheWidth: 512,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.75),
                    errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Color(0xFFFF6D00), size: 30),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'THE ASH SCULPTOR (COMMANDER FURNACE)',
                        style: TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.w900, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'HP ${sculptor.hp}/${sculptor.maxHp}  •  ATK ${sculptor.attack}  •  ARM ${sculptor.armor}  •  SPD ${sculptor.speed}',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Permanent Commander Stat Ascension: +200 Max HP & +30 ATK. (Upgrade Commander Skills in the [SKILL TREE] tab.)',
                        style: TextStyle(color: Colors.white60, fontSize: 8.8),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  icon: const Icon(Icons.whatshot, size: 14),
                  label: const Text(
                    'ASCEND\n(200 GOLD • 20 ORE)',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canAscend ? const Color(0xFFFF6D00) : const Color(0xFF2E241E),
                    foregroundColor: canAscend ? Colors.white : Colors.white38,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                  ),
                  onPressed: canAscend
                      ? () {
                          setState(() {
                            engine.upgradeSculptorFurnace();
                          });
                        }
                      : null,
                ),
              ],
            ),
          ),
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'DEPLOYED RETINUE COMPANIONS (PERMANENT STAT REFORGING)',
            style: TextStyle(
              color: Color(0xFFFFD54F),
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.7,
            ),
          ),
        ),
        if (minions.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: const Text(
              'No Retinue Companions currently in active squad. Use [SQUAD] on the Staging Dock to assign companions.',
              style: TextStyle(color: Colors.white60, fontSize: 10.5),
            ),
          )
        else
          ...minions.map(_buildCompanionUpgradeCard),
      ],
    );
  }

  Widget _buildCompanionUpgradeCard(CombatUnitState minion) {
    final engine = widget.engine;
    final bool canUpgrade = engine.unboundAshWallet >= SpatialCombatEngine.minionUpgradeGoldCost &&
        engine.distilledVitaeWallet >= SpatialCombatEngine.minionUpgradeOreCost;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF181622),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  minion.assetPath,
                  width: 38,
                  height: 38,
                  cacheWidth: 512,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.person, color: Colors.white, size: 26),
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
                            minion.name.toUpperCase(),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD54F).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            'LV. ${minion.level}',
                            style: const TextStyle(color: Color(0xFFFFD54F), fontWeight: FontWeight.bold, fontSize: 8.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'HP ${minion.hp}/${minion.maxHp}  •  ATK ${minion.attack}  •  ARM ${minion.armor}  •  SPD ${minion.speed}',
                      style: const TextStyle(color: Color(0xFF80D8FF), fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.upgrade, size: 14),
                label: const Text(
                  'REFORGE\n(120 GOLD • 8 ORE)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: canUpgrade ? const Color(0xFFFF6D00) : const Color(0xFF2E241E),
                  foregroundColor: canUpgrade ? Colors.white : Colors.white38,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                ),
                onPressed: canUpgrade
                    ? () {
                        setState(() {
                          engine.upgradeMinion(minion.id);
                        });
                      }
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                '🛡️ Aura: ${minion.retinuePassiveName} (${minion.retinuePassiveSummary})',
                style: const TextStyle(color: Color(0xFF69F0AE), fontSize: 8.8, fontWeight: FontWeight.bold),
              ),
              Text(
                '★ Signature (3T): ${minion.signatureSkillName} (${minion.signatureShortEffect})',
                style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 8.8, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  CombatUnitState _previewCombatStateForEntity(UnitEntity entity) {
    final archName = entity.archetype.name.toLowerCase();
    final UnitArchetype mappedArch = (archName.contains('juggernaut') || archName.contains('vanguard'))
        ? UnitArchetype.vanguardMelee
        : ((archName.contains('assassin') || archName.contains('marksman'))
            ? UnitArchetype.reachMidline
            : UnitArchetype.backlineCaster);
    return CombatUnitState(
      id: entity.id,
      templateId: entity.speciesId,
      name: entity.name,
      isPlayer: true,
      archetype: mappedArch,
      footprint: UnitFootprint.single1x1,
      hp: entity.maxHp,
      maxHp: entity.maxHp,
      attack: entity.attack,
      armor: entity.defense,
      maxArmor: entity.defense,
      speed: entity.speed,
      level: entity.level,
      occupiedNodes: const [GridNode(column: 0, row: 0)],
      customAssetPath: entity.customAvatarAsset,
    );
  }

  void _assignCompanionToSlot(UnitEntity incoming, int slotIdx) {
    final squad = List<UnitEntity>.from(widget.currentSquadUnits ?? const []);
    final reserves = List<UnitEntity>.from(widget.reserveUnits ?? const []);
    if (slotIdx < 1 || slotIdx >= widget.maxDeployableUnits) return;
    if (slotIdx < squad.length && squad[slotIdx].id == incoming.id) return;

    // If incoming is already in the other companion slot, swap them cleanly
    final existingIdx = squad.indexWhere((u) => u.id == incoming.id);
    if (existingIdx >= 1) {
      if (slotIdx < squad.length) {
        final temp = squad[slotIdx];
        squad[slotIdx] = squad[existingIdx];
        squad[existingIdx] = temp;
      }
    } else {
      UnitEntity? outgoing;
      if (slotIdx < squad.length) {
        outgoing = squad[slotIdx];
        squad[slotIdx] = incoming;
      } else {
        squad.add(incoming);
      }
      reserves.removeWhere((u) => u.id == incoming.id);
      if (outgoing != null && !reserves.any((u) => u.id == outgoing!.id)) {
        reserves.add(outgoing);
      }
    }
    widget.engine.updateRetinueSquad(squad, relicService: widget.relicService);
    widget.onSquadUpdated?.call(squad, reserves);
    setState(() {});
  }

  Widget _buildUnifiedSquadRosterView({bool isCompact = false}) {
    final squad = widget.currentSquadUnits ?? const <UnitEntity>[];
    final reserves = widget.reserveUnits ?? const <UnitEntity>[];
    final int maxSlots = widget.maxDeployableUnits.clamp(2, 3);
    if (_selectedCompanionSlot >= maxSlots) {
      _selectedCompanionSlot = 1;
    }

    final List<UnitEntity> allCompanions = [
      ...squad.skip(1),
      ...reserves.where((u) => !u.id.contains('sculptor') && !u.speciesId.contains('sculptor')),
    ];

    Widget buildSlotCard(int slotIdx) {
      final bool isCommander = slotIdx == 0;
      final bool isLockedSlot = slotIdx >= maxSlots;
      final UnitEntity? unit = slotIdx < squad.length ? squad[slotIdx] : null;
      final bool isSelectedTarget = !isCommander && !isLockedSlot && _selectedCompanionSlot == slotIdx;
      final preview = unit != null ? _previewCombatStateForEntity(unit) : null;

      return GestureDetector(
        onTap: (!isCommander && !isLockedSlot)
            ? () => setState(() => _selectedCompanionSlot = slotIdx)
            : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isSelectedTarget ? const Color(0xFF122634) : const Color(0xFF161822),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isCommander
                  ? const Color(0xFFFF6D00)
                  : (isLockedSlot
                      ? Colors.white12
                      : (isSelectedTarget ? const Color(0xFF00E5FF) : Colors.white24)),
              width: isSelectedTarget || isCommander ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              if (unit != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    isCommander ? widget.engine.skillTreeState.activePortraitAsset : preview!.assetPath,
                    width: 38,
                    height: 38,
                    cacheWidth: 512,
                    fit: BoxFit.cover,
                    alignment: isCommander ? const Alignment(0, -0.75) : Alignment.center,
                    errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Colors.white70, size: 24),
                  ),
                )
              else
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Icon(
                    isLockedSlot ? Icons.lock_outline : Icons.person_add_alt_1,
                    color: isLockedSlot ? Colors.white24 : const Color(0xFF00E5FF),
                    size: 18,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCommander
                          ? 'COMMANDER LEAD (FIXED)'
                          : (isLockedSlot
                              ? 'COMPANION SLOT 2 • LOCKED'
                              : 'COMPANION SLOT $slotIdx ${isSelectedTarget ? "• SELECTED" : ""}'),
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: isCommander
                            ? const Color(0xFFFFAB40)
                            : (isLockedSlot ? Colors.white38 : const Color(0xFF00E5FF)),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unit != null
                          ? '${unit.name} (${"★" * unit.generation.clamp(1, 6)} • Lv.${unit.level})'
                          : (isLockedSlot
                              ? 'Unlock by clearing Chapter 1 or upgrading Sanctuary Hospice to Tier II'
                              : 'Empty — Tap a companion on the right to deploy'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: unit != null ? Colors.white : Colors.white54,
                      ),
                    ),
                    if (preview != null && !isCommander)
                      Text(
                        '🛡️ ${preview.retinuePassiveSummary}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 8.5, color: Color(0xFF69F0AE)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      children: [
        // Left Column: Active 3-Unit Warband Slots + Summon CTA
        Expanded(
          flex: 4,
          child: ListView(
            padding: EdgeInsets.all(isCompact ? 10 : 14),
            children: [
              const Text(
                'ACTIVE WARBAND FORMATION (1 + 2)',
                style: TextStyle(color: Color(0xFFFFD54F), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.7),
              ),
              const SizedBox(height: 6),
              buildSlotCard(0),
              buildSlotCard(1),
              buildSlotCard(2),
              if (widget.onOpenSummoning != null) ...[
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  onPressed: widget.onOpenSummoning,
                  icon: const Icon(Icons.auto_awesome, size: 15),
                  label: Text(
                    widget.engine.petrifiedPlinthsWallet > 0
                        ? 'SUMMON COMPANIONS (${widget.engine.petrifiedPlinthsWallet}🎖️)'
                        : 'SUMMON COMPANIONS',
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF880E4F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: const BorderSide(color: Color(0xFFFF80AB)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(width: 1, color: Colors.white12),
        // Right Column: All Recruited Companions (with ★ Awakening & 1-tap Equip)
        Expanded(
          flex: 6,
          child: ListView(
            padding: EdgeInsets.all(isCompact ? 10 : 14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'RECRUITED COMPANIONS (${allCompanions.length}) • EQUIPPING INTO SLOT $_selectedCompanionSlot',
                      style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Duplicate summons automatically Awaken (★ Star-Up) your existing companion for +18% HP/ATK & +15% DEF!',
                style: TextStyle(color: Colors.white60, fontSize: 8.8),
              ),
              const SizedBox(height: 8),
              if (allCompanions.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161822),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Text(
                    'No companions recruited yet. Tap [SUMMON COMPANIONS] to recruit your first Retinue ally!',
                    style: TextStyle(color: Colors.white60, fontSize: 10.5),
                  ),
                )
              else
                ...allCompanions.map((comp) {
                  final int activeSlotIdx = squad.indexWhere((u) => u.id == comp.id);
                  final bool isEquippedInSelected = activeSlotIdx == _selectedCompanionSlot;
                  final preview = _previewCombatStateForEntity(comp);
                  final String stars = '★' * comp.generation.clamp(1, 6);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: activeSlotIdx >= 1 ? const Color(0xFF16222C) : const Color(0xFF161822),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: activeSlotIdx >= 1 ? const Color(0xFF00E5FF) : Colors.white12,
                        width: activeSlotIdx >= 1 ? 1.3 : 0.9,
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            preview.assetPath,
                            width: 40,
                            height: 40,
                            cacheWidth: 512,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.person, color: Colors.white70, size: 26),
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
                                      comp.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$stars • Lv.${comp.level}',
                                    style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 9.0, fontWeight: FontWeight.w900),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'HP ${comp.maxHp} • ATK ${comp.attack} • ARM ${comp.defense} • SPD ${comp.speed}',
                                style: const TextStyle(color: Color(0xFF80D8FF), fontSize: 8.8, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '🛡️ ${preview.retinuePassiveSummary}  •  ★ ${preview.signatureSkillName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xFF69F0AE), fontSize: 8.5, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: isEquippedInSelected
                              ? null
                              : () => _assignCompanionToSlot(comp, _selectedCompanionSlot),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isEquippedInSelected
                                ? const Color(0xFF1B5E20)
                                : const Color(0xFF00838F),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                            child: Text(
                              activeSlotIdx >= 1
                                  ? (isEquippedInSelected ? 'SLOT $activeSlotIdx' : 'MOVE TO $_selectedCompanionSlot')
                                  : 'EQUIP SLOT $_selectedCompanionSlot',
                              style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      );
    }

  Widget _buildUpgradeRequirementsCard(
    CrucibleSkillNode skill,
    CrucibleSkillTreeState state, {
    bool isCompact = false,
  }) {
    final engine = widget.engine;
    final int reqLv = state.requiredSculptorLevelForTier(skill.tier);
    final int reqCastle = state.requiredCastleTierForSkillTier(skill.tier);
    final bool lvMet = state.sculptorLevel >= reqLv;
    final bool castleMet = state.castleCrucibleTier >= reqCastle;

    final prereqNode = skill.prerequisiteSkillId != null ? state.allSkills[skill.prerequisiteSkillId] : null;
    final int minPrereqRank = skill.tier <= 2 ? 1 : 2;
    final bool prereqNodeMet = prereqNode == null || prereqNode.rank >= minPrereqRank;

    final int branchPts = state.getPointsSpentInBranch(skill.branch);
    final bool showApexGate = skill.branch == CrucibleSkillBranch.apex;
    final bool apexMet = state.totalPointsSpent >= 3;
    final bool branchPtsMet = skill.tier <= 2 || branchPts >= skill.requiredBranchPoints;

    final int goldCost = engine.getSkillGoldCost(skill);
    final int oreCost = engine.getSkillOreCost(skill);
    final bool hasSp = state.availableSkillPoints > 0;
    final bool hasGold = engine.unboundAshWallet >= goldCost;
    final bool hasOre = engine.distilledVitaeWallet >= oreCost;
    final conflict = state.getConflictingExclusiveSkill(skill.id);
    final List<String> otherForkNames = skill.exclusiveGroupId == null
        ? const []
        : state.allSkills.values
            .where((o) => o.id != skill.id && o.exclusiveGroupId == skill.exclusiveGroupId && state.visibleBranchesForActiveClass.contains(o.branch))
            .map((o) => o.name)
            .toList();
    final bool allMet = state.isSkillPrerequisiteMet(skill.id) && hasSp && hasGold && hasOre;

    return Container(
      padding: EdgeInsets.all(isCompact ? 7 : 9),
      decoration: BoxDecoration(
        color: allMet ? const Color(0xFF111E17) : const Color(0xFF1A1416),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: allMet ? const Color(0xFF2E7D32) : const Color(0xFF5D2A2A),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UPGRADE REQUIREMENTS',
            style: TextStyle(
              fontSize: isCompact ? 9.0 : 10.5,
              fontWeight: FontWeight.w900,
              color: allMet ? const Color(0xFF69F0AE) : const Color(0xFFFF8A80),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          if (conflict != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  const Icon(Icons.block, size: 12, color: Color(0xFFFF5252)),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Locked by ${conflict.name} — use RESPEC to switch paths',
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFF5252),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (skill.rank == 0 && otherForkNames.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                children: [
                  const Icon(Icons.call_split, size: 12, color: Color(0xFFFFB74D)),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Path Choice (OR): Investing here locks ${otherForkNames.join(' / ')}',
                      style: const TextStyle(
                        fontSize: 8.3,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFB74D),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (reqLv > 1 || !lvMet)
            _buildReqRow(
              met: lvMet,
              label: 'Sculptor Level $reqLv (Current: Lv. ${state.sculptorLevel})',
            ),
          if (reqCastle > 1 || !castleMet)
            _buildReqRow(
              met: castleMet,
              label: 'Crucible Tier T$reqCastle (Current: T${state.castleCrucibleTier})',
            ),
          if (showApexGate)
            _buildReqRow(
              met: apexMet,
              label: '3 pts invested anywhere (${state.totalPointsSpent}/3)',
            ),
          if (!showApexGate && skill.tier > 2 && skill.requiredBranchPoints > 0 && !skill.requiredCrossBranchPoints.containsKey(skill.branch))
            _buildReqRow(
              met: branchPtsMet,
              label: '${skill.requiredBranchPoints} pts in ${skill.branch.name.toUpperCase()} ($branchPts/${skill.requiredBranchPoints})',
            ),
          for (final entry in skill.requiredCrossBranchPoints.entries)
            _buildReqRow(
              met: state.getPointsSpentInBranch(entry.key) >= entry.value,
              label: 'HYBRID: ${entry.value}+ pts in ${_getBranchTitle(entry.key)} (${state.getPointsSpentInBranch(entry.key)}/${entry.value})',
            ),
          if (prereqNode != null)
            InkWell(
              onTap: () {
                setState(() {
                  _selectedBranch = prereqNode.branch;
                  _selectedSkillId = prereqNode.id;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Row(
                  children: [
                    Icon(
                      prereqNodeMet ? Icons.check_circle : Icons.cancel,
                      size: 12,
                      color: prereqNodeMet ? const Color(0xFF00E676) : const Color(0xFFFF5252),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${prereqNode.name} Rank $minPrereqRank+ (Now: R${prereqNode.rank})',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
                          color: prereqNodeMet ? const Color(0xFF69F0AE) : const Color(0xFFFFB74D),
                          decoration: prereqNodeMet ? null : TextDecoration.underline,
                        ),
                      ),
                    ),
                    if (!prereqNodeMet)
                      const Text(
                        'JUMP →',
                        style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w900, color: Color(0xFFFFD54F)),
                      ),
                  ],
                ),
              ),
            ),
          _buildReqRow(
            met: hasSp,
            label: '1★ Skill Point (Available: ${state.availableSkillPoints}★)',
          ),
          _buildReqRow(
            met: hasGold && hasOre,
            label: oreCost > 0 ? '$goldCost Gold & $oreCost Ore' : '$goldCost Gold',
          ),
        ],
      ),
    );
  }

  Widget _buildReqRow({required bool met, required String label}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.cancel,
            size: 12,
            color: met ? const Color(0xFF00E676) : const Color(0xFFFF5252),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10.2,
                fontWeight: met ? FontWeight.w600 : FontWeight.bold,
                color: met ? Colors.white70 : const Color(0xFFFF8A80),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillTreeGraphEdge {
  final Offset start;
  final Offset end;
  final Offset badgePos;
  final int requiredRank;
  final bool isMet;
  final bool isSkipTier;
  final double gutterY;

  const _SkillTreeGraphEdge({
    required this.start,
    required this.end,
    required this.badgePos,
    required this.requiredRank,
    required this.isMet,
    required this.isSkipTier,
    required this.gutterY,
  });
}

class _SkillTreeExclusiveLink {
  final Offset start;
  final Offset end;
  final Offset control;
  final Offset badgePos;
  final bool hasConflict;

  const _SkillTreeExclusiveLink({
    required this.start,
    required this.end,
    required this.control,
    required this.badgePos,
    required this.hasConflict,
  });
}

class _SkillTreeConnectorPainter extends CustomPainter {
  final List<_SkillTreeGraphEdge> edges;
  final List<_SkillTreeExclusiveLink> exclusiveLinks;
  final Color branchColor;

  const _SkillTreeConnectorPainter({
    required this.edges,
    this.exclusiveLinks = const [],
    required this.branchColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw OR mutual-exclusion dashed curves first
    for (final ex in exclusiveLinks) {
      final path = Path()
        ..moveTo(ex.start.dx, ex.start.dy)
        ..quadraticBezierTo(ex.control.dx, ex.control.dy, ex.end.dx, ex.end.dy);
      final paint = Paint()
        ..color = ex.hasConflict ? const Color(0xFFFF5252) : const Color(0xFFFF5252).withValues(alpha: 0.65)
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke;

      for (final metric in path.computeMetrics()) {
        double dist = 0.0;
        const double dash = 5.0;
        const double gap = 4.0;
        while (dist < metric.length) {
          final double next = (dist + dash).clamp(0.0, metric.length);
          canvas.drawPath(metric.extractPath(dist, next), paint);
          dist += dash + gap;
        }
      }
    }

    for (final edge in edges) {
      final Color lineColor = edge.isMet ? const Color(0xFFFFD54F) : Colors.white24;
      final path = Path()..moveTo(edge.start.dx, edge.start.dy);

      if (edge.isSkipTier) {
        final double stepOutX = edge.start.dx + 12.0;
        final double stepInX = edge.end.dx - 16.0;
        path
          ..lineTo(stepOutX, edge.start.dy)
          ..lineTo(stepOutX, edge.gutterY)
          ..lineTo(stepInX, edge.gutterY)
          ..lineTo(stepInX, edge.end.dy)
          ..lineTo(edge.end.dx - 6.0, edge.end.dy);
      } else if ((edge.start.dy - edge.end.dy).abs() < 1.0) {
        path.lineTo(edge.end.dx - 6.0, edge.end.dy);
      } else {
        final double midX = (edge.start.dx + edge.end.dx) / 2.0;
        path
          ..lineTo(midX, edge.start.dy)
          ..lineTo(midX, edge.end.dy)
          ..lineTo(edge.end.dx - 6.0, edge.end.dy);
      }

      if (edge.isMet) {
        final glowPaint = Paint()
          ..color = branchColor.withValues(alpha: 0.38)
          ..strokeWidth = 5.0
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, glowPaint);
      }

      final linePaint = Paint()
        ..color = lineColor
        ..strokeWidth = edge.isMet ? 2.4 : 1.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, linePaint);

      final arrowPath = Path()
        ..moveTo(edge.end.dx, edge.end.dy)
        ..lineTo(edge.end.dx - 7.5, edge.end.dy - 4.5)
        ..lineTo(edge.end.dx - 7.5, edge.end.dy + 4.5)
        ..close();
      canvas.drawPath(
        arrowPath,
        Paint()
          ..color = lineColor
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SkillTreeConnectorPainter oldDelegate) {
    return oldDelegate.edges != edges ||
        oldDelegate.exclusiveLinks != exclusiveLinks ||
        oldDelegate.branchColor != branchColor;
  }
}

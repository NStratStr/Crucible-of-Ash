import 'package:flutter/material.dart';
import '../../core/audio/global_audio_service.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';
import '../../shared/widgets/gothic_header_bar.dart';
import 'relic_service.dart';
import 'relic_set_codex_dialog.dart';

class RelicForgeScreen extends StatefulWidget {
  final RelicService relicService;
  final List<UnitEntity> brigadeUnits;
  final int totalIchor;
  final int cursedOre;
  final ValueChanged<int>? onIchorChanged;
  final ValueChanged<int>? onOreChanged;
  final int brimSlagCores;
  final int solarIron;
  final int quicksilver;
  final void Function(String catalystType, int amount)? onCatalystSpent;
  final int currentChapter;
  final int completedLinearStages;
  final int forgeTier;
  final int sculptorLevel;

  const RelicForgeScreen({
    super.key,
    required this.relicService,
    required this.brigadeUnits,
    required this.totalIchor,
    this.cursedOre = 0,
    this.onIchorChanged,
    this.onOreChanged,
    this.brimSlagCores = 0,
    this.solarIron = 0,
    this.quicksilver = 0,
    this.onCatalystSpent,
    this.currentChapter = 1,
    this.completedLinearStages = 0,
    this.forgeTier = 1,
    this.sculptorLevel = 1,
  });

  @override
  State<RelicForgeScreen> createState() => _RelicForgeScreenState();
}

class _RelicForgeScreenState extends State<RelicForgeScreen> {
  String? _selectedUnitId;
  RelicSlot? _slotFilter;
  RelicSetType? _setTypeFilter;
  int _selectedCraftTier = 1; // 1: Rare (Lv.1+), 2: Epic (Lv.5+), 3: Legendary (Lv.10+)
  int _activeTab = 0; // 0: Armory & Equip, 1: Crafting Anvil, 2: Jewels & Enchants
  String? _selectedBenchRelicId;

  bool _isCraftTierUnlocked(int tier) {
    if (tier == 1) return true;
    if (tier == 2) return widget.sculptorLevel >= 5;
    return widget.sculptorLevel >= 10;
  }

  RelicRarity _rarityForCraftTier(int tier) {
    if (tier >= 3) return RelicRarity.legendary;
    if (tier == 2) return RelicRarity.epic;
    return RelicRarity.rare;
  }

  double _craftTierCostMult(int tier) => tier >= 3 ? 3.0 : (tier == 2 ? 2.0 : 1.0);

  int _craftTierCatalystCost(int tier, int baseCost) => baseCost * tier;

  @override
  void initState() {
    super.initState();
    if (widget.brigadeUnits.isNotEmpty) {
      _selectedUnitId = widget.brigadeUnits.first.id;
    }
    widget.relicService.addListener(_onRelicUpdate);
  }

  @override
  void dispose() {
    widget.relicService.removeListener(_onRelicUpdate);
    super.dispose();
  }

  void _onRelicUpdate() {
    if (mounted) setState(() {});
  }

  int get _forgeIchorCost => widget.forgeTier >= 2 ? 80 : 100;

  int get _forgeOreCost => widget.forgeTier >= 3 ? 19 : 25;

  int _blueprintGoldCost(int baseGold) =>
      widget.forgeTier >= 2 ? (baseGold * 0.80).round() : baseGold;

  int _blueprintOreCost(int baseOre) =>
      widget.forgeTier >= 3 ? (baseOre * 0.75).round() : baseOre;

  int _refineOreCost(RelicEntity relic) =>
      widget.forgeTier >= 3 ? (relic.upgradeCostOre * 0.75).round().clamp(1, 9999) : relic.upgradeCostOre;

  int _catalystStock(String? type) {
    switch (type) {
      case 'brimSlag':
        return widget.brimSlagCores;
      case 'solarIron':
        return widget.solarIron;
      case 'quicksilver':
        return widget.quicksilver;
      default:
        return 0;
    }
  }

  void _forgeNewRelic({
    RelicSetType? forcedSetType,
    int? baseGold,
    int? baseOre,
    String? catalystType,
    String? catalystName,
    int catalystCost = 0,
  }) {
    final bool isRoleCraft = forcedSetType != null;
    final int activeTier = isRoleCraft ? _selectedCraftTier : 1;
    final int ichorCost = baseGold != null
        ? (_blueprintGoldCost(baseGold) * _craftTierCostMult(activeTier)).round()
        : _forgeIchorCost;
    final int oreCost = baseOre != null
        ? (_blueprintOreCost(baseOre) * _craftTierCostMult(activeTier)).round()
        : _forgeOreCost;
    final int effectiveCatCost = isRoleCraft ? _craftTierCatalystCost(activeTier, catalystCost) : catalystCost;
    if (widget.totalIchor < ichorCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Insufficient Gold! Requires $ichorCost Gold to forge a Relic.'),
          backgroundColor: const Color(0xFFB3261E),
        ),
      );
      return;
    }
    if (widget.cursedOre < oreCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Insufficient Cursed Ore! Requires $oreCost Cursed Ore from Dungeons & Skirmishes.'),
          backgroundColor: const Color(0xFF00695C),
        ),
      );
      return;
    }
    if (effectiveCatCost > 0 && _catalystStock(catalystType) < effectiveCatCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Requires $effectiveCatCost $catalystName! Earn Dungeon Catalysts from Catacomb Delves, Bosses, or Sanctuary Bounties.'),
          backgroundColor: const Color(0xFF6A1B9A),
        ),
      );
      return;
    }

    widget.onIchorChanged?.call(widget.totalIchor - ichorCost);
    widget.onOreChanged?.call(widget.cursedOre - oreCost);
    if (effectiveCatCost > 0 && catalystType != null) {
      widget.onCatalystSpent?.call(catalystType, effectiveCatCost);
    }
    final forged = widget.relicService.forgeRandomRelic(
      rarity: isRoleCraft ? _rarityForCraftTier(activeTier) : null,
      chapter: widget.currentChapter,
      stageDepth: widget.completedLinearStages + 1,
      sculptorLevel: widget.sculptorLevel,
      forcedSetType: forcedSetType,
    );

    final String catNote = effectiveCatCost > 0 ? ' & $effectiveCatCost $catalystName' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Forged ${forged.name} (${forged.rarity.name.toUpperCase()})! Spent $ichorCost Gold, $oreCost Ore$catNote.'),
        backgroundColor: forged.rarityColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.brigadeUnits.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF111114),
        appBar: GothicHeaderBar(
          title: 'Relic Forge & Armory',
          categoryTag: 'Armory',
          totalIchor: widget.totalIchor,
          cursedOre: widget.cursedOre,
          actions: [
            IconButton(
              icon: const Icon(Icons.help_outline, color: Color(0xFFFFD54F), size: 20),
              tooltip: 'Relic & Set Guide',
              onPressed: () => RelicSetCodexDialog.show(context, currentChapter: widget.currentChapter),
            ),
          ],
        ),
        body: const Center(
          child: Text(
            'Recruit at least one unit to equip or refine Relics.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
      );
    }

    final selectedUnit = widget.brigadeUnits.firstWhere(
      (u) => u.id == _selectedUnitId,
      orElse: () => widget.brigadeUnits.first,
    );

    final equippedRelics = widget.relicService.getRelicsForUnit(selectedUnit.id);
    final bonuses = widget.relicService.calculateBonuses(selectedUnit.id);
    final unequipped = widget.relicService.unequippedRelics.where((r) {
      if (!RelicSlotArmature.activeSlots.contains(r.slot)) return false;
      if (_slotFilter != null && r.slot != _slotFilter) return false;
      if (_setTypeFilter != null && r.setType != _setTypeFilter) return false;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF111114),
      appBar: GothicHeaderBar(
        title: 'Relic Forge & Armory',
        categoryTag: 'Armory',
        totalIchor: widget.totalIchor,
        cursedOre: widget.cursedOre,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Color(0xFFFFD54F), size: 20),
            tooltip: 'Relic & Set Guide',
            onPressed: () => RelicSetCodexDialog.show(context, currentChapter: widget.currentChapter),
          ),
        ],
      ),
      body: Column(
        children: [
          // 3-Tab Workshop Selector
          _buildForgeTabBar(),

          // Hero Selector Carousel (shared across Armory & Jewels/Enchants)
          if (_activeTab != 1)
            SizedBox(
              height: 52,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                itemCount: widget.brigadeUnits.length,
                itemBuilder: (context, index) {
                  final unit = widget.brigadeUnits[index];
                  final isSelected = unit.id == _selectedUnitId;

                  return GestureDetector(
                    onTap: () => setState(() => _selectedUnitId = unit.id),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isSelected
                              ? [const Color(0xFF4A1818), const Color(0xFF211319)]
                              : [const Color(0xFF1D1C26), const Color(0xFF14131B)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFE5A93C)
                              : const Color(0xFF2E2D3C),
                          width: isSelected ? 1.4 : 1.0,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: const Color(0xFFE5A93C).withValues(alpha: 0.22),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected ? const Color(0xFFE5A93C) : Colors.white24,
                                width: 1,
                              ),
                            ),
                            child: ClipOval(
                              child: Image.asset(unit.effectiveAvatarAsset, fit: BoxFit.cover),
                            ),
                          ),
                          Text(
                            unit.name,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white60,
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          if (_activeTab == 1)
            Expanded(child: _buildCraftingAnvilTab())
          else if (_activeTab == 2)
            Expanded(child: _buildJewelsAndEnchantsTab(selectedUnit, equippedRelics))
          else ...[
            // Equipped Relic Slots (4 Slots: Weapon, Armor, Talisman, Sigil)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: RelicSlotArmature.activeSlots.map((slot) {
                  final relic = equippedRelics.where((r) => r.slot == slot).firstOrNull;
                  return Expanded(
                    child: _buildEquipmentSlotCard(
                      slot: slot,
                      relic: relic,
                      unitId: selectedUnit.id,
                      equippedRelics: equippedRelics,
                    ),
                  );
                }).toList(),
              ),
            ),

          // Total Unit Combat Attributes & Gear Loadout Overview
          Container(
            margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1B1927), Color(0xFF12111A)],
              ),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.38)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildHeroStatPill(
                      label: 'TOTAL HP',
                      baseVal: selectedUnit.maxHp,
                      bonusVal: bonuses.bonusHp,
                      color: const Color(0xFF81C784),
                      icon: Icons.favorite,
                    ),
                    _buildHeroStatPill(
                      label: 'TOTAL ATK',
                      baseVal: selectedUnit.attack,
                      bonusVal: bonuses.bonusAttack,
                      color: const Color(0xFFFF8A65),
                      icon: Icons.colorize,
                    ),
                    _buildHeroStatPill(
                      label: 'TOTAL DEF',
                      baseVal: selectedUnit.armor,
                      bonusVal: bonuses.bonusDefense,
                      color: const Color(0xFF64B5F6),
                      icon: Icons.shield,
                    ),
                    _buildHeroStatPill(
                      label: 'TOTAL SPD',
                      baseVal: selectedUnit.speed,
                      bonusVal: bonuses.bonusSpeed,
                      color: const Color(0xFFFFD54F),
                      icon: Icons.speed,
                    ),
                    _buildHeroStatPill(
                      label: 'CRIT RATE',
                      baseVal: (selectedUnit.critRate * 100).toInt(),
                      bonusVal: (bonuses.bonusCritRate * 100).toInt(),
                      isPercent: true,
                      color: const Color(0xFFBA68C8),
                      icon: Icons.flash_on,
                    ),
                  ],
                ),
                if (bonuses.bonusCritDamage > 0 ||
                    bonuses.bonusArmorPenetration > 0 ||
                    bonuses.bonusUltimateCharge > 0 ||
                    bonuses.bonusUltimateDamage > 0 ||
                    bonuses.bonusDebuffAccuracy > 0 ||
                    bonuses.bonusLifesteal > 0) ...[
                  const SizedBox(height: 6),
                  const Divider(color: Colors.white12, height: 1),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (bonuses.bonusCritDamage > 0)
                          _buildSpecialAffixBadge(
                            label: 'CRIT DMG',
                            val: '+${(bonuses.bonusCritDamage * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFFFF7043),
                          ),
                        if (bonuses.bonusArmorPenetration > 0)
                          _buildSpecialAffixBadge(
                            label: 'ARMOR PEN',
                            val: '+${(bonuses.bonusArmorPenetration * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFFE040FB),
                          ),
                        if (bonuses.bonusUltimateCharge > 0)
                          _buildSpecialAffixBadge(
                            label: 'ULT CHARGE',
                            val: '+${(bonuses.bonusUltimateCharge * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFFFFD54F),
                          ),
                        if (bonuses.bonusUltimateDamage > 0)
                          _buildSpecialAffixBadge(
                            label: 'ULT DMG',
                            val: '+${(bonuses.bonusUltimateDamage * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFFFF5252),
                          ),
                        if (bonuses.bonusDebuffAccuracy > 0)
                          _buildSpecialAffixBadge(
                            label: 'ACCURACY',
                            val: '+${(bonuses.bonusDebuffAccuracy * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFF7C4DFF),
                          ),
                        if (bonuses.bonusLifesteal > 0)
                          _buildSpecialAffixBadge(
                            label: 'LIFESTEAL',
                            val: '+${(bonuses.bonusLifesteal * 100).toStringAsFixed(1)}%',
                            color: const Color(0xFFEF5350),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Active Set Bonuses & Branch Synergy Summary
          if (bonuses.activeSetBonuses.isNotEmpty ||
              bonuses.bonusLifesteal > 0 ||
              bonuses.bonusDebuffAccuracy > 0 ||
              bonuses.bonusCritDamage > 0 ||
              bonuses.bonusUltimateDamage > 0)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: bonuses.activeSetBonuses.isNotEmpty
                    ? const Color(0xFF2E7D32).withValues(alpha: 0.2)
                    : const Color(0xFF1A1E29),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: bonuses.activeSetBonuses.isNotEmpty
                      ? const Color(0xFF2E7D32)
                      : Colors.white12,
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bonuses.activeSetBonuses.isNotEmpty)
                    Row(
                      children: [
                        const Icon(Icons.flash_on, size: 14, color: Color(0xFF81C784)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'ACTIVE SYNERGY: ${bonuses.activeSetBonuses.map((s) => RelicEntity.setName(s)).join(" • ")} '
                            '(${bonuses.activeSetBonuses.map((s) => RelicEntity.setBonusDescription(s)).join("; ")})',
                            style: const TextStyle(color: Color(0xFF81C784), fontSize: 9.5, fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  if (bonuses.bonusLifesteal > 0 ||
                      bonuses.bonusDebuffAccuracy > 0 ||
                      bonuses.bonusCritDamage > 0 ||
                      bonuses.bonusUltimateDamage > 0 ||
                      bonuses.activeSetBonuses.isNotEmpty) ...[
                    if (bonuses.activeSetBonuses.isNotEmpty) const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (bonuses.bonusLifesteal > 0 || bonuses.activeSetBonuses.contains(RelicSetType.bloodleech) || bonuses.activeSetBonuses.contains(RelicSetType.soulbinder))
                          _buildSpecialAffixBadge(
                            label: 'BLOOD TREE SYNERGY',
                            val: '+${(bonuses.bonusLifesteal * 100).toStringAsFixed(0)}% Leech',
                            color: const Color(0xFFFF5252),
                          ),
                        if (bonuses.bonusDebuffAccuracy > 0 || bonuses.activeSetBonuses.contains(RelicSetType.blightweaver) || bonuses.activeSetBonuses.contains(RelicSetType.hexseeker))
                          _buildSpecialAffixBadge(
                            label: 'PLAGUE TREE SYNERGY',
                            val: '+${(bonuses.bonusDebuffAccuracy * 100).toStringAsFixed(0)}% Acc',
                            color: const Color(0xFF69F0AE),
                          ),
                        if (bonuses.bonusCritDamage > 0 || bonuses.bonusUltimateDamage > 0 || bonuses.activeSetBonuses.contains(RelicSetType.executioner) || bonuses.activeSetBonuses.contains(RelicSetType.cataclysm))
                          _buildSpecialAffixBadge(
                            label: 'EMBER TREE SYNERGY',
                            val: '+${((bonuses.bonusCritDamage + bonuses.bonusUltimateDamage) * 100).toStringAsFixed(0)}% Burst',
                            color: const Color(0xFFFF9100),
                          ),
                        if (bonuses.bonusDefense > 0 || bonuses.activeSetBonuses.contains(RelicSetType.ironclad) || bonuses.activeSetBonuses.contains(RelicSetType.dreadnought))
                          _buildSpecialAffixBadge(
                            label: 'OSSUARY SYNERGY',
                            val: '+${bonuses.bonusDefense} Arm',
                            color: const Color(0xFFCE93D8),
                          ),
                        if (bonuses.bonusCinderPerAttack > 0 || bonuses.activeSetBonuses.contains(RelicSetType.cinderforged))
                          _buildSpecialAffixBadge(
                            label: 'CINDERFORGED',
                            val: '+${bonuses.bonusCinderPerAttack} Cinder/Atk',
                            color: const Color(0xFFFF6D00),
                          ),
                        if (bonuses.bonusAoeDamage > 0 || bonuses.activeSetBonuses.contains(RelicSetType.pyrebound))
                          _buildSpecialAffixBadge(
                            label: 'PYREBOUND',
                            val: '+${(bonuses.bonusAoeDamage * 100).toStringAsFixed(0)}% AoE',
                            color: const Color(0xFFFF7043),
                          ),
                        if (bonuses.bonusHealShieldPotency > 0 || bonuses.activeSetBonuses.contains(RelicSetType.sanctified))
                          _buildSpecialAffixBadge(
                            label: 'SANCTIFIED',
                            val: '+${(bonuses.bonusHealShieldPotency * 100).toStringAsFixed(0)}% Heal/Ward',
                            color: const Color(0xFF69F0AE),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 6),

          // Armory QoL Bar (Smart Auto-Equip & Batch Salvage)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _handleAutoEquip(selectedUnit),
                    icon: const Icon(Icons.auto_fix_high, size: 13),
                    label: Text(
                      'AUTO-EQUIP (${selectedUnit.name.split(" ").last.toUpperCase()})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF80CBC4),
                      side: const BorderSide(color: Color(0xFF26A69A), width: 1.0),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
                if (equippedRelics.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final count = widget.relicService.unequipAllForUnit(selectedUnit.id);
                        if (count > 0) {
                          GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.45);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Unequipped $count relic${count == 1 ? '' : 's'} from ${selectedUnit.name}.'),
                              backgroundColor: const Color(0xFF37474F),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.eject_rounded, size: 13),
                      label: const Text(
                        'UNEQUIP ALL',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFFD54F),
                        side: BorderSide(color: const Color(0xFFFFD54F).withValues(alpha: 0.65), width: 1.0),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showBatchSalvageDialog,
                    icon: const Icon(Icons.recycling, size: 13),
                    label: Text(
                      'BATCH SALVAGE (${widget.relicService.unequippedRelics.where((r) => RelicSlotArmature.activeSlots.contains(r.slot)).length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFF8A80),
                        side: BorderSide(color: const Color(0xFFEF5350).withValues(alpha: 0.75), width: 1.0),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Text(
                    'LOADOUTS:',
                    style: TextStyle(color: Color(0xFFD4AF37), fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
                  ),
                  const SizedBox(width: 8),
                  for (final presetSlot in [1, 2]) ...[
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: presetSlot == 1 ? 6 : 0),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF1D1B29), Color(0xFF13121B)],
                          ),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: widget.relicService.hasLoadoutPreset(selectedUnit.id, presetSlot)
                                ? const Color(0xFFD4AF37).withValues(alpha: 0.55)
                                : const Color(0xFF2B2B38),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  final applied = widget.relicService.applyLoadoutPreset(selectedUnit.id, presetSlot);
                                  if (applied > 0) {
                                    GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.5);
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        applied > 0
                                            ? 'Applied Loadout Preset $presetSlot ($applied relics equipped).'
                                            : 'Preset $presetSlot is empty—tap Save icon to store current gear.',
                                      ),
                                      backgroundColor: const Color(0xFF1B1927),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                                child: Text(
                                  widget.relicService.hasLoadoutPreset(selectedUnit.id, presetSlot)
                                      ? 'EQUIP PRESET $presetSlot'
                                      : 'PRESET $presetSlot (EMPTY)',
                                  style: TextStyle(
                                    color: widget.relicService.hasLoadoutPreset(selectedUnit.id, presetSlot)
                                        ? const Color(0xFFFFD54F)
                                        : Colors.white54,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                final saved = widget.relicService.saveLoadoutPreset(selectedUnit.id, presetSlot);
                                GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.45);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Saved $saved equipped relic(s) to Preset $presetSlot!'),
                                    backgroundColor: const Color(0xFF1B5E20),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              },
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(Icons.save_outlined, size: 13, color: Color(0xFF80CBC4)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

          const SizedBox(height: 6),

          // Slot Filter Bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _buildFilterChip('ALL SLOTS', null),
                ...RelicSlotArmature.activeSlots.map((s) => _buildFilterChip(s.name.toUpperCase(), s)),
              ],
            ),
          ),

          const SizedBox(height: 4),

          // Set Synergy Filter Bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _buildSetFilterChip('ALL SETS', null, const Color(0xFFB3261E)),
                _buildSetFilterChip('BLOOD (2)', RelicSetType.bloodleech, const Color(0xFFEF5350)),
                _buildSetFilterChip('IRON (2)', RelicSetType.ironclad, const Color(0xFF42A5F5)),
                _buildSetFilterChip('TEMP (2)', RelicSetType.tempest, const Color(0xFF26C6DA)),
                _buildSetFilterChip('SHADOW (2)', RelicSetType.shadowstalker, const Color(0xFFFFB300)),
                _buildSetFilterChip('PIERCE (2)', RelicSetType.bonepiercer, const Color(0xFFE040FB)),
                _buildSetFilterChip('SOUL (2)', RelicSetType.soulbinder, const Color(0xFFFFD54F)),
                _buildSetFilterChip('HEX (2)', RelicSetType.hexseeker, const Color(0xFF7C4DFF)),
                _buildSetFilterChip('EXEC (4)', RelicSetType.executioner, const Color(0xFFAB47BC)),
                _buildSetFilterChip('BLIGHT (4)', RelicSetType.blightweaver, const Color(0xFF66BB6A)),
                _buildSetFilterChip('DREAD (4)', RelicSetType.dreadnought, const Color(0xFF7E57C2)),
                _buildSetFilterChip('CATACLYSM (4)', RelicSetType.cataclysm, const Color(0xFFFF5252)),
                _buildSetFilterChip('CINDER (2/4)', RelicSetType.cinderforged, const Color(0xFFFF6D00)),
                _buildSetFilterChip('AOE (2/4)', RelicSetType.pyrebound, const Color(0xFFFF7043)),
                _buildSetFilterChip('HEAL (2/4)', RelicSetType.sanctified, const Color(0xFF69F0AE)),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Unequipped Relics List
          Expanded(
            child: unequipped.isEmpty
                ? Center(
                    child: Text(
                      'No unequipped ${_slotFilter != null ? _slotFilter!.name.toUpperCase() : ""} ${_setTypeFilter != null ? RelicEntity.setName(_setTypeFilter!) : ""} relics in inventory.\nOpen the CRAFTING ANVIL tab to forge more!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: unequipped.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final relic = unequipped[index];
                      return _buildInventoryRelicCard(
                        relic: relic,
                        targetUnitId: selectedUnit.id,
                        equippedRelics: equippedRelics,
                      );
                    },
                  ),
          ),
          ],
        ],
      ),
    );
  }

  void _refineRelic(RelicEntity relic) {
    final maxCap = RelicEntity.maxRefinementTierForChapter(widget.currentChapter);
    if (!relic.canUpgradeForChapter(widget.currentChapter)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Refinement capped at +$maxCap! Conquer Chapter ${widget.currentChapter} World Titan to promote the realm and unlock higher refinement.',
          ),
          backgroundColor: const Color(0xFFE5A93C),
        ),
      );
      return;
    }

    final cost = relic.upgradeCostIchor;
    final int oreCost = _refineOreCost(relic);
    if (widget.totalIchor < cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Insufficient Gold! Refinement requires $cost Gold.'),
          backgroundColor: const Color(0xFFB3261E),
        ),
      );
      return;
    }
    if (widget.cursedOre < oreCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Insufficient Cursed Ore! Refinement requires $oreCost Cursed Ore.'),
          backgroundColor: const Color(0xFF00695C),
        ),
      );
      return;
    }

    widget.onIchorChanged?.call(widget.totalIchor - cost);
    widget.onOreChanged?.call(widget.cursedOre - oreCost);
    final upgraded = widget.relicService.upgradeRelic(relic.id);

    final bool rolledMilestone = upgraded.upgradeLevel == 2 ||
        upgraded.upgradeLevel == 4 ||
        upgraded.upgradeLevel == 6 ||
        upgraded.upgradeLevel == 8 ||
        upgraded.upgradeLevel == 10;

    final String milestoneMsg = rolledMilestone && upgraded.subStats.isNotEmpty
        ? (upgraded.isMasterwork
            ? ' ★ MASTERWORK AWAKENING (+10): +10% Resonance across all attributes!'
            : ' ★ SUB-STAR UNLOCKED: ${upgraded.subStats.last.displayLabel}!')
        : '';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Refined to ${upgraded.displayName}! Attributes enhanced by +20%.$milestoneMsg'),
        backgroundColor: upgraded.rarityColor,
      ),
    );
  }

  void _handleAutoEquip(UnitEntity unit) {
    final beforeIds = widget.relicService.getRelicsForUnit(unit.id).map((r) => r.id).toSet();
    final result = widget.relicService.autoEquipBestForUnit(unit);
    final afterIds = result.equippedRelics.map((r) => r.id).toSet();
    final bool changed = beforeIds.length != afterIds.length || !beforeIds.containsAll(afterIds);
    GlobalAudioService().playSfx('sfx_equip', volumeMultiplier: 0.60);

    final String setLabel = result.activeSets.isEmpty
        ? 'Stats prioritized'
        : 'Sets: ${result.activeSets.map(RelicEntity.setName).join(", ")}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed
              ? 'Auto-Equipped ${result.equippedCount}/4 slots on ${unit.name} ($setLabel).'
              : 'Optimal loadout already equipped on ${unit.name}.',
        ),
        backgroundColor: const Color(0xFF1B5E20),
      ),
    );
  }

  void _salvageSingleRelic(RelicEntity relic) {
    final result = widget.relicService.salvageRelic(relic.id);
    if (result.salvagedCount == 0) return;
    widget.onIchorChanged?.call(widget.totalIchor + result.goldYield);
    widget.onOreChanged?.call(widget.cursedOre + result.oreYield);
    GlobalAudioService().playSfx('sfx_shatter.wav', volumeMultiplier: 0.65);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Salvaged ${relic.displayName}: +${result.goldYield} Gold • +${result.oreYield} Cursed Ore.'),
        backgroundColor: const Color(0xFF4E342E),
      ),
    );
  }

  void _showBatchSalvageDialog() {
    final unequippedActive = widget.relicService.unequippedRelics
        .where((r) => RelicSlotArmature.activeSlots.contains(r.slot))
        .toList();
    final bool hasCommon = unequippedActive.any((r) => r.rarity == RelicRarity.common && r.upgradeLevel == 0);
    final Set<RelicRarity> selectedRarities = {
      hasCommon ? RelicRarity.common : RelicRarity.rare,
    };
    bool excludeRefined = true;
    final bool hasActiveFilter = _slotFilter != null || _setTypeFilter != null;
    bool applyCurrentFilter = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final matches = widget.relicService.previewBatchSalvage(
            rarities: selectedRarities,
            slotFilter: applyCurrentFilter ? _slotFilter : null,
            setTypeFilter: applyCurrentFilter ? _setTypeFilter : null,
            excludeRefined: excludeRefined,
          );
          int previewGold = 0;
          int previewOre = 0;
          for (final r in matches) {
            final val = RelicService.previewSalvageValue(r);
            previewGold += val.gold;
            previewOre += val.ore;
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF16131F),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFEF5350), width: 1.3),
            ),
            title: const Row(
              children: [
                Icon(Icons.recycling, color: Color(0xFFFF8A80), size: 20),
                SizedBox(width: 8),
                Text(
                  'BATCH SALVAGE ARMORY',
                  style: TextStyle(color: Color(0xFFFF8A80), fontSize: 13.5, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dismantle unequipped relics into Gold and Cursed Ore:',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final rarity in [RelicRarity.common, RelicRarity.rare, RelicRarity.epic])
                        FilterChip(
                          label: Text(
                            rarity.name.toUpperCase(),
                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          selected: selectedRarities.contains(rarity),
                          selectedColor: const Color(0xFFB3261E).withValues(alpha: 0.45),
                          backgroundColor: const Color(0xFF1E1E28),
                          labelStyle: TextStyle(
                            color: selectedRarities.contains(rarity) ? Colors.white : Colors.white70,
                          ),
                          onSelected: (checked) {
                            setDialogState(() {
                              if (checked) {
                                selectedRarities.add(rarity);
                              } else {
                                selectedRarities.remove(rarity);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: excludeRefined,
                    activeColor: const Color(0xFF69F0AE),
                    title: const Text(
                      'Protect Refined (+1+) Relics',
                      style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                    onChanged: (val) => setDialogState(() => excludeRefined = val ?? true),
                  ),
                  if (hasActiveFilter)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: applyCurrentFilter,
                      activeColor: const Color(0xFF00E5FF),
                      title: const Text(
                        'Current Slot/Set Filter Only',
                        style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      onChanged: (val) => setDialogState(() => applyCurrentFilter = val ?? false),
                    ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E0C15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Text(
                      '${matches.length} Relics → +$previewGold Gold • +$previewOre Cursed Ore',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFFD54F),
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: matches.isNotEmpty ? const Color(0xFFC62828) : Colors.grey.shade800,
                  foregroundColor: Colors.white,
                ),
                onPressed: matches.isEmpty
                    ? null
                    : () {
                        final res = widget.relicService.batchSalvageUnequipped(
                          rarities: selectedRarities,
                          slotFilter: applyCurrentFilter ? _slotFilter : null,
                          setTypeFilter: applyCurrentFilter ? _setTypeFilter : null,
                          excludeRefined: excludeRefined,
                        );
                        Navigator.of(dialogCtx).pop();
                        if (res.salvagedCount > 0) {
                          widget.onIchorChanged?.call(widget.totalIchor + res.goldYield);
                          widget.onOreChanged?.call(widget.cursedOre + res.oreYield);
                          GlobalAudioService().playSfx('sfx_shatter.wav', volumeMultiplier: 0.70);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Batch Salvaged ${res.salvagedCount} Relics: +${res.goldYield} Gold • +${res.oreYield} Cursed Ore.'),
                              backgroundColor: const Color(0xFF4E342E),
                            ),
                          );
                        }
                      },
                child: Text('SALVAGE ${matches.length} RELICS'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildEquipmentSlotCard({
    required RelicSlot slot,
    required RelicEntity? relic,
    required String unitId,
    required List<RelicEntity> equippedRelics,
  }) {
    final bool hasRelic = relic != null;
    final Color setColor = hasRelic ? RelicEntity.setAccentColor(relic.setType) : const Color(0xFF2B2B36);
    final int setCount = hasRelic
        ? equippedRelics.where((r) => r.setType == relic.setType).length
        : 0;
    final bool isCrafted5 = hasRelic && RelicEntity.isFivePieceCraftedSet(relic.setType);
    final int setNeed = hasRelic
        ? (isCrafted5 ? 5 : RelicEntity.setMinPieces(relic.setType))
        : 2;
    final bool setActive = hasRelic && setCount >= (isCrafted5 ? 2 : setNeed);

    return GestureDetector(
      onTap: () {
        if (hasRelic) {
          final jewelLine = relic.socketedJewel != null ? '\nJewel: ${relic.socketedJewel!.displayName} (${relic.socketedJewel!.statSummary})' : '';
          final inscLine = relic.inscription != null ? '\nEnchant: ${relic.inscription!.displayName} (${relic.inscription!.statSummary})' : '';
          final subStatsText = relic.subStats.isNotEmpty
              ? '\nSub-Stars: ${relic.subStats.map((s) => "★ ${s.displayLabel}").join(" • ")}'
              : '';
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${relic.displayName} (${relic.rarity.name.toUpperCase()}): ${_formatRelicStats(relic)}'
                '$subStatsText$jewelLine$inscLine\n'
                'Set: ${RelicEntity.setName(relic.setType)} ($setCount/$setNeed) — ${RelicEntity.setBonusDescription(relic.setType)}',
              ),
              backgroundColor: const Color(0xFF1E1E2C),
              duration: const Duration(seconds: 4),
            ),
          );
        } else {
          setState(() => _slotFilter = slot);
        }
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: hasRelic
                ? [
                    setColor.withValues(alpha: 0.13),
                    const Color(0xFF14131C),
                  ]
                : [
                    const Color(0xFF191822),
                    const Color(0xFF13121A),
                  ],
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasRelic ? relic.rarityColor.withValues(alpha: 0.85) : const Color(0xFF2B2B38),
            width: hasRelic ? 1.4 : 1.0,
          ),
          boxShadow: hasRelic
              ? [
                  BoxShadow(
                    color: relic.rarityColor.withValues(alpha: 0.16),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Bold left Set-Group color bar
              Container(width: 4, color: hasRelic ? setColor : Colors.white10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 7),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                relic?.slotIcon ??
                                    (slot == RelicSlot.weapon
                                        ? Icons.colorize
                                        : (slot == RelicSlot.armor
                                            ? Icons.shield
                                            : (slot == RelicSlot.offhand
                                                ? Icons.security
                                                : (slot == RelicSlot.boots
                                                    ? Icons.directions_walk
                                                    : (slot == RelicSlot.talisman
                                                        ? Icons.auto_awesome
                                                        : (slot == RelicSlot.totem ? Icons.temple_buddhist : Icons.token)))))),
                                size: 13,
                                color: hasRelic ? setColor : Colors.white38,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                slot.name.toUpperCase(),
                                style: const TextStyle(
                                  color: Color(0xFF8E8EA0),
                                  fontSize: 7.2,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (hasRelic && relic.upgradeLevel > 0)
                            Text(
                              '+${relic.upgradeLevel}',
                              style: const TextStyle(
                                color: Color(0xFFE5A93C),
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        hasRelic ? relic.displayName : 'EMPTY SLOT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hasRelic ? Colors.white : Colors.white30,
                          fontWeight: FontWeight.bold,
                          fontSize: 9.2,
                        ),
                      ),
                      if (hasRelic) ...[
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: setColor.withValues(alpha: setActive ? 0.24 : 0.12),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: setActive ? const Color(0xFF69F0AE) : setColor.withValues(alpha: 0.65),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(RelicEntity.setIcon(relic.setType), size: 9, color: setColor),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  isCrafted5 && setCount >= 5
                                      ? '${RelicEntity.setName(relic.setType).split(' ').first} FULL 5/5'
                                      : '${RelicEntity.setName(relic.setType).split(' ').first} $setCount/$setNeed',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: setActive ? const Color(0xFF69F0AE) : setColor,
                                    fontSize: 7.3,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (relic.socketedJewel != null || relic.inscription != null) ...[
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 3,
                            runSpacing: 2,
                            alignment: WrapAlignment.center,
                            children: [
                              if (relic.socketedJewel != null)
                                Icon(Icons.diamond, size: 11, color: relic.socketedJewel!.color),
                              if (relic.inscription != null)
                                Icon(Icons.auto_fix_high, size: 11, color: relic.inscription!.color),
                            ],
                          ),
                        ],
                      ],
                      const SizedBox(height: 5),
                      if (hasRelic)
                        Row(
                          children: [
                            if (relic.canUpgrade) ...[
                              Expanded(
                                child: InkWell(
                                  onTap: () => _refineRelic(relic),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE5A93C).withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: const Color(0xFFE5A93C).withValues(alpha: 0.65), width: 0.7),
                                    ),
                                    child: const Text(
                                      'REFINE',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Color(0xFFE5A93C), fontSize: 7.0, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.45);
                                  widget.relicService.unequipRelic(relic.id);
                                },
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF5350).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFFEF5350).withValues(alpha: 0.75), width: 0.7),
                                  ),
                                  child: const Text(
                                    'UNEQUIP',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Color(0xFFFF8A80), fontSize: 7.0, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        const Text('TAP TO FILTER', style: TextStyle(color: Colors.white24, fontSize: 7.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, RelicSlot? slot) {
    final bool isSelected = _slotFilter == slot;

    return GestureDetector(
      onTap: () => setState(() => _slotFilter = slot),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFB3261E) : const Color(0xFF1E1E26),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? const Color(0xFFFF5252) : const Color(0xFF2B2B36),
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.white60,
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSetFilterChip(String label, RelicSetType? setType, Color accentColor) {
    final bool isSelected = _setTypeFilter == setType;

    return GestureDetector(
      onTap: () => setState(() => _setTypeFilter = setType),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withValues(alpha: 0.25) : const Color(0xFF1E1E26),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? accentColor : Colors.transparent,
            width: 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? accentColor : Colors.white60,
              fontSize: 8.0,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInventoryRelicCard({
    required RelicEntity relic,
    required String targetUnitId,
    required List<RelicEntity> equippedRelics,
  }) {
    final Color setColor = RelicEntity.setAccentColor(relic.setType);
    final int setCount = equippedRelics.where((r) => r.setType == relic.setType).length;
    final bool isCrafted5 = RelicEntity.isFivePieceCraftedSet(relic.setType);
    final int setNeed = isCrafted5 ? 5 : RelicEntity.setMinPieces(relic.setType);
    final bool completesOrActive = isCrafted5 ? (setCount + 1) >= 2 : (setCount + 1) >= setNeed;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            setColor.withValues(alpha: 0.11),
            const Color(0xFF14131C),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        boxShadow: completesOrActive
            ? [
                BoxShadow(
                  color: setColor.withValues(alpha: 0.14),
                  blurRadius: 8,
                ),
              ]
            : null,
        border: Border.all(color: relic.rarityColor.withValues(alpha: 0.65)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Bold left Set-Group color bar
            Container(width: 4, color: setColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: setColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: setColor.withValues(alpha: 0.65), width: 1.2),
                          ),
                          child: Icon(relic.slotIcon, color: setColor, size: 20),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          relic.slot.name.toUpperCase(),
                          style: const TextStyle(color: Colors.white54, fontSize: 7.0, fontWeight: FontWeight.w800),
                        ),
                      ],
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
                                  relic.displayName,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: relic.rarityColor.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  relic.rarity.name.toUpperCase(),
                                  style: TextStyle(color: relic.rarityColor, fontSize: 7.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                              if (relic.upgradeLevel > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE5A93C).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(3),
                                    border: Border.all(color: const Color(0xFFE5A93C), width: 0.5),
                                  ),
                                  child: Text(
                                    '+${relic.upgradeLevel}',
                                    style: const TextStyle(color: Color(0xFFE5A93C), fontSize: 7.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          // Set Group Pill showing live hero synergy progress
                          Wrap(
                            spacing: 5,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: setColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: setColor.withValues(alpha: 0.75), width: 0.9),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(RelicEntity.setIcon(relic.setType), size: 10, color: setColor),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${RelicEntity.setName(relic.setType)} • $setCount/$setNeed${(isCrafted5 && setCount >= 5) ? " FULL" : (setCount >= (isCrafted5 ? 2 : setNeed) ? " ACTIVE" : (completesOrActive ? " (+1 ACTIVE)" : ""))}',
                                      style: TextStyle(
                                        color: setCount >= (isCrafted5 ? 2 : setNeed) ? const Color(0xFF69F0AE) : setColor,
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (relic.socketedJewel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: relic.socketedJewel!.color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: relic.socketedJewel!.color.withValues(alpha: 0.65), width: 0.7),
                                  ),
                                  child: Text(
                                    '💎 ${relic.socketedJewel!.displayName}',
                                    style: TextStyle(color: relic.socketedJewel!.color, fontSize: 7.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              if (relic.inscription != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: relic.inscription!.color.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: relic.inscription!.color.withValues(alpha: 0.65), width: 0.7),
                                  ),
                                  child: Text(
                                    '✦ ${relic.inscription!.displayName}',
                                    style: TextStyle(color: relic.inscription!.color, fontSize: 7.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            RelicEntity.setBonusDescription(relic.setType),
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 8.8),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _formatRelicStats(relic),
                            style: const TextStyle(color: Color(0xFF80CBC4), fontSize: 9.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          _buildRelicComparisonRow(relic, targetUnitId),
                          if (relic.subStats.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              children: relic.subStats.map((s) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: s.displayColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: s.displayColor.withValues(alpha: 0.5), width: 0.8),
                                  ),
                                  child: Text(
                                    '★ ${s.displayLabel}',
                                    style: TextStyle(
                                      color: s.displayColor,
                                      fontSize: 8.0,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Column(
                      children: [
                        ElevatedButton(
                          onPressed: () {
                            widget.relicService.equipRelic(relicId: relic.id, unitId: targetUnitId);
                            final setPieces = widget.relicService
                                .getRelicsForUnit(targetUnitId)
                                .where((r) => r.setType == relic.setType)
                                .length;
                            if (setPieces >= 5) {
                              GlobalAudioService().playSfx('sfx_enrage.wav', volumeMultiplier: 0.65);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('✦ FULL 5/5 ${RelicEntity.setName(relic.setType).toUpperCase()} SET ACTIVATED!'),
                                  backgroundColor: const Color(0xFF6A1B9A),
                                ),
                              );
                            } else {
                              GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.45);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2B2B36),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          ),
                          child: const Text('EQUIP', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                        if (relic.isMasterwork) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD54F).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: const Color(0xFFFFD54F), width: 0.8),
                            ),
                            child: const Text(
                              '★ MASTER (+10)',
                              style: TextStyle(color: Color(0xFFFFD54F), fontSize: 7.5, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ] else if (relic.canUpgradeForChapter(widget.currentChapter)) ...[
                          const SizedBox(height: 4),
                          OutlinedButton(
                            onPressed: () => _refineRelic(relic),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFE5A93C), width: 1),
                              foregroundColor: const Color(0xFFE5A93C),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            ),
                            child: Text(
                              'REFINE (${relic.upgradeCostIchor}G / ${_refineOreCost(relic)}O)',
                              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'CH.${widget.currentChapter} CAP (+${RelicEntity.maxRefinementTierForChapter(widget.currentChapter)})',
                              style: const TextStyle(color: Colors.white54, fontSize: 7.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Builder(builder: (_) {
                          final val = RelicService.previewSalvageValue(relic);
                          return OutlinedButton(
                            onPressed: () => _salvageSingleRelic(relic),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: const Color(0xFFEF5350).withValues(alpha: 0.7), width: 0.9),
                              foregroundColor: const Color(0xFFFF8A80),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                            ),
                            child: Text(
                              'SALVAGE (+${val.gold}G/+${val.ore}O)',
                              style: const TextStyle(fontSize: 7.5, fontWeight: FontWeight.bold),
                            ),
                          );
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroStatPill({
    required String label,
    required int baseVal,
    required int bonusVal,
    required Color color,
    required IconData icon,
    bool isPercent = false,
  }) {
    final int total = baseVal + bonusVal;
    final String suffix = isPercent ? '%' : '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
            Text(
              '$total$suffix',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 10.5,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 7.5, fontWeight: FontWeight.bold),
            ),
            if (bonusVal > 0) ...[
              const SizedBox(width: 2),
              Text(
                '(+$bonusVal$suffix)',
                style: const TextStyle(color: Color(0xFF81C784), fontSize: 7.0, fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildForgeTabBar() {
    final int unequippedCount = widget.relicService.unequippedRelics
        .where((r) => RelicSlotArmature.activeSlots.contains(r.slot))
        .length;
    final tabs = [
      (idx: 0, label: 'ARMORY & EQUIP', badge: '$unequippedCount', icon: Icons.shield, color: const Color(0xFFE5A93C)),
      (idx: 1, label: 'CRAFTING ANVIL', badge: 'T${widget.forgeTier}', icon: Icons.fireplace, color: const Color(0xFFFF7043)),
      (idx: 2, label: 'JEWELS & ENCHANTS', badge: null, icon: Icons.diamond, color: const Color(0xFF26C6DA)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF181622), Color(0xFF111018)],
        ),
        border: Border(
          bottom: BorderSide(color: const Color(0xFFD4AF37).withValues(alpha: 0.28)),
        ),
      ),
      child: Row(
        children: tabs.map((t) {
          final bool active = _activeTab == t.idx;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTab = t.idx),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: active
                        ? [t.color.withValues(alpha: 0.24), t.color.withValues(alpha: 0.10)]
                        : [const Color(0xFF1E1D29), const Color(0xFF16151F)],
                  ),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: active ? t.color : const Color(0xFF2E2D3C),
                    width: active ? 1.4 : 1.0,
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: t.color.withValues(alpha: 0.22),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t.icon, size: 14, color: active ? t.color : Colors.white54),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        t.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active ? t.color : Colors.white60,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    if (t.badge != null) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: active ? t.color.withValues(alpha: 0.22) : Colors.black38,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: active ? t.color.withValues(alpha: 0.65) : Colors.white12,
                          ),
                        ),
                        child: Text(
                          t.badge!,
                          style: TextStyle(
                            color: active ? t.color : Colors.white54,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCraftingAnvilTab() {
    const blueprints = [
      (title: 'CINDERFORGED', sub: '+Cinder/Atk & Skill Cycling', setType: RelicSetType.cinderforged, baseGold: 150, baseOre: 60, catType: 'brimSlag', catName: 'Brim-Slag', catCost: 1, color: Color(0xFFFF6D00), icon: Icons.local_fire_department),
      (title: 'EXECUTIONER', sub: '+ATK & Crit DMG Burst', setType: RelicSetType.executioner, baseGold: 140, baseOre: 50, catType: 'brimSlag', catName: 'Brim-Slag', catCost: 1, color: Color(0xFFAB47BC), icon: Icons.colorize),
      (title: 'PYREBOUND', sub: '+AoE DMG & Burn Spread', setType: RelicSetType.pyrebound, baseGold: 140, baseOre: 55, catType: 'quicksilver', catName: 'Quicksilver', catCost: 1, color: Color(0xFFFF7043), icon: Icons.whatshot_outlined),
      (title: 'SANCTIFIED', sub: '+Heal & Aegis Shield Power', setType: RelicSetType.sanctified, baseGold: 130, baseOre: 45, catType: 'solarIron', catName: 'Solar-Iron', catCost: 1, color: Color(0xFF69F0AE), icon: Icons.healing),
      (title: 'IRONCLAD', sub: '+Armor, DEF & Vanguard Ward', setType: RelicSetType.ironclad, baseGold: 120, baseOre: 40, catType: 'solarIron', catName: 'Solar-Iron', catCost: 1, color: Color(0xFF42A5F5), icon: Icons.shield),
      (title: 'BLOODLEECH', sub: '+Lifesteal & Drain Sustain', setType: RelicSetType.bloodleech, baseGold: 130, baseOre: 45, catType: 'quicksilver', catName: 'Quicksilver', catCost: 1, color: Color(0xFFEF5350), icon: Icons.water_drop),
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Anvil Header + Random Forge CTA
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF211C2C), Color(0xFF14121B)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE5A93C).withValues(alpha: 0.50)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE5A93C).withValues(alpha: 0.10),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.fireplace, color: Color(0xFFFF7043), size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'ANVIL OF BLOOD & OBSIDIAN',
                          style: TextStyle(color: Color(0xFFE5A93C), fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => RelicSetCodexDialog.show(context, currentChapter: widget.currentChapter),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: const Color(0xFFD4AF37), width: 0.8),
                            ),
                            child: const Text(
                              'SET CODEX',
                              style: TextStyle(color: Color(0xFFFFD54F), fontSize: 8.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Forge targeted set gear with Dungeon Catalysts, or roll a random relic below.',
                      style: TextStyle(color: Colors.white60, fontSize: 10),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _forgeNewRelic(),
                icon: const Icon(Icons.fireplace, size: 14),
                label: Text(
                  'RANDOM ($_forgeIchorCost G / $_forgeOreCost O)',
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB3261E),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Catalyst Stock + Gear Tier Selector
        _buildRoleCraftingBar(includeBlueprints: false),
        const SizedBox(height: 10),

        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text(
            'TARGETED SET BLUEPRINTS',
            style: TextStyle(color: Color(0xFFE5A93C), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8),
          ),
        ),

        ...blueprints.map((bp) {
          final int g = (_blueprintGoldCost(bp.baseGold) * _craftTierCostMult(_selectedCraftTier)).round();
          final int o = (_blueprintOreCost(bp.baseOre) * _craftTierCostMult(_selectedCraftTier)).round();
          final int catNeed = _craftTierCatalystCost(_selectedCraftTier, bp.catCost);
          final bool hasCat = _catalystStock(bp.catType) >= catNeed;
          final bool isCrafted5 = RelicEntity.isFivePieceCraftedSet(bp.setType);
          final int setMin = RelicEntity.setMinPieces(bp.setType);

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF181820),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: bp.color.withValues(alpha: hasCat ? 0.65 : 0.25)),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: bp.color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: bp.color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: bp.color.withValues(alpha: 0.6)),
                            ),
                            child: Icon(bp.icon, color: bp.color, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      bp.title,
                                      style: TextStyle(color: bp.color, fontWeight: FontWeight.w900, fontSize: 11.5),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: bp.color.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: Text(
                                        isCrafted5 ? '2-5 PC SET' : '$setMin-PC SET',
                                        style: TextStyle(color: bp.color, fontSize: 7.5, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  RelicEntity.setBonusDescription(bp.setType),
                                  style: const TextStyle(color: Colors.white70, fontSize: 9.2),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Cost: $g Gold • $o Ore • ${catNeed}x ${bp.catName}',
                                  style: TextStyle(
                                    color: hasCat ? const Color(0xFFFFD54F) : Colors.white38,
                                    fontSize: 8.8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => _forgeNewRelic(
                              forcedSetType: bp.setType,
                              baseGold: bp.baseGold,
                              baseOre: bp.baseOre,
                              catalystType: bp.catType,
                              catalystName: bp.catName,
                              catalystCost: bp.catCost,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: hasCat ? bp.color : const Color(0xFF2B2B36),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            child: Text(
                              'FORGE',
                              style: TextStyle(
                                color: hasCat ? Colors.black : Colors.white54,
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildJewelsAndEnchantsTab(UnitEntity selectedUnit, List<RelicEntity> equippedRelics) {
    final allPickable = [
      ...equippedRelics,
      ...widget.relicService.unequippedRelics.where((r) => RelicSlotArmature.activeSlots.contains(r.slot)),
    ];
    if (allPickable.isEmpty) {
      return const Center(
        child: Text(
          'No relics available yet. Forge a relic in the CRAFTING ANVIL tab first!',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      );
    }

    final targetRelic = allPickable.where((r) => r.id == _selectedBenchRelicId).firstOrNull ?? allPickable.first;
    final setColor = RelicEntity.setAccentColor(targetRelic.setType);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          '1. SELECT RELIC TO SOCKET OR ENCHANT',
          style: TextStyle(color: Color(0xFF26C6DA), fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 54,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: allPickable.length,
            itemBuilder: (ctx, i) {
              final r = allPickable[i];
              final selected = r.id == targetRelic.id;
              final sc = RelicEntity.setAccentColor(r.setType);
              return GestureDetector(
                onTap: () => setState(() => _selectedBenchRelicId = r.id),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? sc.withValues(alpha: 0.2) : const Color(0xFF181820),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: selected ? sc : const Color(0xFF2B2B36), width: selected ? 1.5 : 1.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(r.slotIcon, size: 15, color: sc),
                      const SizedBox(width: 6),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            r.displayName,
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              Text(
                                r.equippedUnitId == selectedUnit.id ? 'EQUIPPED' : 'BAG',
                                style: const TextStyle(color: Colors.white54, fontSize: 7.5, fontWeight: FontWeight.w700),
                              ),
                              if (r.socketedJewel != null) ...[
                                const SizedBox(width: 4),
                                Icon(Icons.diamond, size: 9, color: r.socketedJewel!.color),
                              ],
                              if (r.inscription != null) ...[
                                const SizedBox(width: 2),
                                Icon(Icons.auto_fix_high, size: 9, color: r.inscription!.color),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // Selected Relic Current Status Card
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [setColor.withValues(alpha: 0.14), const Color(0xFF14131C)],
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: setColor.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Icon(targetRelic.slotIcon, color: setColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${targetRelic.displayName} • ${RelicEntity.setName(targetRelic.setType)}',
                      style: TextStyle(color: setColor, fontWeight: FontWeight.bold, fontSize: 11.5),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          targetRelic.socketedJewel != null
                              ? '💎 Jewel T${targetRelic.jewelTier}/3: ${targetRelic.socketedJewel!.displayName}'
                              : '💎 Jewel: Empty Socket',
                          style: TextStyle(
                            color: targetRelic.socketedJewel?.color ?? Colors.white38,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          targetRelic.inscription != null
                              ? '✦ Enchant T${targetRelic.inscriptionTier}/3: ${targetRelic.inscription!.displayName}'
                              : '✦ Enchant: None Etched',
                          style: TextStyle(
                            color: targetRelic.inscription?.color ?? Colors.white38,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (targetRelic.socketedJewel != null && targetRelic.jewelTier < 3 ||
                        targetRelic.inscription != null && targetRelic.inscriptionTier < 3) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (targetRelic.socketedJewel != null && targetRelic.jewelTier < 3)
                            Builder(builder: (bCtx) {
                              final int gCost = targetRelic.jewelTier == 1 ? 150 : 240;
                              final int oCost = targetRelic.jewelTier == 1 ? 25 : 40;
                              return OutlinedButton.icon(
                                onPressed: () {
                                  if (widget.totalIchor < gCost || widget.cursedOre < oCost) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Requires $gCost Gold & $oCost Cursed Ore to upgrade Jewel to Tier ${targetRelic.jewelTier + 1}.'),
                                        backgroundColor: const Color(0xFFB3261E),
                                      ),
                                    );
                                    return;
                                  }
                                  widget.onIchorChanged?.call(widget.totalIchor - gCost);
                                  widget.onOreChanged?.call(widget.cursedOre - oCost);
                                  final upgraded = widget.relicService.upgradeJewelTier(targetRelic.id);
                                  GlobalAudioService().playSfx('sfx_spell.wav', volumeMultiplier: 0.65);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Upgraded ${upgraded.socketedJewel!.displayName} to Tier ${upgraded.jewelTier}/3!'),
                                      backgroundColor: const Color(0xFF1B5E20),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.upgrade, size: 12),
                                label: Text('JEWEL T${targetRelic.jewelTier}->T${targetRelic.jewelTier + 1} (${gCost}G/${oCost}O)', style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: targetRelic.socketedJewel!.color,
                                  side: BorderSide(color: targetRelic.socketedJewel!.color.withValues(alpha: 0.7)),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 24),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              );
                            }),
                          if (targetRelic.inscription != null && targetRelic.inscriptionTier < 3)
                            Builder(builder: (bCtx) {
                              final int gCost = targetRelic.inscriptionTier == 1 ? 180 : 280;
                              final int oCost = targetRelic.inscriptionTier == 1 ? 30 : 50;
                              return OutlinedButton.icon(
                                onPressed: () {
                                  if (widget.totalIchor < gCost || widget.cursedOre < oCost) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Requires $gCost Gold & $oCost Cursed Ore to upgrade Enchant to Tier ${targetRelic.inscriptionTier + 1}.'),
                                        backgroundColor: const Color(0xFFB3261E),
                                      ),
                                    );
                                    return;
                                  }
                                  widget.onIchorChanged?.call(widget.totalIchor - gCost);
                                  widget.onOreChanged?.call(widget.cursedOre - oCost);
                                  final upgraded = widget.relicService.upgradeInscriptionTier(targetRelic.id);
                                  GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.65);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Upgraded ${upgraded.inscription!.displayName} to Tier ${upgraded.inscriptionTier}/3!'),
                                      backgroundColor: const Color(0xFF4A148C),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.upgrade, size: 12),
                                label: Text('ENCHANT T${targetRelic.inscriptionTier}->T${targetRelic.inscriptionTier + 1} (${gCost}G/${oCost}O)', style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: targetRelic.inscription!.color,
                                  side: BorderSide(color: targetRelic.inscription!.color.withValues(alpha: 0.7)),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 24),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              );
                            }),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        const Text(
          '2. SOCKET RUNIC JEWEL (120 GOLD / 20 ORE)',
          style: TextStyle(color: Color(0xFFFFD54F), fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
        ),
        const SizedBox(height: 6),
        ...RelicJewelType.values.map((jewel) {
          final bool active = targetRelic.socketedJewel == jewel;
          final bool canAfford = widget.totalIchor >= jewel.goldCost && widget.cursedOre >= jewel.oreCost;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF181820),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: active ? jewel.color : jewel.color.withValues(alpha: 0.35), width: active ? 1.5 : 1.0),
            ),
            child: Row(
              children: [
                Icon(jewel.icon, color: jewel.color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(jewel.displayName, style: TextStyle(color: jewel.color, fontWeight: FontWeight.bold, fontSize: 11)),
                      Text(jewel.statSummary, style: const TextStyle(color: Colors.white70, fontSize: 9.2)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: active
                      ? null
                      : () async {
                          if (!canAfford) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Requires ${jewel.goldCost} Gold & ${jewel.oreCost} Cursed Ore to socket ${jewel.displayName}.'),
                                backgroundColor: const Color(0xFFB3261E),
                              ),
                            );
                            return;
                          }
                          if (targetRelic.socketedJewel != null) {
                            final existing = targetRelic.socketedJewel!;
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                backgroundColor: const Color(0xFF16131F),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: jewel.color, width: 1.2),
                                ),
                                title: const Text('REPLACE SOCKETED JEWEL?', style: TextStyle(color: Color(0xFFFFD54F), fontSize: 13.5, fontWeight: FontWeight.w900)),
                                content: Text(
                                  'Overwrite ${existing.displayName} (${existing.statSummary}) on ${targetRelic.displayName} with ${jewel.displayName} (${jewel.statSummary})?\n\nCost: ${jewel.goldCost} Gold & ${jewel.oreCost} Cursed Ore.',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: jewel.color, foregroundColor: Colors.black),
                                    onPressed: () => Navigator.of(dCtx).pop(true),
                                    child: const Text('REPLACE', style: TextStyle(fontWeight: FontWeight.w900)),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !mounted) return;
                          }
                          widget.onIchorChanged?.call(widget.totalIchor - jewel.goldCost);
                          widget.onOreChanged?.call(widget.cursedOre - jewel.oreCost);
                          widget.relicService.socketJewel(relicId: targetRelic.id, jewel: jewel);
                          GlobalAudioService().playSfx('sfx_spell.wav', volumeMultiplier: 0.6);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Socketed ${jewel.displayName} into ${targetRelic.displayName}! (${jewel.statSummary})'),
                              backgroundColor: const Color(0xFF1B5E20),
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: active ? Colors.white12 : jewel.color,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(
                    active ? 'ACTIVE' : 'SOCKET',
                    style: TextStyle(color: active ? Colors.white54 : Colors.black, fontSize: 9.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),

        const Text(
          '3. ETCH INSCRIPTION / ENCHANTMENT (160 GOLD / 30 ORE)',
          style: TextStyle(color: Color(0xFFE040FB), fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: 0.7),
        ),
        const SizedBox(height: 6),
        ...RelicInscriptionType.values.map((insc) {
          final bool active = targetRelic.inscription == insc;
          final bool canAfford = widget.totalIchor >= insc.goldCost && widget.cursedOre >= insc.oreCost;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF181820),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: active ? insc.color : insc.color.withValues(alpha: 0.35), width: active ? 1.5 : 1.0),
            ),
            child: Row(
              children: [
                Icon(insc.icon, color: insc.color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(insc.displayName, style: TextStyle(color: insc.color, fontWeight: FontWeight.bold, fontSize: 11)),
                      Text(insc.statSummary, style: const TextStyle(color: Colors.white70, fontSize: 9.2)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: active
                      ? null
                      : () async {
                          if (!canAfford) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Requires ${insc.goldCost} Gold & ${insc.oreCost} Cursed Ore to etch ${insc.displayName}.'),
                                backgroundColor: const Color(0xFFB3261E),
                              ),
                            );
                            return;
                          }
                          if (targetRelic.inscription != null) {
                            final existing = targetRelic.inscription!;
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                backgroundColor: const Color(0xFF16131F),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: insc.color, width: 1.2),
                                ),
                                title: const Text('REPLACE ETCHED ENCHANT?', style: TextStyle(color: Color(0xFFE040FB), fontSize: 13.5, fontWeight: FontWeight.w900)),
                                content: Text(
                                  'Overwrite ${existing.displayName} (${existing.statSummary}) on ${targetRelic.displayName} with ${insc.displayName} (${insc.statSummary})?\n\nCost: ${insc.goldCost} Gold & ${insc.oreCost} Cursed Ore.',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: insc.color, foregroundColor: Colors.black),
                                    onPressed: () => Navigator.of(dCtx).pop(true),
                                    child: const Text('REPLACE', style: TextStyle(fontWeight: FontWeight.w900)),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed != true || !mounted) return;
                          }
                          widget.onIchorChanged?.call(widget.totalIchor - insc.goldCost);
                          widget.onOreChanged?.call(widget.cursedOre - insc.oreCost);
                          widget.relicService.etchInscription(relicId: targetRelic.id, inscription: insc);
                          GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.65);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Etched ${insc.displayName} onto ${targetRelic.displayName}! (${insc.statSummary})'),
                              backgroundColor: const Color(0xFF4A148C),
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: active ? Colors.white12 : insc.color,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(
                    active ? 'ACTIVE' : 'ETCH',
                    style: TextStyle(color: active ? Colors.white54 : Colors.black, fontSize: 9.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRoleCraftingBar({bool includeBlueprints = true}) {
    const blueprints = [
      (title: 'CINDER', sub: '+Cinder/Atk', setType: RelicSetType.cinderforged, baseGold: 150, baseOre: 60, catType: 'brimSlag', catName: 'Brim-Slag', catShort: '1 Slag', catCost: 1, color: Color(0xFFFF6D00), icon: Icons.local_fire_department),
      (title: 'ATK / CRIT', sub: '+ATK & Crit DMG', setType: RelicSetType.executioner, baseGold: 140, baseOre: 50, catType: 'brimSlag', catName: 'Brim-Slag', catShort: '1 Slag', catCost: 1, color: Color(0xFFAB47BC), icon: Icons.colorize),
      (title: 'AOE / BURN', sub: '+AoE DMG & Burn', setType: RelicSetType.pyrebound, baseGold: 140, baseOre: 55, catType: 'quicksilver', catName: 'Quicksilver', catShort: '1 Quicksilv', catCost: 1, color: Color(0xFFFF7043), icon: Icons.whatshot_outlined),
      (title: 'HEAL / WARD', sub: '+Heal & Shield', setType: RelicSetType.sanctified, baseGold: 130, baseOre: 45, catType: 'solarIron', catName: 'Solar-Iron', catShort: '1 Solar', catCost: 1, color: Color(0xFF69F0AE), icon: Icons.healing),
      (title: 'TANK / DEF', sub: '+Armor & DEF', setType: RelicSetType.ironclad, baseGold: 120, baseOre: 40, catType: 'solarIron', catName: 'Solar-Iron', catShort: '1 Solar', catCost: 1, color: Color(0xFF42A5F5), icon: Icons.shield),
      (title: 'DRAIN / LEECH', sub: '+Lifesteal', setType: RelicSetType.bloodleech, baseGold: 130, baseOre: 45, catType: 'quicksilver', catName: 'Quicksilver', catShort: '1 Quicksilv', catCost: 1, color: Color(0xFFEF5350), icon: Icons.water_drop),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: const BoxDecoration(
        color: Color(0xFF12121A),
        border: Border(bottom: BorderSide(color: Color(0xFF2B2B36))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text(
                'DUNGEON CATALYSTS:',
                style: TextStyle(color: Color(0xFF8E8EA0), fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '🔥 Brim-Slag: ${widget.brimSlagCores}   •   🛡️ Solar-Iron: ${widget.solarIron}   •   ⚗️ Quicksilver: ${widget.quicksilver}   (Farm Catacomb Delves / Bosses)',
                  style: const TextStyle(color: Color(0xFFCE93D8), fontSize: 8.5, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Text(
                  'GEAR TIER (SCULPTOR LV.${widget.sculptorLevel}):',
                  style: const TextStyle(color: Color(0xFF8E8EA0), fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
                const SizedBox(width: 6),
                Builder(
                  builder: (context) {
                    final int pTier = RelicEntity.forgeTierForLevel(widget.sculptorLevel);
                    final double pMult = RelicEntity.forgeTierStatMultiplier(pTier);
                    final int? nextLv = pTier >= 5 ? null : (pTier == 1 ? 20 : (pTier + 1) * 10);
                    return Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF241D12),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        nextLv != null
                            ? 'POWER T$pTier (${pMult.toStringAsFixed(2)}×) • NEXT LV.$nextLv'
                            : 'POWER T$pTier (${pMult.toStringAsFixed(2)}×) MAX',
                        style: const TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 7.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    );
                  },
                ),
                for (final t in [
                  (tier: 1, label: 'TIER I • RARE (Lv.1)', reqLv: 1, color: const Color(0xFF42A5F5)),
                  (tier: 2, label: 'TIER II • EPIC (Lv.5)', reqLv: 5, color: const Color(0xFFAB47BC)),
                  (tier: 3, label: 'TIER III • LEGENDARY (Lv.10)', reqLv: 10, color: const Color(0xFFFFB300)),
                ]) ...[
                  Builder(
                    builder: (context) {
                      final bool unlocked = _isCraftTierUnlocked(t.tier);
                      final bool isSelected = _selectedCraftTier == t.tier;
                      return GestureDetector(
                        onTap: () {
                          if (!unlocked) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${t.label} unlocks at Ash Sculptor Lv. ${t.reqLv} (Current: Lv. ${widget.sculptorLevel})!'),
                                backgroundColor: const Color(0xFF37474F),
                              ),
                            );
                            return;
                          }
                          setState(() => _selectedCraftTier = t.tier);
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? t.color.withValues(alpha: 0.22)
                                : (unlocked ? const Color(0xFF1A1B24) : const Color(0xFF101016)),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: isSelected ? t.color : (unlocked ? Colors.white24 : Colors.white10),
                              width: isSelected ? 1.3 : 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!unlocked) ...[
                                const Icon(Icons.lock_outline, size: 11, color: Colors.white38),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                t.label,
                                style: TextStyle(
                                  color: isSelected ? t.color : (unlocked ? Colors.white70 : Colors.white38),
                                  fontSize: 8.3,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          if (includeBlueprints) ...[
            const SizedBox(height: 5),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: Text(
                      'CRAFT SET:',
                      style: TextStyle(color: Color(0xFFE5A93C), fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                    ),
                  ),
                  ...blueprints.map((bp) {
                    final int g = (_blueprintGoldCost(bp.baseGold) * _craftTierCostMult(_selectedCraftTier)).round();
                    final int o = (_blueprintOreCost(bp.baseOre) * _craftTierCostMult(_selectedCraftTier)).round();
                    final int catNeed = _craftTierCatalystCost(_selectedCraftTier, bp.catCost);
                    final bool hasCat = _catalystStock(bp.catType) >= catNeed;
                    final String catText = '${catNeed}x ${bp.catName.split("-").first}';
                    return Container(
                      margin: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () => _forgeNewRelic(
                          forcedSetType: bp.setType,
                          baseGold: bp.baseGold,
                          baseOre: bp.baseOre,
                          catalystType: bp.catType,
                          catalystName: bp.catName,
                          catalystCost: bp.catCost,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: bp.color.withValues(alpha: hasCat ? 0.14 : 0.05),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: hasCat ? bp.color.withValues(alpha: 0.70) : Colors.white12,
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(bp.icon, size: 13, color: hasCat ? bp.color : Colors.white38),
                              const SizedBox(width: 5),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${bp.title} ($g G / $o O + $catText)',
                                    style: TextStyle(color: hasCat ? bp.color : Colors.white54, fontSize: 8.6, fontWeight: FontWeight.w900),
                                  ),
                                  Text(
                                    bp.sub,
                                    style: const TextStyle(color: Colors.white60, fontSize: 7.8),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRelicComparisonRow(RelicEntity candidate, String unitId) {
    final equipped = widget.relicService
        .getRelicsForUnit(unitId)
        .where((r) => r.slot == candidate.slot)
        .firstOrNull;
    final int dAtk = candidate.totalAttack - (equipped?.totalAttack ?? 0);
    final int dDef = candidate.totalDefense - (equipped?.totalDefense ?? 0);
    final int dHp = candidate.totalHp - (equipped?.totalHp ?? 0);
    final int dSpd = candidate.totalSpeed - (equipped?.totalSpeed ?? 0);
    final int dCinder = candidate.totalCinderPerAttack - (equipped?.totalCinderPerAttack ?? 0);
    final int dAoePct = ((candidate.totalAoeDamage - (equipped?.totalAoeDamage ?? 0.0)) * 100).round();
    final int dHealPct = ((candidate.totalHealShieldPower - (equipped?.totalHealShieldPower ?? 0.0)) * 100).round();

    final List<Widget> chips = [];
    void addDelta(int val, String unit) {
      if (val == 0) return;
      final bool pos = val > 0;
      chips.add(
        Text(
          '${pos ? "+" : ""}$val $unit',
          style: TextStyle(
            color: pos ? const Color(0xFF69F0AE) : const Color(0xFFFF8A80),
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    addDelta(dAtk, 'ATK');
    addDelta(dDef, 'DEF');
    addDelta(dHp, 'HP');
    addDelta(dSpd, 'SPD');
    addDelta(dCinder, 'Cinder/Atk');
    addDelta(dAoePct, '% AoE');
    addDelta(dHealPct, '% Heal/Ward');

    if (chips.isEmpty) {
      return const Text(
        'vs Equipped: Equal base stats',
        style: TextStyle(color: Colors.white38, fontSize: 8.5),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          equipped == null ? 'Equip Gain:' : 'vs Equipped:',
          style: const TextStyle(color: Colors.white54, fontSize: 8.5, fontWeight: FontWeight.w600),
        ),
        ...chips,
      ],
    );
  }

  String _formatRelicStats(RelicEntity r) {
    final List<String> parts = [];
    if (r.bonusAttack > 0) parts.add('+${r.bonusAttack} ATK');
    if (r.bonusDefense > 0) parts.add('+${r.bonusDefense} DEF');
    if (r.bonusHp > 0) parts.add('+${r.bonusHp} HP');
    if (r.bonusSpeed > 0) parts.add('+${r.bonusSpeed} SPD');
    if (r.bonusCritRate > 0) parts.add('+${(r.bonusCritRate * 100).toInt()}% CRIT');
    return parts.isEmpty ? 'Pristine vessel' : parts.join(' • ');
  }

  Widget _buildSpecialAffixBadge({
    required String label,
    required String val,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontSize: 7.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 3),
          Text(
            val,
            style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

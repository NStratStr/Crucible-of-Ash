import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/services/daily_reward_limits_service.dart';
import '../../shared/models/relic_entity.dart';
import '../../shared/models/unit_entity.dart';
import '../../shared/widgets/gothic_header_bar.dart';
import '../combat_spatial/models/crucible_skill_tree_models.dart';
import '../relics/relic_service.dart';
import 'coop_sculptor_registry_service.dart';
import 'delve_models.dart';
import 'delve_service.dart';

/// Interactive Procedural Catacomb Delve Screen (Stygian Expeditions)
class CatacombDelveScreen extends StatefulWidget {
  final DelveService delveService;
  final List<UnitEntity> brigadeSquad;
  final RelicService? relicService;
  final CrucibleSkillTreeState? skillTreeState;
  final void Function(DelveRoom room, List<UnitEntity> squadWithHp) onLaunchCombat;
  final void Function({
    required int ichor,
    required int ore,
    required int sigils,
    required int plinthShards,
  }) onExtractionConfirmed;
  final VoidCallback onClose;

  const CatacombDelveScreen({
    super.key,
    required this.delveService,
    required this.brigadeSquad,
    this.relicService,
    this.skillTreeState,
    required this.onLaunchCombat,
    required this.onExtractionConfirmed,
    required this.onClose,
  });

  @override
  State<CatacombDelveScreen> createState() => _CatacombDelveScreenState();
}

class _CatacombDelveScreenState extends State<CatacombDelveScreen> {
  DelveService get _service => widget.delveService;
  bool _dismissedDelveGuide = false;
  final Random _lootRng = Random();

  RelicEntity? _rollVaultRelic({required bool usedKey}) {
    final service = widget.relicService;
    if (service == null) return null;
    final jewel = usedKey
        ? RelicJewelType.values[_lootRng.nextInt(RelicJewelType.values.length)]
        : null;
    return service.generateRelic(
      rarity: (usedKey || _service.currentFloor >= 2) ? RelicRarity.epic : RelicRarity.rare,
      chapter: _service.currentFloor >= 3 ? 2 : 1,
      stageDepth: 5 + _service.currentFloor,
      forcedSlot: _lootRng.nextBool() ? RelicSlot.totem : null,
      socketedJewel: jewel,
    );
  }

  List<UnitEntity> get _effectiveSquad => _service.resolveParty(widget.brigadeSquad);

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceUpdate);

    // If no run is active, initiate a fresh expedition
    if (!_service.isRunActive) {
      _service.startNewRun(_effectiveSquad);
    }
  }

  @override
  void dispose() {
    if (widget.brigadeSquad.any((u) => u.id.startsWith('coop_'))) {
      widget.brigadeSquad.removeWhere((u) => u.id.startsWith('coop_'));
    }
    _service.removeListener(_onServiceUpdate);
    super.dispose();
  }

  void _onServiceUpdate() {
    if (mounted) setState(() {});
  }

  List<UnitEntity> _getSquadWithCurrentHp() {
    return _effectiveSquad.map((unit) {
      final hp = _service.getUnitHp(unit);
      return unit.copyWith(currentHp: hp);
    }).toList();
  }

  void _handleRoomSelected(DelveRoom room) {
    if (!room.isAvailable && !room.isCleared) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This subterranean corridor is sealed. Clear preceding chambers first!'),
          backgroundColor: Color(0xFF37474F),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    if (room.isCleared) {
      if (room.type == DelveRoomType.catacombArchon) {
        _showExtractionRunestoneModal(room);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${room.title} has already been conquered.'),
          backgroundColor: const Color(0xFF263238),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }

    // Enter room & drain torchlight
    _service.enterRoom(room.id);

    // Open appropriate room dialog
    switch (room.type) {
      case DelveRoomType.skirmish:
      case DelveRoomType.wanderingElite:
      case DelveRoomType.catacombArchon:
        _showCombatPreparationModal(room);
        break;
      case DelveRoomType.restingShrine:
        _showRestingShrineModal(room);
        break;
      case DelveRoomType.vaultChest:
        _showVaultChestModal(room);
        break;
      case DelveRoomType.extractionStone:
        _showExtractionRunestoneModal(room);
        break;
    }
  }

  // --------------------------------------------------------------------------
  // ROOM MODALS
  // --------------------------------------------------------------------------

  void _showCombatPreparationModal(DelveRoom room) {
    final bool isElite = room.type == DelveRoomType.wanderingElite;
    final bool isBoss = room.type == DelveRoomType.catacombArchon;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1017),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(
              color: isBoss
                  ? const Color(0xFFD500F9)
                  : isElite
                      ? const Color(0xFFFF1744)
                      : const Color(0xFFFF7043),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Icon(room.icon, color: room.color, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.typeLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: room.color,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          room.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFECEFF1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                room.description,
                style: const TextStyle(fontSize: 13, color: Color(0xFF90A4AE)),
              ),
              if (room.eliteAffix != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: room.eliteAffix!.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: room.eliteAffix!.color.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      Icon(room.eliteAffix!.icon, color: room.eliteAffix!.color, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ELITE AFFIX: ${room.eliteAffix!.name.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: room.eliteAffix!.color,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              room.eliteAffix!.description,
                              style: const TextStyle(fontSize: 11, color: Color(0xFFCFD8DC)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              // Spoils preview
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF131B26),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSpoilPreviewItem('GOLD', '+${room.rewardIchor}', const Color(0xFFFFD54F)),
                    _buildSpoilPreviewItem('ORE', '+${room.rewardOre}', const Color(0xFF26A69A)),
                    _buildSpoilPreviewItem('SIGILS', '+${room.rewardSigils}', const Color(0xFFFF80AB)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF90A4AE),
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('RETREAT TO CORRIDOR'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: room.color,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.flash_on, size: 20),
                      label: const Text('ENGAGE FOE', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.onLaunchCombat(room, _getSquadWithCurrentHp());
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRestingShrineModal(DelveRoom room) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final squad = _effectiveSquad;
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0C1017),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border.all(color: const Color(0xFF69F0AE), width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.healing, color: Color(0xFF69F0AE), size: 28),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BLOOD SANCTUARY & RESTING SHRINE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF69F0AE),
                                letterSpacing: 1.2,
                              ),
                            ),
                            Text(
                              'Commune with the Basalt Altar',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'An ancient blood font wells up from the subterranean stone. Choose one boon before the magic dissipates:',
                    style: TextStyle(fontSize: 13, color: Color(0xFFB0BEC5)),
                  ),
                  const SizedBox(height: 16),
                  // Option 1: Mend Squad
                  _buildShrineOptionCard(
                    title: 'MEND SQUAD VITAE',
                    subtitle: 'Restore 35% Max HP to all living allies & revive fallen allies with 30% HP.',
                    icon: Icons.favorite,
                    accentColor: const Color(0xFF69F0AE),
                    onTap: () {
                      _service.restAtShrine(
                        healSquad: true,
                        stokeTorch: false,
                        takeBoon: false,
                        squad: squad,
                      );
                      _service.completeRoom(room.id);
                      Navigator.of(ctx).pop();
                      _showSnackBar('Squad Vitae restored by 35%!');
                    },
                  ),
                  const SizedBox(height: 10),
                  // Option 2: Kindle Torch
                  _buildShrineOptionCard(
                    title: 'STOKE THE TORCHLIGHT',
                    subtitle: 'Add +45 Torchlight to push back the lethal Stygian Gloom.',
                    icon: Icons.local_fire_department,
                    accentColor: const Color(0xFFFFD54F),
                    onTap: () {
                      _service.restAtShrine(
                        healSquad: false,
                        stokeTorch: true,
                        takeBoon: false,
                        squad: squad,
                      );
                      _service.completeRoom(room.id);
                      Navigator.of(ctx).pop();
                      _showSnackBar('Torchlight kindled (+45 Torchlight)!');
                    },
                  ),
                  const SizedBox(height: 10),
                  // Option 3: Blood Sacrifice for Boon
                  _buildShrineOptionCard(
                    title: 'BLOOD SACRIFICE FOR BOON',
                    subtitle: 'Sacrifice 20% Squad HP to receive a permanent Delve Boon.',
                    icon: Icons.auto_awesome,
                    accentColor: const Color(0xFFE040FB),
                    onTap: () {
                      final availableBoons = DelveBoon.pool
                          .where((b) => !_service.activeBoons.any((ab) => ab.id == b.id))
                          .toList();
                      final chosen = availableBoons.isNotEmpty
                          ? availableBoons[Random().nextInt(availableBoons.length)]
                          : DelveBoon.pool.first;

                      _service.restAtShrine(
                        healSquad: false,
                        stokeTorch: false,
                        takeBoon: true,
                        chosenBoon: chosen,
                        squad: squad,
                      );
                      _service.completeRoom(room.id);
                      Navigator.of(ctx).pop();
                      _showSnackBar('Sacrifice accepted! Acquired boon: ${chosen.name}');
                    },
                  ),
                  const SizedBox(height: 10),
                  // Option 4: Risky Shrine Reliquary Scavenge
                  _buildShrineOptionCard(
                    title: 'SCAVENGE SHRINE RELIQUARY',
                    subtitle: 'Spend 15 Torchlight to harvest +60 Gold & +25 Cursed Ore into your Loot Sack.',
                    icon: Icons.diamond_outlined,
                    accentColor: const Color(0xFF26A69A),
                    onTap: () {
                      _service.restAtShrine(
                        healSquad: false,
                        stokeTorch: false,
                        takeBoon: false,
                        scavengeSpoils: true,
                        squad: squad,
                      );
                      _service.completeRoom(room.id);
                      Navigator.of(ctx).pop();
                      _showSnackBar('Scavenged +60 Gold & +25 Cursed Ore (-15 Torchlight)!');
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showVaultChestModal(DelveRoom room) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1017),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: const Color(0xFFFFD54F), width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.inventory_2, color: Color(0xFFFFD54F), size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'VAULT OF ANTIQUITIES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFFD54F),
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          room.title,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'A heavy iron-reinforced sarcophagus sits before you. You can unlock it cleanly using a Crypt Key or attempt to pick/force the lock at the risk of springing a deadly needle trap.',
                style: TextStyle(fontSize: 13, color: Color(0xFFCFD8DC)),
              ),
              const SizedBox(height: 18),
              // Option 1: Use Crypt Key
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD54F),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.vpn_key, size: 20),
                label: Text(
                  'UNLOCK WITH CRYPT KEY (${_service.cryptKeys} REMAINING)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: _service.cryptKeys > 0
                    ? () {
                        final res = _service.openVault(useKey: true, squad: _effectiveSquad);
                        final vaultRelic = _rollVaultRelic(usedKey: true);
                        _service.completeRoom(room.id, foundRelic: vaultRelic);
                        Navigator.of(ctx).pop();
                        final relicNote = vaultRelic != null
                            ? '\n\nRelic Found: ${vaultRelic.displayName}${vaultRelic.socketedJewel != null ? " (Socketed: ${vaultRelic.socketedJewel!.displayName})" : ""}'
                            : '';
                        _showResultDialog('VAULT UNLOCKED', '${res['message']}$relicNote', isSuccess: true);
                      }
                    : null,
              ),
              const SizedBox(height: 10),
              // Option 2: Force Lock
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF7043),
                  side: const BorderSide(color: Color(0xFFFF7043)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.warning, size: 20),
                label: const Text('FORCE THE LOCK (70% SUCCESS / 30% TRAP)'),
                onPressed: () {
                  final res = _service.openVault(useKey: false, squad: _effectiveSquad);
                  final bool success = res['success'] as bool;
                  final vaultRelic = success ? _rollVaultRelic(usedKey: false) : null;
                  _service.completeRoom(room.id, foundRelic: vaultRelic);
                  Navigator.of(ctx).pop();
                  final relicNote = vaultRelic != null
                      ? '\n\nRelic Found: ${vaultRelic.displayName}'
                      : '';
                  _showResultDialog(
                    success ? 'LOCK FORCED' : 'TRAP TRIGGERED',
                    '${res['message']}$relicNote',
                    isSuccess: success,
                  );
                },
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('LEAVE UNTOUCHED', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showExtractionRunestoneModal(DelveRoom room) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final nextFloor = _service.currentFloor + 1;
        return Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF0C1017),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border.all(color: const Color(0xFF00E5FF), width: 1.8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.vpn_key, color: Color(0xFF00E5FF), size: 30),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STYGIAN EXTRACTION RUNESTONE',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF00E5FF),
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          'Threshold of the Deep',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'The runestone hums with ancient spatial teleportation sorcery. You stand at the boundary between safety and glory.',
                style: TextStyle(fontSize: 13, color: Color(0xFFB0BEC5)),
              ),
              const SizedBox(height: 16),
              // Current Loot Sack
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF131B26),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ACCUMULATED DELVE LOOT SACK:',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF80D8FF)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildSpoilPreviewItem('GOLD', '${_service.accumulatedIchor}', const Color(0xFFFFD54F)),
                        _buildSpoilPreviewItem('ORE', '${_service.accumulatedOre}', const Color(0xFF26A69A)),
                        _buildSpoilPreviewItem('SIGILS', '${_service.accumulatedSigils}', const Color(0xFFFF80AB)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Choice 1: Safe Extraction
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.shield, size: 20),
                label: const Text(
                  'EXTRACT TO CITADEL (100% LOOT BANKED)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _performSafeExtraction();
                },
              ),
              const SizedBox(height: 12),
              // Choice 2: Descend Deeper
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFF5252),
                  side: const BorderSide(color: Color(0xFFFF5252), width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.arrow_downward, size: 20),
                label: Text(
                  'DESCEND TO FLOOR $nextFloor (+45% SPOILS SCALE)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  _service.completeRoom(room.id);
                  _service.descendNextFloor();
                  Navigator.of(ctx).pop();
                  _showSnackBar('Descended to Floor $nextFloor! Beware of growing gloom.');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _performSafeExtraction() {
    final extractedRelics = List<RelicEntity>.from(_service.accumulatedRelics);
    for (final relic in extractedRelics) {
      widget.relicService?.addRelic(relic);
    }
    final spoils = _service.extractRun();
    widget.onExtractionConfirmed(
      ichor: spoils['ichor'] ?? 0,
      ore: spoils['ore'] ?? 0,
      sigils: spoils['sigils'] ?? 0,
      plinthShards: spoils['plinths'] ?? 0,
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF101822),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF00E5FF), size: 28),
              SizedBox(width: 10),
              Text('EXPEDITION EXTRACTED', style: TextStyle(color: Colors.white, fontSize: 18)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your squad emerged from the Stygian Catacombs intact! All spoils have been deposited into your Citadel vaults.',
                style: TextStyle(color: Color(0xFFCFD8DC), fontSize: 13),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C1017),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    _buildExtractSummaryRow('Gold', '+${spoils['ichor']}', const Color(0xFFFFD54F)),
                    _buildExtractSummaryRow('Cursed Ore', '+${spoils['ore']}', const Color(0xFF26A69A)),
                    _buildExtractSummaryRow('Bloodline Sigils', '+${spoils['sigils']}', const Color(0xFFFF80AB)),
                    if (extractedRelics.isNotEmpty)
                      _buildExtractSummaryRow('Vault Relics', '+${extractedRelics.length}', const Color(0xFFAB47BC)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                widget.onClose();
              },
              child: const Text('RETURN TO CITADEL', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showResultDialog(String title, String message, {required bool isSuccess}) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF101822),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isSuccess ? const Color(0xFFFFD54F) : const Color(0xFFFF5252)),
          ),
          title: Row(
            children: [
              Icon(isSuccess ? Icons.stars : Icons.dangerous, color: isSuccess ? const Color(0xFFFFD54F) : const Color(0xFFFF5252)),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 16)),
            ],
          ),
          content: Text(message, style: const TextStyle(color: Color(0xFFCFD8DC), fontSize: 13)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CONTINUE DELVE', style: TextStyle(color: Color(0xFF00E5FF))),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF1A2634),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // UI BUILD
  // --------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final floor = _service.currentFloorData;

    return Scaffold(
      backgroundColor: const Color(0xFF070A0F),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Atmospheric Radial Gradient
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.0, -0.2),
                  radius: 1.4,
                  colors: _service.isGloomActive
                      ? const [
                          Color(0xFF260A0D),
                          Color(0xFF120507),
                          Color(0xFF080203),
                        ]
                      : const [
                          Color(0xFF0F1B2B),
                          Color(0xFF0A0F17),
                          Color(0xFF06080C),
                        ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // 1. Top Header Bar
                GothicHeaderBar(
                  title: 'ASHEN TOWER',
                  categoryTag: '5-FLOOR BOSS CLIMB',
                  actions: [
                    // Best Clear & Extractions Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131B26),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFF80D8FF).withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.emoji_events, size: 13, color: Color(0xFF80D8FF)),
                          const SizedBox(width: 4),
                          Text(
                            'BEST FL ${_service.bestFloorCleared} • ${_service.totalExtractions} EXT',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB3E5FC),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Daily Reward Limits Pill (Tower & Delve)
                    Builder(
                      builder: (context) {
                        final limits = DailyRewardLimitsService();
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131B26),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: const Color(0xFF69F0AE).withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            'REWARDS T:${limits.towerRemaining}/${DailyRewardLimitsService.maxTowerRewardsPerDay} D:${limits.delveRemaining}/${DailyRewardLimitsService.maxDelveRewardsPerDay}',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF69F0AE),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 6),
                    // Crypt Keys Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131B26),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.vpn_key, size: 14, color: Color(0xFFFFD54F)),
                          const SizedBox(width: 4),
                          Text(
                            'KEYS: ${_service.cryptKeys}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFFFE082)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Delve Guide help button
                    IconButton(
                      tooltip: 'Delve Guide',
                      icon: const Icon(Icons.help_outline, color: Color(0xFF00E5FF), size: 19),
                      onPressed: _showDelveGuideDialog,
                    ),
                    // Close button
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                      onPressed: () {
                        if (_service.isRunActive) {
                          _showAbandonConfirmDialog();
                        } else {
                          widget.onClose();
                        }
                      },
                    ),
                  ],
                ),

                // 2. Torchlight & Gloom Status Ribbon
                _buildTorchlightRibbon(),

                // 2b. Compact Dismissible First-Run Delve Guide
                if (!_dismissedDelveGuide) _buildDelveGuideBanner(),

                // 3. Stygian Gloom Warning Banner (if active)
                if (_service.isGloomActive) _buildGloomAlertBanner(),

                // 4. Floor Title & Boons Row
                _buildFloorInfoRow(floor),

                // 5. Interactive Procedural Map Canvas
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, mapConstraints) {
                      if (mapConstraints.maxHeight >= 180) {
                        return floor != null
                            ? _buildDungeonMap(floor)
                            : const Center(child: CircularProgressIndicator());
                      }
                      return SingleChildScrollView(
                        child: SizedBox(
                          height: 220,
                          child: floor != null
                              ? _buildDungeonMap(floor)
                              : const Center(child: CircularProgressIndicator()),
                        ),
                      );
                    },
                  ),
                ),

                // 6. Persistent Squad Vitae Status Bar
                _buildSquadStatusTray(),

                // 7. Accumulated Loot Sack Summary Bar
                _buildLootSackBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTorchlightRibbon() {
    final torchVal = _service.torchlight;
    final Color torchColor = torchVal > 60
        ? const Color(0xFFFF9800)
        : torchVal > 30
            ? const Color(0xFFFFB74D)
            : const Color(0xFFFF5252);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFF0A0F16),
      child: Row(
        children: [
          Icon(Icons.local_fire_department, size: 16, color: torchColor),
          const SizedBox(width: 6),
          Text(
            'TORCHLIGHT: $torchVal%',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: torchColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: torchVal / 100.0,
                backgroundColor: const Color(0xFF1E2630),
                valueColor: AlwaysStoppedAnimation<Color>(torchColor),
                minHeight: 5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            torchVal > 30 ? 'ILLUMINATED' : 'STYGIAN GLOOM',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: torchVal > 30 ? const Color(0xFF90A4AE) : const Color(0xFFFF5252),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDelveGuideBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1A24),
        border: Border(
          bottom: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.28)),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.explore, size: 14, color: Color(0xFF00E5FF)),
          const SizedBox(width: 7),
          const Expanded(
            child: Text(
              'DELVE GUIDE: Clear connected rooms to lift Fog of War, check ? events, and use Runic Teleport Stones to bank Cursed Ore safely before wiping.',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFCFD8DC), height: 1.25),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: _showDelveGuideDialog,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.55)),
              ),
              child: const Text(
                'TIPS',
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF00E5FF)),
              ),
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: () => setState(() => _dismissedDelveGuide = true),
            borderRadius: BorderRadius.circular(4),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.close, size: 14, color: Colors.white54),
            ),
          ),
        ],
      ),
    );
  }

  void _showDelveGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0D121A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.3),
        ),
        title: const Row(
          children: [
            Icon(Icons.explore, color: Color(0xFF00E5FF), size: 20),
            SizedBox(width: 8),
            Text(
              'CATACOMB DELVE FIELD GUIDE',
              style: TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DelveTipRow(
                icon: Icons.visibility,
                color: Color(0xFF80DEEA),
                title: 'Fog of War & Branching Paths',
                body: 'Only chambers connected to cleared rooms are revealed. Side branches hold higher risk and bonus caches.',
              ),
              SizedBox(height: 10),
              _DelveTipRow(
                icon: Icons.help_outline,
                color: Color(0xFFFFD54F),
                title: 'Hidden ? Chambers',
                body: 'Unexplored ? rooms can reveal Resting Shrines, Cursed Reliquaries, Ambush Caches, or Smoldering Camps.',
              ),
              SizedBox(height: 10),
              _DelveTipRow(
                icon: Icons.logout,
                color: Color(0xFF69F0AE),
                title: 'Runic Teleport Stone (Safe Extraction)',
                body: 'Your Loot Sack (especially dungeon-exclusive Cursed Ore for Tier II+ Forge sets) is only banked when you Extract. Wiping loses unbanked haul!',
              ),
              SizedBox(height: 10),
              _DelveTipRow(
                icon: Icons.local_fire_department,
                color: Color(0xFFFF7043),
                title: 'Torchlight & Stygian Gloom',
                body: 'Each room drains Torchlight. Below 30%, Stygian Gloom empowers enemy Crits (+25%) while boosting Gold & Ore drops.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('UNDERSTOOD', style: TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGloomAlertBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      color: const Color(0xFFB71C1C),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.warning, size: 14, color: Colors.white),
          SizedBox(width: 6),
          Text(
            'STYGIAN GLOOM: Enemies have +25% Crit • Gold & Ore drops increased!',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildFloorInfoRow(DelveFloor? floor) {
    if (floor == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  floor.title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00E5FF),
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: floor.floorNumber % 5 == 0
                            ? const Color(0xFFB3261E).withValues(alpha: 0.25)
                            : const Color(0xFF131B26),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: floor.floorNumber % 5 == 0
                              ? const Color(0xFFFF5252)
                              : const Color(0xFF00E5FF).withValues(alpha: 0.45),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        floor.floorNumber % 5 == 0
                            ? 'TOWER BOSS FLOOR • +QUICKSILVER & SIGIL'
                            : 'TOWER FL. ${floor.floorNumber} • NEXT BOSS: FL. ${((floor.floorNumber - 1) ~/ 5 + 1) * 5}',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          color: floor.floorNumber % 5 == 0 ? const Color(0xFFFF8A80) : const Color(0xFF80D8FF),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  floor.subtitle,
                  style: const TextStyle(fontSize: 10, color: Color(0xFF78909C)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (_service.activeBoons.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(
              children: _service.activeBoons.map((boon) {
                return Tooltip(
                  message: '${boon.name}: ${boon.description}',
                  child: Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: boon.color.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: boon.color, width: 1.0),
                    ),
                    child: Icon(boon.icon, size: 14, color: boon.color),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDungeonMap(DelveFloor floor) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(floor.columns.length, (colIdx) {
              final colRoomIds = floor.columns[colIdx];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: colRoomIds.map((roomId) {
                    final room = floor.rooms[roomId]!;
                    return _buildRoomNodeCard(room);
                  }).toList(),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildRoomNodeCard(DelveRoom room) {
    final bool isAvailable = room.isAvailable;
    final bool isCleared = room.isCleared;
    final bool isHiddenFog = !isCleared &&
        room.type != DelveRoomType.catacombArchon &&
        room.type != DelveRoomType.extractionStone;

    final Color borderColor = isCleared
        ? Colors.white24
        : isAvailable
            ? (isHiddenFog ? const Color(0xFF80D8FF) : room.color)
            : const Color(0xFF263238);

    final Color bgColor = isCleared
        ? const Color(0xFF0A0E14)
        : isAvailable
            ? const Color(0xFF131C28)
            : const Color(0xFF070A0E);

    return Opacity(
      opacity: (!isCleared && !isAvailable) ? 0.30 : 1.0,
      child: InkWell(
      onTap: () => _handleRoomSelected(room),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 140,
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: isAvailable ? 1.8 : 1.0),
          boxShadow: isAvailable
              ? [
                  BoxShadow(
                    color: (isHiddenFog ? const Color(0xFF80D8FF) : room.color).withValues(alpha: 0.25),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isCleared
                      ? Icons.check_circle
                      : (isHiddenFog ? Icons.help_outline : room.icon),
                  size: 18,
                  color: isCleared ? const Color(0xFF69F0AE) : borderColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isHiddenFog ? 'UNKNOWN (?)' : room.typeLabel,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: isCleared ? const Color(0xFF90A4AE) : borderColor,
                      letterSpacing: 0.8,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isHiddenFog ? 'Unexplored Chamber' : room.title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isCleared ? const Color(0xFF78909C) : Colors.white,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (room.eliteAffix != null && !isCleared && !isHiddenFog) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: room.eliteAffix!.color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  room.eliteAffix!.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: room.eliteAffix!.color,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    isHiddenFog ? '??? Spoils' : '+${room.rewardIchor} Gold',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9, color: isHiddenFog ? Colors.white38 : const Color(0xFFFFD54F)),
                  ),
                ),
                if (room.rewardSigils > 0 && !isHiddenFog) ...[
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '+${room.rewardSigils} Sigil',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9, color: Color(0xFFFF80AB)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _showCoopPartyDialog() async {
    final registry = CoopSculptorRegistryService();
    final myCode = await registry.getMyFriendCode();
    if (!mounted) return;
    final codeController = TextEditingController();
    String? statusMsg;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF12151E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFD4AF37), width: 1.4),
          ),
          title: const Row(
            children: [
              Icon(Icons.group_add, color: Color(0xFFFFD54F), size: 22),
              SizedBox(width: 8),
              Text(
                'ASYNC CO-OP PARTY (1 SCULPTOR / PLAYER)',
                style: TextStyle(color: Color(0xFFFFD54F), fontSize: 13, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1D29),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('YOUR FRIEND CODE:', style: TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.bold)),
                            SelectableText(
                              myCode,
                              style: const TextStyle(color: Color(0xFF69F0AE), fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: busy || widget.brigadeSquad.isEmpty
                                ? null
                                : () async {
                                    setDialogState(() {
                                      busy = true;
                                      statusMsg = null;
                                    });
                                    final profile = await registry.publishMySculptor(
                                      sculptor: widget.brigadeSquad.first,
                                      skillTree: widget.skillTreeState,
                                      relicService: widget.relicService,
                                    );
                                    setDialogState(() {
                                      busy = false;
                                      statusMsg = 'Published ${profile.classDisplayName} (Lv.${profile.level}) to $myCode!';
                                    });
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1B5E20),
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.cloud_upload, size: 16),
                            label: const Text('PUBLISH MY SCULPTOR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeController,
                          textCapitalization: TextCapitalization.characters,
                          style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'Enter 6-char Friend Code',
                            hintStyle: const TextStyle(color: Colors.white38, fontSize: 11),
                            filled: true,
                            fillColor: const Color(0xFF0C0E14),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.white24)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final raw = codeController.text.trim().toUpperCase();
                                if (raw.isEmpty) return;
                                setDialogState(() {
                                  busy = true;
                                  statusMsg = null;
                                });
                                final found = await registry.fetchByFriendCode(raw);
                                if (found == null) {
                                  setDialogState(() {
                                    busy = false;
                                    statusMsg = 'No published Sculptor found for code "$raw".';
                                  });
                                  return;
                                }
                                final err = _service.addCoopSculptor(
                                  found,
                                  widget.brigadeSquad,
                                  myFriendCode: myCode,
                                );
                                setDialogState(() {
                                  busy = false;
                                  statusMsg = err ?? 'Invited ${found.ownerName} (${found.classDisplayName} Lv.${found.level})!';
                                  if (err == null) codeController.clear();
                                });
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('INVITE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                      ),
                    ],
                  ),
                  if (statusMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(statusMsg!, style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'INVITED ALLIES (${_service.invitedCoopSculptors.length}/2):',
                    style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  if (_service.invitedCoopSculptors.isEmpty)
                    const Text(
                      'None yet. Invite up to 2 friends by Friend Code—each player brings 1 Sculptor.\nTest Codes: WARD01 (Warden), ALCH02 (Alchemist), BERS03 (Berserker)',
                      style: TextStyle(color: Colors.white54, fontSize: 10.5),
                    )
                  else
                    ..._service.invitedCoopSculptors.map(
                      (p) => Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF181C28),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p.ownerName} [${p.friendCode}]',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    'Lv.${p.level} ${p.classDisplayName} • ${p.maxHp} HP • ${p.attack} ATK • ${p.defense} DEF',
                                    style: const TextStyle(color: Color(0xFF80D8FF), fontSize: 9.5),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: Color(0xFFFF8A80), size: 16),
                              onPressed: () {
                                _service.removeCoopSculptor(p.friendCode, widget.brigadeSquad);
                                setDialogState(() {});
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: const Text('DONE', style: TextStyle(color: Color(0xFFFFD54F), fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
    codeController.dispose();
  }

  Widget _buildSquadStatusTray() {
    final squad = _effectiveSquad;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFF0B1017),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'EXPEDITION SQUAD VITAE (PERSISTENT ATTRITION):',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF78909C)),
                ),
              ),
              GestureDetector(
                onTap: _showCoopPartyDialog,
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _service.invitedCoopSculptors.isNotEmpty
                        ? const Color(0xFF1B5E20).withValues(alpha: 0.45)
                        : const Color(0xFF1A202C),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: _service.invitedCoopSculptors.isNotEmpty
                          ? const Color(0xFF69F0AE)
                          : const Color(0xFFD4AF37).withValues(alpha: 0.6),
                    ),
                  ),
                  child: Text(
                    _service.invitedCoopSculptors.isNotEmpty
                        ? 'CO-OP (${1 + _service.invitedCoopSculptors.length}/3)'
                        : 'FRIEND CODE',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: _service.invitedCoopSculptors.isNotEmpty ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => _service.setConclaveParty(!_service.isConclaveParty, widget.brigadeSquad),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _service.isConclaveParty
                        ? const Color(0xFFFF6D00).withValues(alpha: 0.22)
                        : const Color(0xFF1A202C),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: _service.isConclaveParty
                          ? const Color(0xFFFFAB40)
                          : Colors.white24,
                    ),
                  ),
                  child: Text(
                    _service.isConclaveParty ? 'CONCLAVE: 3 SCULPTORS' : 'PARTY: RETINUE',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      color: _service.isConclaveParty ? const Color(0xFFFFD54F) : Colors.white70,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: squad.map((unit) {
              final currentHp = _service.getUnitHp(unit);
              final maxHp = unit.maxHp;
              final double ratio = maxHp > 0 ? (currentHp / maxHp).clamp(0.0, 1.0) : 0.0;
              final bool isDead = currentHp <= 0;

              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isDead ? const Color(0xFF1E0B0E) : const Color(0xFF121922),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isDead ? const Color(0xFFFF5252).withValues(alpha: 0.5) : Colors.white12,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isDead ? Icons.dangerous : Icons.shield,
                            size: 11,
                            color: isDead ? const Color(0xFFFF5252) : const Color(0xFF80D8FF),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              unit.name,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: isDead ? const Color(0xFFFF5252) : Colors.white70,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: ratio,
                          backgroundColor: Colors.white12,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            ratio > 0.5
                                ? const Color(0xFF69F0AE)
                                : ratio > 0.2
                                    ? const Color(0xFFFFD54F)
                                    : const Color(0xFFFF5252),
                          ),
                          minHeight: 4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isDead ? 'FALLEN' : '$currentHp/$maxHp',
                        style: TextStyle(
                          fontSize: 8,
                          color: isDead ? const Color(0xFFFF5252) : const Color(0xFF90A4AE),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildLootSackBar() {
    final clearedBossRoom = _service.currentFloorData?.rooms.values
        .where((r) => r.type == DelveRoomType.catacombArchon && r.isCleared)
        .firstOrNull;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF070B10),
        border: Border(top: BorderSide(color: Colors.white12, width: 1.0)),
      ),
      child: Row(
        children: [
          // Loot Sack summary
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'UNBANKED LOOT BAG (50% LOST ON WIPE)',
                  style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.bold, color: Color(0xFFFFB74D), letterSpacing: 0.5),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    _buildLootPill(Icons.monetization_on, '${_service.accumulatedIchor}', const Color(0xFFFFD54F)),
                    const SizedBox(width: 8),
                    _buildLootPill(Icons.diamond_outlined, '${_service.accumulatedOre}', const Color(0xFF26A69A)),
                    const SizedBox(width: 8),
                    _buildLootPill(Icons.military_tech, '${_service.accumulatedSigils}', const Color(0xFFFF80AB)),
                    if (_service.accumulatedRelics.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _buildLootPill(Icons.shield, '${_service.accumulatedRelics.length} Relic', const Color(0xFF80D8FF)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (clearedBossRoom != null) ...[
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFFFD54F),
                side: const BorderSide(color: Color(0xFFFFD54F), width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              icon: const Icon(Icons.arrow_downward, size: 14),
              label: Text('DESCEND F${_service.currentFloor + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              onPressed: () => _showExtractionRunestoneModal(clearedBossRoom),
            ),
            const SizedBox(width: 8),
          ],
          // Quick Extract Button
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            icon: const Icon(Icons.vpn_key, size: 14),
            label: const Text('EXTRACT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            onPressed: () => _performSafeExtraction(),
          ),
        ],
      ),
    );
  }

  Widget _buildLootPill(IconData icon, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildSpoilPreviewItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF78909C))),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Widget _buildShrineOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF131B26),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accentColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accentColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accentColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: Color(0xFF90A4AE)),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: accentColor, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildExtractSummaryRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF90A4AE))),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  void _showAbandonConfirmDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF101822),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFFF5252)),
          ),
          title: const Text('ABANDON EXPEDITION?', style: TextStyle(color: Colors.white, fontSize: 16)),
          content: const Text(
            'Fleeing the catacombs now without activating an Extraction Runestone will result in a 50% consolation wipe salvage. Are you certain?',
            style: TextStyle(color: Color(0xFFCFD8DC), fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('STAY IN CATACOMBS', style: TextStyle(color: Color(0xFF00E5FF))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF5252),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final consolation = _service.wipeRun();
                widget.onExtractionConfirmed(
                  ichor: consolation['ichor'] ?? 0,
                  ore: consolation['ore'] ?? 0,
                  sigils: consolation['sigils'] ?? 0,
                  plinthShards: consolation['plinths'] ?? 0,
                );
                Navigator.of(ctx).pop();
                widget.onClose();
              },
              child: const Text('FLEE (50% SALVAGE)'),
            ),
          ],
        );
      },
    );
  }
}

class _DelveTipRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _DelveTipRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

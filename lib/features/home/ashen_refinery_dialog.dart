import 'package:flutter/material.dart';
import '../../core/audio/global_audio_service.dart';
import '../../shared/models/unit_entity.dart';
import 'ashen_refinery_service.dart';

class AshenRefineryDialog extends StatefulWidget {
  final AshenRefineryService refineryService;
  final List<UnitEntity> reserveUnits;
  final void Function(RefineryClaimResult claimed) onClaimed;

  const AshenRefineryDialog({
    super.key,
    required this.refineryService,
    required this.reserveUnits,
    required this.onClaimed,
  });

  static Future<void> show(
    BuildContext context, {
    required AshenRefineryService refineryService,
    required List<UnitEntity> reserveUnits,
    required void Function(RefineryClaimResult claimed) onClaimed,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => AshenRefineryDialog(
        refineryService: refineryService,
        reserveUnits: reserveUnits,
        onClaimed: onClaimed,
      ),
    );
  }

  @override
  State<AshenRefineryDialog> createState() => _AshenRefineryDialogState();
}

class _AshenRefineryDialogState extends State<AshenRefineryDialog> {
  @override
  void initState() {
    super.initState();
    widget.refineryService.pruneMissingWorkers(widget.reserveUnits);
    widget.refineryService.addListener(_onUpdate);
  }

  @override
  void dispose() {
    widget.refineryService.removeListener(_onUpdate);
    super.dispose();
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _pickWorkerForVein(RefineryVeinType vein, String title) async {
    final chosen = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14131D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFD4AF37), width: 1.2),
        ),
        title: Text(
          'ASSIGN WORKER: $title',
          style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 13, fontWeight: FontWeight.w900),
        ),
        content: SizedBox(
          width: 340,
          child: widget.reserveUnits.isEmpty
              ? const Text(
                  'No undeployed Reserve units available. Summon companions at the Summoning Altar to station them here!',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.close, color: Colors.white54, size: 18),
                      title: const Text('Unassign Station', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      onTap: () => Navigator.of(ctx).pop(''),
                    ),
                    ...widget.reserveUnits.map((u) {
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundImage: AssetImage(u.effectiveAvatarAsset),
                        ),
                        title: Text(
                          '${u.name} (★${u.generation})',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Output Multiplier: ${u.generation}x',
                          style: const TextStyle(color: Color(0xFF80CBC4), fontSize: 10),
                        ),
                        onTap: () => Navigator.of(ctx).pop(u.id),
                      );
                    }),
                  ],
                ),
        ),
      ),
    );
    if (chosen == null) return;
    widget.refineryService.assignWorker(vein, chosen.isEmpty ? null : chosen);
  }

  @override
  Widget build(BuildContext context) {
    final accrued = widget.refineryService.previewAccrued(widget.reserveUnits);
    final veins = [
      (
        type: RefineryVeinType.goldSmeltery,
        title: 'ASHEN GOLD SMELTERY',
        yieldText: '+35×Gen Gold / hr (Accrued: ${accrued.gold} G)',
        color: const Color(0xFFFFD54F),
        icon: Icons.monetization_on,
      ),
      (
        type: RefineryVeinType.cursedOreQuarry,
        title: 'CURSED ORE QUARRY',
        yieldText: '+9×Gen Ore / hr (Accrued: ${accrued.ore} O)',
        color: const Color(0xFF80CBC4),
        icon: Icons.diamond_outlined,
      ),
      (
        type: RefineryVeinType.catalystCondenser,
        title: 'CATALYST CONDENSER',
        yieldText:
            'Brim-Slag / Solar-Iron / Quicksilver (Accrued: ${accrued.brimSlag + accrued.solarIron + accrued.quicksilver})',
        color: const Color(0xFFFF7043),
        icon: Icons.science,
      ),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1725), Color(0xFF0E0D14)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.65), width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 24)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.factory_outlined, color: Color(0xFFFFD54F), size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SANCTUARY ASHEN REFINERY',
                        style: TextStyle(color: Color(0xFFFFD54F), fontSize: 13.5, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                      ),
                      Text(
                        'Station undeployed Reserve units to passively harvest resources (8h cap).',
                        style: TextStyle(color: Colors.white60, fontSize: 10),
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
            ...veins.map((v) {
              final workerId = widget.refineryService.stationedUnitIdFor(v.type);
              final worker = workerId == null
                  ? null
                  : widget.reserveUnits.where((u) => u.id == workerId).firstOrNull;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [v.color.withValues(alpha: 0.12), const Color(0xFF14131C)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: v.color.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    Icon(v.icon, color: v.color, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v.title, style: TextStyle(color: v.color, fontSize: 11, fontWeight: FontWeight.w900)),
                          Text(v.yieldText, style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
                          const SizedBox(height: 2),
                          Text(
                            worker != null ? 'Worker: ${worker.name} (★${worker.generation})' : 'Worker: Unassigned',
                            style: TextStyle(
                              color: worker != null ? const Color(0xFF69F0AE) : Colors.white38,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _pickWorkerForVein(v.type, v.title),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: v.color,
                        side: BorderSide(color: v.color.withValues(alpha: 0.65)),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      child: Text(worker != null ? 'CHANGE' : 'ASSIGN', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: accrued.isEmpty
                  ? null
                  : () {
                      final claimed = widget.refineryService.claimAll(widget.reserveUnits);
                      if (!claimed.isEmpty) {
                        GlobalAudioService().playSfx('sfx_forge.wav', volumeMultiplier: 0.6);
                        widget.onClaimed(claimed);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Refinery Claimed: +${claimed.gold} Gold • +${claimed.ore} Ore'
                              '${(claimed.brimSlag + claimed.solarIron + claimed.quicksilver) > 0 ? " • +${claimed.brimSlag + claimed.solarIron + claimed.quicksilver} Catalyst(s)" : ""}',
                            ),
                            backgroundColor: const Color(0xFF1B5E20),
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.inventory_2, size: 18),
              label: Text(
                accrued.isEmpty ? 'NO RESOURCES ACCRUED YET' : 'CLAIM ALL HARVESTED RESOURCES',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

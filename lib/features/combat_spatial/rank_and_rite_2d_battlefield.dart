import 'dart:math';
import 'package:flutter/material.dart';
import 'models/spatial_combat_models.dart';
import 'spatial_combat_engine.dart';

/// Rank & Rite 2D Tactical Battlefield Board
/// Provides an authentic open-ground dark fantasy tactical presentation:
/// - Replaces artificial square box borders with tactile perspective ground plinths
/// - Field-of-vision visual depth: Frontline plinths are prominent, tapering subtly towards Backline
/// - Soft battlefield terrain footprint with clean column alignments
/// - Fully fixed header alignments eliminating right-edge / backline truncation
class RankAndRite2DBattlefield extends StatelessWidget {
  final SpatialCombatEngine engine;
  final String? selectedUnitId;
  final String? selectedEnemyUnitId;
  final String? draggedUnitId;
  final String? selectedCardId;
  final String? draggedUltimateUnitId;
  final String? selectedUltimateUnitId;
  final Set<String>? secondaryTargetEnemyIds;
  final int? hoveredTileCol;
  final int? hoveredTileRow;
  final bool? isHoveredPlayerSide;
  final double tileWidth;
  final double tileHeight;
  final Function(String unitId) onSelectPlayerUnit;
  final Function(String enemyId) onSelectEnemyUnit;
  final Function(String unitId, int col, int row) onMovePlayerUnit;
  final Function(String cardId, {CombatUnitState? targetUnit, int? targetCol, int? targetRow}) onCastCard;
  final Function(String ultUnitId, {CombatUnitState? targetUnit, int? targetCol, int? targetRow}) onCastUltimate;
  final Function(int col, int row, bool isPlayer) onTileHover;
  final VoidCallback onClearHover;
  final Function(CombatUnitState unit)? onLongPressUnit;
  final Function(String unitId)? onDragStartUnit;
  final VoidCallback? onDragEndUnit;
  final Widget Function(CombatUnitState unit, {required double tileWidth, required double tileHeight, required double colGap, bool isSelected}) buildUnitMiniature;
  final Set<String> visualAliveOverrideIds;
  final double dashPhase;
  final Widget Function(Offset Function(CombatUnitState unit) resolveUnitCenter2D)? buildVfxOverlay;

  const RankAndRite2DBattlefield({
    super.key,
    required this.engine,
    required this.selectedUnitId,
    required this.selectedEnemyUnitId,
    required this.draggedUnitId,
    required this.selectedCardId,
    required this.draggedUltimateUnitId,
    required this.selectedUltimateUnitId,
    this.secondaryTargetEnemyIds,
    required this.hoveredTileCol,
    required this.hoveredTileRow,
    required this.isHoveredPlayerSide,
    required this.tileWidth,
    required this.tileHeight,
    required this.onSelectPlayerUnit,
    required this.onSelectEnemyUnit,
    required this.onMovePlayerUnit,
    required this.onCastCard,
    required this.onCastUltimate,
    required this.onTileHover,
    required this.onClearHover,
    this.onLongPressUnit,
    this.onDragStartUnit,
    this.onDragEndUnit,
    required this.buildUnitMiniature,
    this.visualAliveOverrideIds = const {},
    this.dashPhase = 0.0,
    this.buildVfxOverlay,
  });

  Offset _resolveUnitCenter2D(CombatUnitState unit, double clashWidth) {
    // Standing models are ~1.62 * tileHeight tall anchored at bottom: 6,
    // so the unit's torso / spell-origin center sits at -0.28 * tileHeight above tile midpoint.
    final double torsoLiftY = -tileHeight * 0.28;
    if (unit.occupiedNodes.isEmpty) {
      final double fallbackX = unit.isPlayer
          ? (tileWidth * 1.5)
          : ((3 * tileWidth) + clashWidth + tileWidth * 1.5);
      final double fallbackY = (tileHeight * 1.5) + torsoLiftY;
      return Offset(fallbackX, fallbackY);
    }
    double sumX = 0.0;
    double sumY = 0.0;
    for (final node in unit.occupiedNodes) {
      final double y = node.column * tileHeight + (tileHeight * 0.5);
      final double x = unit.isPlayer
          ? ((2 - node.row).clamp(0, 2) * tileWidth + (tileWidth * 0.5))
          : ((3 * tileWidth) + clashWidth + (node.row.clamp(0, 2) * tileWidth) + (tileWidth * 0.5));
      sumX += x;
      sumY += y;
    }
    return Offset(
      sumX / unit.occupiedNodes.length,
      (sumY / unit.occupiedNodes.length) + torsoLiftY,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double clashWidth = (tileWidth * 0.38).clamp(32.0, 68.0);
    final double boardWidth = (6 * tileWidth) + clashWidth;
    final double boardHeight = 3 * tileHeight;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: SizedBox(
        width: boardWidth,
        height: boardHeight,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Left: Player Squad (Backline Row 2 -> Midline Row 1 -> Frontline Row 0)
              _buildSquadTerritory(isPlayer: true, rankOrder: const [2, 1, 0]),

              // Center: Intimate clash spacing (armies face off in close tactical confrontation)
              SizedBox(width: clashWidth),

              // Right: Enemy Squad (Frontline Row 0 -> Midline Row 1 -> Backline Row 2)
              _buildSquadTerritory(isPlayer: false, rankOrder: const [0, 1, 2]),
            ],
          ),

          // Tactical Intent Vectors Overlay (Visualizes enemy intent targets & inspected battle lines)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _Tactical2DIntentVectorPainter(
                  engine: engine,
                  engineTick: engine.currentTick,
                  tileWidth: tileWidth,
                  tileHeight: tileHeight,
                  clashWidth: clashWidth,
                  selectedEnemyUnitId: selectedEnemyUnitId,
                  selectedUnitId: selectedUnitId,
                  draggedUnitId: draggedUnitId,
                  hoveredTileCol: hoveredTileCol,
                  hoveredTileRow: hoveredTileRow,
                  isHoveredPlayerSide: isHoveredPlayerSide,
                  dashPhase: dashPhase,
                ),
              ),
            ),
          ),

          if (buildVfxOverlay != null)
            Positioned.fill(
              child: IgnorePointer(
                child: buildVfxOverlay!((unit) => _resolveUnitCenter2D(unit, clashWidth)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSquadTerritory({required bool isPlayer, required List<int> rankOrder}) {
    // Slight rank-to-rank horizontal overlap so formations look tight and compact and cohesive
    final double overlapStep = (tileWidth * 0.16).clamp(8.0, 24.0);
    final units = isPlayer ? engine.playerUnits : engine.enemyUnits;
    final multiUnits = units.where((u) => (u.isAlive || visualAliveOverrideIds.contains(u.id)) && (u.occupiedNodes.length > 1 || u.footprint != UnitFootprint.single1x1)).toList();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: rankOrder.map((row) {
            // Clean 2D Lane Alignment (Straight horizontal lanes, no fake diagonal offsets)
            const double rankDepthOffsetY = 0.0;
            const double rankDepthOffsetX = 0.0;

            return Transform.translate(
              offset: Offset(rankDepthOffsetX, rankDepthOffsetY),
              child: SizedBox(
                width: tileWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (col) {
                    return _build2DGridTile(col: col, row: row, isPlayer: isPlayer);
                  }),
                ),
              ),
            );
          }).toList(),
        ),

        // Multi-Node Behemoth / Colossus Boss Layer (Gorgoroth, World Titans)
        // Renders ONE single commanding Boss Miniature positioned centrally over its multi-node footprint
        // with a unified grand Colossus territorial base and single overhead badge!
        ...multiUnits.map((multiUnit) {
          double minX = double.infinity;
          double maxX = -double.infinity;
          double minY = double.infinity;
          double maxY = -double.infinity;

          for (final node in multiUnit.occupiedNodes) {
            final int rankIdx = rankOrder.indexOf(node.row);
            if (rankIdx == -1) continue;
            final double colLeft = rankIdx * tileWidth - (overlapStep * rankIdx);
            final double colRight = colLeft + tileWidth;
            final double rankDepthOffsetY = node.row == 0 ? 0.0 : (node.row == 1 ? -14.0 : -28.0);
            final double tileTop = node.column * tileHeight + rankDepthOffsetY;
            final double tileBottom = tileTop + tileHeight;

            if (colLeft < minX) minX = colLeft;
            if (colRight > maxX) maxX = colRight;
            if (tileTop < minY) minY = tileTop;
            if (tileBottom > maxY) maxY = tileBottom;
          }

          if (minX == double.infinity) return const SizedBox.shrink();

          final double centerX = (minX + maxX) / 2;
          final double centerY = (minY + maxY) / 2;
          final bool isWorldTitan = multiUnit.footprint == UnitFootprint.worldTitan3x2;
          final bool isQuadColossus = multiUnit.footprint == UnitFootprint.quadColossus2x2;
          final double bossSpanWidth = tileWidth * (isWorldTitan ? 3.15 : (isQuadColossus ? 2.35 : 1.8));
          final double bossSpanHeight = tileHeight * (isWorldTitan ? 3.75 : 3.1);

          // Natural Ground Baseline for the multi-node footprint:
          // World Titan spans all 3 columns x 2 rows (6 tiles) across the enemy side.
          final double groundBaselineY = centerY + (tileHeight * (isWorldTitan ? 0.56 : 0.42));
          final double bossTop = groundBaselineY - bossSpanHeight + (isWorldTitan ? 18 : 10);
          final double bossLeft = centerX - (bossSpanWidth / 2);

          final bool isSelected = isPlayer ? (selectedUnitId == multiUnit.id) : (selectedEnemyUnitId == multiUnit.id);
          final bool isSecondaryCleave = !isPlayer && (secondaryTargetEnemyIds?.contains(multiUnit.id) ?? false);
          final bool isBossStaggered = multiUnit.isStaggered;
          final bool isBossEnraged = !isBossStaggered && multiUnit.maxHp > 0 && multiUnit.hp <= (multiUnit.maxHp * 0.50);
          final anchorNode = multiUnit.occupiedNodes.isNotEmpty ? multiUnit.occupiedNodes.first : const GridNode(column: 1, row: 0);

          return Positioned(
            left: bossLeft,
            top: bossTop,
            width: bossSpanWidth,
            height: bossSpanHeight,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                // 1. Unified Boss Underglow (Stagger Core Exposed Gold / Phase 2 Enraged Crimson / Standard Molten Magma)
                Positioned(
                  bottom: 4,
                  child: IgnorePointer(
                    child: Container(
                      width: bossSpanWidth * 0.88,
                      height: tileHeight * 0.44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.elliptical(bossSpanWidth * 0.44, tileHeight * 0.22)),
                        border: isBossStaggered
                            ? Border.all(color: const Color(0xFFFFD600), width: 1.8)
                            : (isBossEnraged ? Border.all(color: const Color(0x88FF3D00), width: 1.2) : null),
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.1),
                          radius: 0.85,
                          colors: isBossStaggered
                              ? [
                                  const Color(0x88FFD600),
                                  const Color(0x44FFAB00),
                                  Colors.transparent,
                                ]
                              : (isSelected
                                  ? [
                                      const Color(0x77FF1744),
                                      const Color(0x33FF5252),
                                      Colors.transparent,
                                    ]
                                  : (isSecondaryCleave
                                      ? [
                                          const Color(0x66FF9100),
                                          const Color(0x28FFB74D),
                                          Colors.transparent,
                                        ]
                                      : (isBossEnraged
                                          ? [
                                              const Color(0x77FF3D00),
                                              const Color(0x33D50000),
                                              Colors.transparent,
                                            ]
                                          : [
                                              const Color(0x55E65100),
                                              const Color(0x22BF360C),
                                              Colors.transparent,
                                            ]))),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.70),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                          if (isBossStaggered)
                            const BoxShadow(
                              color: Color(0x99FFD600),
                              blurRadius: 18,
                              spreadRadius: 3,
                            )
                          else if (isSelected)
                            const BoxShadow(
                              color: Color(0x88FF1744),
                              blurRadius: 16,
                              spreadRadius: 2,
                            )
                          else if (isSecondaryCleave)
                            const BoxShadow(
                              color: Color(0x77FF9100),
                              blurRadius: 14,
                              spreadRadius: 2,
                            )
                          else if (isBossEnraged)
                            const BoxShadow(
                              color: Color(0x77FF3D00),
                              blurRadius: 15,
                              spreadRadius: 2,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 2. DragTarget & Single Boss Miniature (Grounded firmly at bottomCenter)
                Positioned(
                  bottom: 0,
                  child: DragTarget<String>(
                    onWillAcceptWithDetails: (details) {
                      onTileHover(anchorNode.column, anchorNode.row, isPlayer);
                      return true;
                    },
                    onLeave: (_) => onClearHover(),
                    onAcceptWithDetails: (details) {
                      final data = details.data;
                      if (data.startsWith('card:')) {
                        final cardId = data.replaceFirst('card:', '');
                        onCastCard(cardId, targetUnit: multiUnit, targetCol: anchorNode.column, targetRow: anchorNode.row);
                      } else if (data.startsWith('ultimate:')) {
                        final ultId = data.replaceFirst('ultimate:', '');
                        onCastUltimate(ultId, targetUnit: multiUnit, targetCol: anchorNode.column, targetRow: anchorNode.row);
                      }
                      onClearHover();
                    },
                    builder: (context, candidateData, rejectedData) {
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (isPlayer) {
                            onSelectPlayerUnit(multiUnit.id);
                          } else {
                            onSelectEnemyUnit(multiUnit.id);
                          }
                        },
                        onDoubleTap: () => onLongPressUnit?.call(multiUnit),
                        onLongPress: () => onLongPressUnit?.call(multiUnit),
                        child: buildUnitMiniature(
                          multiUnit,
                          tileWidth: tileWidth,
                          tileHeight: tileHeight,
                          colGap: 0,
                          isSelected: isSelected || candidateData.isNotEmpty,
                        ),
                      );
                    },
                  ),
                ),

                // 3. Single Overhead Target / Cleave Badge (Positioned once at the top of the giant boss)
                if (isSelected || isSecondaryCleave)
                  Positioned(
                    top: -18,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFFB71C1C) : const Color(0xFFE65100),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isSelected ? const Color(0xFFFF5252) : const Color(0xFFFFB74D),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isSelected ? const Color(0x99FF1744) : const Color(0x88FF9100),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSelected ? Icons.gps_fixed : Icons.flash_on,
                            size: 9,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isSelected ? 'TARGET LOCK' : '⚔️ CLEAVE SPLASH',
                            style: const TextStyle(
                              fontSize: 7.0,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _build2DGridTile({
    required int col,
    required int row,
    required bool isPlayer,
  }) {
    final units = isPlayer ? engine.playerUnits : engine.enemyUnits;
    final occupant = units.where((u) => (u.isAlive || u.isSolidObstacle || visualAliveOverrideIds.contains(u.id)) && u.occupies(col, row)).firstOrNull;
    final bool isPartOfMultiNodeBoss = units.any((u) => (u.isAlive || u.isSolidObstacle || visualAliveOverrideIds.contains(u.id)) && (u.occupiedNodes.length > 1 || u.footprint != UnitFootprint.single1x1) && u.occupies(col, row));
    final bool isMultiNodeBoss = isPartOfMultiNodeBoss;
    final bool isSelected = occupant != null && (isPlayer ? (selectedUnitId == occupant.id) : (selectedEnemyUnitId == occupant.id));
    final bool isHovered = hoveredTileCol == col && hoveredTileRow == row && isHoveredPlayerSide == isPlayer;
    final bool isSecondaryCleave = occupant != null && !isPlayer && (secondaryTargetEnemyIds?.contains(occupant.id) ?? false);

    // Pre-battle projected target indicator (clean target lock without old flank bonus clutter)
    final projectedAttacker = engine.playerUnits.where(
      (u) => u.isAlive && u.occupiedNodes.isNotEmpty && engine.resolveProjectedTarget(u)?.id == occupant?.id,
    ).firstOrNull;
    final bool isTargetedInPreBattle = engine.isPreBattlePhase && !isPlayer && projectedAttacker != null && occupant != null;

    // Movement validity for selected ally
    final selectedAlly = selectedUnitId != null ? engine.playerUnits.where((u) => u.id == selectedUnitId && u.isAlive).firstOrNull : null;
    final bool isMoveReachable = isPlayer && selectedAlly != null && occupant == null && selectedAlly.canMoveTo(col, row, ignoreApCost: engine.isPreBattlePhase);

    // Telegraphed Enemy Threat Danger Zone (Suggestion 2)
    final bool isTelegraphed = isPlayer && engine.activeTelegraphedNodes.any((n) => n.column == col && n.row == row);
    SpatialTelegraphIntent? activeIntentOnCell;
    if (isTelegraphed) {
      for (final enemy in engine.enemyUnits) {
        if (enemy.isAlive && enemy.pendingIntent != null && enemy.pendingIntent!.targetNodes.any((n) => n.column == col && n.row == row)) {
          activeIntentOnCell = enemy.pendingIntent;
          break;
        }
      }
    }

    // Natural Field-of-Vision Depth Scaling:
    // Row 0 (Frontline, closest to clash): Plinths are larger and wider (1.0 scale)
    // Row 1 (Midline): Scale 0.94
    // Row 2 (Backline, deeper in terrain): Scale 0.88
    // 3x3 Staggered Depth Perspective Scaling
    // Row 0 (Frontline, closest to clash): 1.06 scale (heroic frontline presence)
    // Row 1 (Midline): 0.95 scale
    // Row 2 (Backline, deeper in the field): 0.84 scale (recedes into the distance)
    final double depthScale = row == 0 ? 1.06 : (row == 1 ? 0.95 : 0.84);
    final double plinthW = (tileWidth * 0.88 * depthScale).clamp(44.0, 160.0);
    final double plinthH = (tileHeight * 0.28 * depthScale).clamp(14.0, 38.0);

    return DragTarget<String>(
      key: Key('2d_tile_${isPlayer ? "player" : "enemy"}_c${col}_r$row'),
      onWillAcceptWithDetails: (details) {
        onTileHover(col, row, isPlayer);
        return true;
      },
      onLeave: (_) => onClearHover(),
      onAcceptWithDetails: (details) {
        final data = details.data;
        if (data.startsWith('card:')) {
          final cardId = data.replaceFirst('card:', '');
          onCastCard(cardId, targetUnit: occupant, targetCol: col, targetRow: row);
        } else if (data.startsWith('ultimate:')) {
          final ultId = data.replaceFirst('ultimate:', '');
          onCastUltimate(ultId, targetUnit: occupant, targetCol: col, targetRow: row);
        } else if (data.startsWith('unit:')) {
          final unitId = data.replaceFirst('unit:', '');
          if (isPlayer) {
            onMovePlayerUnit(unitId, col, row);
          }
        }
        onClearHover();
      },
      builder: (context, candidateData, rejectedData) {
        final bool isDropCandidate = candidateData.isNotEmpty;

        // Ground Plinth Border & Glow Colors
        Color plinthRimColor;
        Color plinthGlowColor;

        final bool isNecroticMire = isPlayer && engine.necroticMireNodes.any((n) => n.column == col && n.row == row);
        final bool isTurnActiveUnit = occupant != null && engine.activeActingUnit?.id == occupant.id;
        if (isMultiNodeBoss) {
          // Multi-node colossus boss territory: Individual ground tiles stay unlit
          // The single unified boss entity renders the grand Colossus territorial base!
          plinthRimColor = Colors.transparent;
          plinthGlowColor = Colors.transparent;
        } else if (isTelegraphed) {
          plinthRimColor = const Color(0xFFFF1744);
          plinthGlowColor = const Color(0xFFFF1744).withValues(alpha: 0.60);
        } else if (isNecroticMire) {
          plinthRimColor = const Color(0xFF00E676);
          plinthGlowColor = const Color(0xFF00E676).withValues(alpha: 0.60);
        } else if (isTurnActiveUnit) {
          // Current acting unit: elegant, crisp golden tactical focus ring
          plinthRimColor = const Color(0xFFFFD54F);
          plinthGlowColor = const Color(0xFFFFD54F).withValues(alpha: 0.50);
        } else if (!isPlayer && isSelected) {
          // Explicit targeted enemy lock: fierce crimson reticle rim!
          plinthRimColor = const Color(0xFFFF1744);
          plinthGlowColor = const Color(0xFFFF5252).withValues(alpha: 0.55);
        } else if (isSecondaryCleave) {
          // Secondary cleave/splash target: warm amber rim
          plinthRimColor = const Color(0xFFFF9100);
          plinthGlowColor = const Color(0xFFFF9100).withValues(alpha: 0.40);
        } else if (isDropCandidate || isHovered) {
          // Interactive drag/hover target
          plinthRimColor = const Color(0xFFFFD54F).withValues(alpha: 0.80);
          plinthGlowColor = const Color(0xFFFFD54F).withValues(alpha: 0.25);
        } else if (isPlayer && isSelected) {
          // Selected player ally: subtle golden highlight
          plinthRimColor = const Color(0xFFFFD54F);
          plinthGlowColor = const Color(0xFFFFD54F).withValues(alpha: 0.35);
        } else if (isMoveReachable) {
          plinthRimColor = const Color(0xFF00E676).withValues(alpha: 0.70);
          plinthGlowColor = const Color(0xFF00E676).withValues(alpha: 0.25);
        } else if (occupant != null) {
          // Natural grounded weathered stone plinth for all active units — ZERO neon halos!
          plinthRimColor = isPlayer
              ? const Color(0xFF334050).withValues(alpha: 0.70)
              : const Color(0xFF42282C).withValues(alpha: 0.70);
          plinthGlowColor = Colors.transparent;
        } else {
          // Empty ground coordinate: completely unlit during live combat
          plinthRimColor = (engine.isPreBattlePhase && isPlayer)
              ? const Color(0xFF2C3240).withValues(alpha: 0.30)
              : Colors.transparent;
          plinthGlowColor = Colors.transparent;
        }

        return Container(
          width: tileWidth,
          height: tileHeight,
          // Open battlefield: transparent background instead of square bounding box!
          color: Colors.transparent,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // 1. Natural Ground Plinth (Carved Weathered Slate Miniature Base)
              // Only render when a unit occupies this tile, or during pre-battle / active drag
              if (!isMultiNodeBoss && (occupant != null || isDropCandidate || isMoveReachable || (engine.isPreBattlePhase && isPlayer)))
                Positioned(
                  bottom: 8,
                  child: Container(
                    width: plinthW,
                    height: plinthH,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.elliptical(plinthW / 2, plinthH / 2)),
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.15),
                        radius: 0.85,
                        colors: isPlayer
                            ? [
                                const Color(0xFF1E232D).withValues(alpha: occupant != null ? 0.90 : 0.30),
                                const Color(0xFF0F131A).withValues(alpha: 0.85),
                                Colors.transparent,
                              ]
                            : [
                                const Color(0xFF2B181B).withValues(alpha: occupant != null ? 0.90 : 0.30),
                                const Color(0xFF140A0D).withValues(alpha: 0.85),
                                Colors.transparent,
                              ],
                      ),
                      border: Border.all(
                        color: plinthRimColor,
                        width: (isSelected || isTurnActiveUnit) ? 1.6 : 0.9,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.80),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                        if (plinthGlowColor != Colors.transparent)
                          BoxShadow(
                            color: plinthGlowColor,
                            blurRadius: isTurnActiveUnit ? 10 : (isSelected ? 8 : 4),
                            spreadRadius: isTurnActiveUnit ? 1 : 0,
                          ),
                      ],
                    ),
                  ),
                ),

              // 1b. Glowing Arcane Spell Magic Circle Projection (ONLY when actively dragging a spell card over an enemy)
              if (selectedCardId != null && !isPlayer && (isHovered || isDropCandidate))
                Positioned(
                  bottom: 2,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (isHovered || isDropCandidate) ? 0.80 : 0.0,
                      child: Image.asset(
                        (selectedCardId == 'phalanx_intercept' || selectedCardId == 'stoke_the_embers')
                            ? 'assets/images/Spells/Support_spell_magic_circle.png'
                            : (selectedCardId == 'revive_vitae'
                                ? 'assets/images/Spells/Heal_spell_magic_circle.png'
                                : 'assets/images/Spells/Attack_spell_magic_circle.png'),
                        width: plinthW * 1.15,
                        height: plinthH * 2.2,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),

              // Coordinate marker: ONLY shown when dragging a unit or hovering
              if (isHovered || isDropCandidate)
                Positioned(
                  bottom: 11,
                  child: Opacity(
                    opacity: 0.6,
                    child: Text(
                      'C$col:R$row',
                      style: const TextStyle(
                        fontSize: 7.5,
                        color: Color(0xFF80D8FF),
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

              // 2b. Telegraphed Enemy Threat Danger Zone Countdown & Hazard Fill Overlay
              if (isTelegraphed)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Builder(
                      builder: (context) {
                        final intent = activeIntentOnCell;
                        final int totalTicks = max(1, intent?.totalWindupTicks ?? 60);
                        final int remTicks = intent != null
                            ? (intent.triggerTick - engine.currentTick).clamp(0, totalTicks)
                            : 30;
                        final double windupProgress = (1.0 - (remTicks / totalTicks)).clamp(0.0, 1.0);
                        final double pulse = 0.5 + 0.5 * sin(dashPhase * pi * 4);
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF1744).withValues(alpha: 0.14 + 0.14 * windupProgress + 0.06 * pulse),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: windupProgress > 0.72
                                        ? const Color(0xFFFF8A80)
                                        : const Color(0xCCFF1744),
                                    width: windupProgress > 0.72 ? 1.8 : 1.2,
                                  ),
                                ),
                              ),
                              // Rising molten danger fill as strike countdown nears 0.0s
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: windupProgress,
                                  widthFactor: 1.0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          const Color(0xFFFF1744).withValues(alpha: 0.36),
                                          const Color(0xFFFF6D00).withValues(alpha: 0.12),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              if (isTelegraphed && activeIntentOnCell != null)
                Positioned(
                  top: 2,
                  left: 2,
                  right: 2,
                  child: Builder(
                    builder: (context) {
                      final intent = activeIntentOnCell!;
                      final int totalTicks = max(1, intent.totalWindupTicks);
                      final remTicks = (intent.triggerTick - engine.currentTick).clamp(0, 9999);
                      final double windupProgress = (1.0 - (remTicks / totalTicks)).clamp(0.0, 1.0);
                      final remSec = (remTicks / 30.0).toStringAsFixed(1);
                      return Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xF23A0810),
                            borderRadius: BorderRadius.circular(3.5),
                            border: Border.all(
                              color: windupProgress > 0.72 ? const Color(0xFFFFD54F) : const Color(0xFFFF1744),
                              width: 1.0,
                            ),
                            boxShadow: const [
                              BoxShadow(color: Color(0x88FF1744), blurRadius: 6),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '⚠️ ${remSec}s • ~${intent.rawDamage}',
                                style: const TextStyle(
                                  fontSize: 7.2,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFFFCDD2),
                                  fontFamily: 'monospace',
                                ),
                              ),
                              const SizedBox(height: 1),
                              SizedBox(
                                width: 48,
                                height: 2.2,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(1),
                                  child: LinearProgressIndicator(
                                    value: windupProgress,
                                    backgroundColor: Colors.black54,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      windupProgress > 0.72 ? const Color(0xFFFFD54F) : const Color(0xFFFF5252),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

              // Necrotic Mire Badge in 2D
              if (isNecroticMire)
                Positioned(
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xEE1B5E20),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFF69F0AE), width: 0.8),
                      boxShadow: const [BoxShadow(color: Color(0x6600E676), blurRadius: 4)],
                    ),
                    child: const Text(
                      '☣️ MIASMA (-15)',
                      style: TextStyle(fontSize: 6.5, fontWeight: FontWeight.w900, color: Color(0xFFB9F6CA)),
                    ),
                  ),
                ),

              // Vanguard cover is cleanly indicated by subtle blue plinth glow, no overhead badge clutter

              // 3b-pre. Pre-Battle Projected Target Reticle Badge
              if (!isMultiNodeBoss && isTargetedInPreBattle && !isSelected)
                Positioned(
                  top: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xEE0D47A1),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: const Color(0xFF00E5FF),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.gps_fixed,
                          size: 8,
                          color: Color(0xFF80D8FF),
                        ),
                        SizedBox(width: 2),
                        Text(
                          '🎯 TARGET',
                          style: TextStyle(
                            fontSize: 6.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF80D8FF),
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // 3b. Primary Target Lock Reticle Badge
              if (!isMultiNodeBoss && !isPlayer && isSelected)
                Positioned(
                  top: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB71C1C),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFFFF5252), width: 1.0),
                      boxShadow: const [
                        BoxShadow(color: Color(0x99FF1744), blurRadius: 6),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.gps_fixed, size: 8, color: Colors.white),
                        SizedBox(width: 2),
                        Text(
                          'TARGET LOCK',
                          style: TextStyle(fontSize: 6.5, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5),
                        ),
                      ],
                    ),
                  ),
                ),

              // 3c. Secondary Cleave / Splash Target Badge
              if (!isMultiNodeBoss && !isPlayer && isSecondaryCleave && !isSelected)
                Positioned(
                  top: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE65100),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFFFFB74D), width: 0.9),
                      boxShadow: const [
                        BoxShadow(color: Color(0x66FF9100), blurRadius: 5),
                      ],
                    ),
                    child: const Text(
                      '⚔️ CLEAVE SPLASH',
                      style: TextStyle(fontSize: 6.0, fontWeight: FontWeight.w900, color: Color(0xFFFFE082), letterSpacing: 0.4),
                    ),
                  ),
                ),

              // 4. Petrified Stone Plinth Indicator (Rank & Rite Spec Sec 5)
              if (occupant != null && occupant.isPetrifiedPlinth && !visualAliveOverrideIds.contains(occupant.id))
                Positioned(
                  bottom: 2,
                  left: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFF37474F),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0xFF90A4AE), width: 0.8),
                    ),
                    child: Center(
                      child: Text(
                        occupant.isAshSculptor ? '💀 FALLEN' : '🪨 ${occupant.plinthDurability}/3',
                        style: const TextStyle(fontSize: 7.5, color: Color(0xFFCFD8DC), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),

              // 4b. Ghost Placement Preview when dragging a unit
              if (occupant == null && isPlayer && draggedUnitId != null && (isHovered || isDropCandidate))
                Builder(
                  builder: (context) {
                    final draggedUnit = engine.playerUnits.where((u) => u.id == draggedUnitId).firstOrNull;
                    if (draggedUnit == null) return const SizedBox.shrink();
                    return Center(
                      child: Opacity(
                        opacity: 0.55,
                        child: buildUnitMiniature(
                          draggedUnit,
                          tileWidth: tileWidth,
                          tileHeight: tileHeight,
                          colGap: 0,
                          isSelected: false,
                        ),
                      ),
                    );
                  },
                ),

              // 5. Standing Unit Miniature (Grounded on the perspective plinth)
              // Standard 1x1 units render on their plinth. Multi-node behemoths (e.g. 2x2 Gorgoroth)
              // render ONE unified giant miniature centered across their multi-node footprint in _buildSquadTerritory!
              if (occupant != null && !isMultiNodeBoss)
                Center(
                  child: Builder(
                    builder: (context) {
                      final Widget unitWidget = GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (isPlayer) {
                            if (selectedAlly != null && selectedAlly.id != occupant.id && occupant.isAlive) {
                              // Tapping another friendly ally swaps grid positions!
                              onMovePlayerUnit(selectedAlly.id, col, row);
                            } else {
                              onSelectPlayerUnit(occupant.id);
                            }
                          } else {
                            onSelectEnemyUnit(occupant.id);
                          }
                        },
                        onDoubleTap: () {
                          onLongPressUnit?.call(occupant);
                        },
                        onLongPress: () {
                          onLongPressUnit?.call(occupant);
                        },
                        child: buildUnitMiniature(
                          occupant,
                          tileWidth: tileWidth,
                          tileHeight: tileHeight,
                          colGap: 0,
                          isSelected: isSelected,
                        ),
                      );
                      final Widget slidUnitWidget = _SmoothGridUnitSlide(
                        key: ValueKey('slide_${occupant.id}_${col}_$row'),
                        unitId: occupant.id,
                        col: col,
                        row: row,
                        isPlayer: isPlayer,
                        tileWidth: tileWidth,
                        tileHeight: tileHeight,
                        child: unitWidget,
                      );
                      if (isPlayer && occupant.isAlive && !occupant.isDisplacementImmune) {
                        return Draggable<String>(
                          data: 'unit:${occupant.id}',
                          maxSimultaneousDrags: 1,
                          rootOverlay: false,
                          onDragStarted: () => onDragStartUnit?.call(occupant.id),
                          onDragEnd: (_) => onDragEndUnit?.call(),
                          onDraggableCanceled: (_, _) => onDragEndUnit?.call(),
                          feedback: IgnorePointer(
                            child: Material(
                              color: Colors.transparent,
                              child: Opacity(
                                opacity: 0.85,
                                child: SizedBox(
                                  width: tileWidth,
                                  height: tileHeight,
                                  child: buildUnitMiniature(
                                    occupant,
                                    tileWidth: tileWidth,
                                    tileHeight: tileHeight,
                                    colGap: 0,
                                    isSelected: true,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          childWhenDragging: Opacity(opacity: 0.3, child: slidUnitWidget),
                          child: slidUnitWidget,
                        );
                      }
                      return slidUnitWidget;
                    },
                  ),
                )
              else if (isMultiNodeBoss)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      final boss = units.firstWhere((u) => u.occupies(col, row));
                      if (isPlayer) {
                        onSelectPlayerUnit(boss.id);
                      } else {
                        onSelectEnemyUnit(boss.id);
                      }
                    },
                    onDoubleTap: () {
                      final boss = units.firstWhere((u) => u.occupies(col, row));
                      onLongPressUnit?.call(boss);
                    },
                    onLongPress: () {
                      final boss = units.firstWhere((u) => u.occupies(col, row));
                      onLongPressUnit?.call(boss);
                    },
                  ),
                )
              else if (isMoveReachable) ...[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      onMovePlayerUnit(selectedAlly.id, col, row);
                    },
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E676).withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF69F0AE), width: 1.2),
                          boxShadow: const [
                            BoxShadow(color: Color(0x8800E676), blurRadius: 8),
                          ],
                        ),
                        child: const Text(
                          '⇄ MOVE',
                          style: TextStyle(fontSize: 9.0, color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                        ),
                      ),
                    ),
                  ),
                ),
              ] else
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      if (isPlayer && selectedAlly != null && selectedAlly.canMoveTo(col, row, ignoreApCost: engine.isPreBattlePhase)) {
                        onMovePlayerUnit(selectedAlly.id, col, row);
                      }
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 2D Tactical Intent Vector Painter
/// Draws glowing gothic curved energy arcs connecting attacking enemies to their telegraphed target allies
class _Tactical2DIntentVectorPainter extends CustomPainter {
  final SpatialCombatEngine engine;
  final int engineTick;
  final double tileWidth;
  final double tileHeight;
  final double clashWidth;
  final String? selectedEnemyUnitId;
  final String? selectedUnitId;
  final String? draggedUnitId;
  final int? hoveredTileCol;
  final int? hoveredTileRow;
  final bool? isHoveredPlayerSide;
  final double dashPhase;

  const _Tactical2DIntentVectorPainter({
    required this.engine,
    this.engineTick = 0,
    required this.tileWidth,
    required this.tileHeight,
    required this.clashWidth,
    this.selectedEnemyUnitId,
    this.selectedUnitId,
    this.draggedUnitId,
    this.hoveredTileCol,
    this.hoveredTileRow,
    this.isHoveredPlayerSide,
    this.dashPhase = 0.0,
  });

  Offset _getGridNodeCenter(int col, int row, bool isPlayer) {
    // col = 0, 1, 2 (vertical lane)
    // row = 0, 1, 2 (depth rank)
    final double y = col * tileHeight + (tileHeight * 0.5);
    if (isPlayer) {
      // Player ranks: [2, 1, 0] -> rankIdx: row 2 = 0, row 1 = 1, row 0 = 2
      final int rankIdx = (2 - row).clamp(0, 2);
      final double x = rankIdx * tileWidth + (tileWidth * 0.5);
      return Offset(x, y);
    } else {
      // Enemy ranks: [0, 1, 2] -> rankIdx = row
      final double playerTotalWidth = 3 * tileWidth;
      final double x = playerTotalWidth + clashWidth + (row.clamp(0, 2) * tileWidth) + (tileWidth * 0.5);
      return Offset(x, y);
    }
  }

  static Offset _evalQuadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final double u = 1.0 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  void _drawVector(
    Canvas canvas, {
    required Offset from,
    required Offset to,
    required Color color,
    String? label,
    bool animatedFlow = false,
  }) {
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.32)
      ..strokeWidth = animatedFlow ? 5.2 : 4.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = animatedFlow ? 2.1 : 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final double midX = (from.dx + to.dx) * 0.5;
    final double midY = min(from.dy, to.dy) - 18.0;
    final Offset ctrl = Offset(midX, midY);

    if (animatedFlow) {
      const int segments = 20;
      final corePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < segments; i += 2) {
        final double rawT1 = (i / segments + dashPhase) % 1.0;
        final double t1 = rawT1.clamp(0.0, 1.0);
        final double t2 = (rawT1 + 1.1 / segments).clamp(0.0, 1.0);
        if (t2 <= t1) continue;
        final Offset p1 = _evalQuadBezier(from, ctrl, to, t1);
        final Offset p2 = _evalQuadBezier(from, ctrl, to, t2);
        canvas.drawLine(p1, p2, glowPaint);
        canvas.drawLine(p1, p2, linePaint);
        canvas.drawLine(p1, p2, corePaint);
      }
    } else {
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(midX, midY, to.dx, to.dy);
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(path, linePaint);
    }

    // Arrowhead towards target
    final angle = atan2(to.dy - midY, to.dx - midX);
    const arrowSize = 6.0;
    final arrowPath = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(to.dx - arrowSize * cos(angle - 0.5), to.dy - arrowSize * sin(angle - 0.5))
      ..lineTo(to.dx - arrowSize * cos(angle + 0.5), to.dy - arrowSize * sin(angle + 0.5))
      ..close();

    final arrowPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(arrowPath, arrowPaint);

    // Reticle diamond on target node
    final diamondPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const r = 5.0;
    final diamondPath = Path()
      ..moveTo(to.dx, to.dy - r)
      ..lineTo(to.dx + r, to.dy)
      ..lineTo(to.dx, to.dy + r)
      ..lineTo(to.dx - r, to.dy)
      ..close();
    canvas.drawPath(diamondPath, diamondPaint);

    // Optional Intent Label above curve
    if (label != null && label.isNotEmpty) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: color,
            fontSize: 7.2,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4,
            backgroundColor: const Color(0xDD0C0A10),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(midX - (textPainter.width * 0.5), midY - 6));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Live Enemy Telegraph Windup Intent Vectors (Boss & Elite telegraphs)
    for (final enemy in engine.enemyUnits.where((e) => e.isAlive && e.pendingIntent != null)) {
      if (enemy.occupiedNodes.isEmpty) continue;
      final intent = enemy.pendingIntent!;
      final from = _getGridNodeCenter(enemy.occupiedNodes.first.column, enemy.occupiedNodes.first.row, false);
      final int remTicks = max(0, intent.triggerTick - engine.currentTick);
      final String remSec = (remTicks / 30.0).toStringAsFixed(1);
      for (final entry in intent.targetNodes.asMap().entries) {
        final tNode = entry.value;
        final to = _getGridNodeCenter(tNode.column, tNode.row, true);
        _drawVector(
          canvas,
          from: from,
          to: to,
          color: const Color(0xFFFF1744),
          label: entry.key == 0 ? '⚠️ ${intent.skillName.toUpperCase()} (${remSec}s)' : null,
          animatedFlow: true,
        );
      }
    }

    // 2. Inspected Enemy Unit Intent Vector (When player taps an enemy)
    if (selectedEnemyUnitId != null) {
      final enemy = engine.enemyUnits.where((e) => e.id == selectedEnemyUnitId && e.isAlive && e.pendingIntent == null).firstOrNull;
      if (enemy != null && enemy.occupiedNodes.isNotEmpty) {
        final targetAlly = engine.resolveProjectedTarget(enemy);
        if (targetAlly != null && targetAlly.occupiedNodes.isNotEmpty) {
          final from = _getGridNodeCenter(enemy.occupiedNodes.first.column, enemy.occupiedNodes.first.row, false);
          final to = _getGridNodeCenter(targetAlly.occupiedNodes.first.column, targetAlly.occupiedNodes.first.row, true);
          _drawVector(
            canvas,
            from: from,
            to: to,
            color: const Color(0xFFFF5252),
            label: 'AIMING AT ${targetAlly.name.toUpperCase()}',
          );
        }
      }
    }

    // 3. Active Drag/Move Companion Intent Vector (Only shown while actively dragging/moving a unit)
    if (draggedUnitId != null) {
      final ally = engine.playerUnits.where((u) => u.id == draggedUnitId && u.isAlive).firstOrNull;
      if (ally != null) {
        final bool hasHoverDest = (isHoveredPlayerSide ?? false) && hoveredTileCol != null && hoveredTileRow != null;
        if (hasHoverDest || ally.occupiedNodes.isNotEmpty) {
          final int srcCol = hasHoverDest ? hoveredTileCol! : ally.occupiedNodes.first.column;
          final int srcRow = hasHoverDest ? hoveredTileRow! : ally.occupiedNodes.first.row;
          final targetEnemy = engine.resolveProjectedTarget(ally, simulatedCol: srcCol);
          if (targetEnemy != null && targetEnemy.occupiedNodes.isNotEmpty) {
            final from = _getGridNodeCenter(srcCol, srcRow, true);
            final to = _getGridNodeCenter(targetEnemy.occupiedNodes.first.column, targetEnemy.occupiedNodes.first.row, false);
            _drawVector(
              canvas,
              from: from,
              to: to,
              color: const Color(0xFF00E5FF),
              label: 'ENGAGING ${targetEnemy.name.toUpperCase()}',
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Tactical2DIntentVectorPainter oldDelegate) {
    return oldDelegate.engine != engine ||
        oldDelegate.engineTick != engineTick ||
        oldDelegate.tileWidth != tileWidth ||
        oldDelegate.tileHeight != tileHeight ||
        oldDelegate.clashWidth != clashWidth ||
        oldDelegate.selectedEnemyUnitId != selectedEnemyUnitId ||
        oldDelegate.selectedUnitId != selectedUnitId ||
        oldDelegate.draggedUnitId != draggedUnitId ||
        oldDelegate.hoveredTileCol != hoveredTileCol ||
        oldDelegate.hoveredTileRow != hoveredTileRow ||
        oldDelegate.isHoveredPlayerSide != isHoveredPlayerSide ||
        oldDelegate.dashPhase != dashPhase;
  }
}

class _SmoothGridUnitSlide extends StatefulWidget {
  final String unitId;
  final int col;
  final int row;
  final bool isPlayer;
  final double tileWidth;
  final double tileHeight;
  final Widget child;

  const _SmoothGridUnitSlide({
    super.key,
    required this.unitId,
    required this.col,
    required this.row,
    required this.isPlayer,
    required this.tileWidth,
    required this.tileHeight,
    required this.child,
  });

  @override
  State<_SmoothGridUnitSlide> createState() => _SmoothGridUnitSlideState();
}

class _SmoothGridUnitSlideState extends State<_SmoothGridUnitSlide> {
  static final Map<String, (int, int)> _lastPosByUnit = {};
  Offset _startDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    final prev = _lastPosByUnit[widget.unitId];
    _lastPosByUnit[widget.unitId] = (widget.col, widget.row);
    if (prev != null && (prev.$1 != widget.col || prev.$2 != widget.row)) {
      final int prevVisualCol = widget.isPlayer ? (2 - prev.$2) : prev.$2;
      final int newVisualCol = widget.isPlayer ? (2 - widget.row) : widget.row;
      final double dx = (prevVisualCol - newVisualCol) * widget.tileWidth;
      final double dy = (prev.$1 - widget.col) * widget.tileHeight;
      _startDelta = Offset(dx.clamp(-widget.tileWidth * 2.2, widget.tileWidth * 2.2), dy.clamp(-widget.tileHeight * 2.2, widget.tileHeight * 2.2));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_startDelta == Offset.zero) return widget.child;
    return TweenAnimationBuilder<Offset>(
      tween: Tween<Offset>(begin: _startDelta, end: Offset.zero),
      duration: const Duration(milliseconds: 225),
      curve: Curves.easeOutCubic,
      builder: (context, offset, child) => Transform.translate(
        offset: offset,
        child: child,
      ),
      child: widget.child,
    );
  }
}

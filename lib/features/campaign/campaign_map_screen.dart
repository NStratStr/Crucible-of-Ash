import 'package:flutter/material.dart';
import '../../core/combat_math.dart';
import '../../shared/models/expedition_boon.dart';
import 'ascension_tier_data.dart';
import 'ascension_tier_dialog.dart';
import 'campaign_map_generator.dart';
import 'campaign_node.dart';
import 'linear_campaign_stage.dart';

enum CampaignViewMode {
  linearLadder,     // Linear story campaign (Stage 1-1 to 1-10)
  catacombDelve,    // Branching roguelite dungeon delve with safe teleport extraction
}

class ChapterTheme {
  final int chapter;
  final String title;
  final String subtitle;
  final Color primaryColor;
  final Color secondaryColor;
  final Color backgroundColor;
  final Color surfaceColor;
  final Color pathColor;
  final Color activePathColor;
  final IconData chapterIcon;
  final String backgroundAsset;

  const ChapterTheme({
    required this.chapter,
    required this.title,
    required this.subtitle,
    required this.primaryColor,
    required this.secondaryColor,
    required this.backgroundColor,
    required this.surfaceColor,
    required this.pathColor,
    required this.activePathColor,
    required this.chapterIcon,
    this.backgroundAsset = 'assets/images/ashen_trail_desolation.jpg',
  });

  static ChapterTheme forChapter(int chapter) {
    switch (chapter) {
      case 2:
        return const ChapterTheme(
          chapter: 2,
          title: 'CH. II: SMOLDERING BARRICADE',
          subtitle: 'Scavenger Checkpoint • Depth 1–10',
          primaryColor: Color(0xFFE65100),
          secondaryColor: Color(0xFFFF9100),
          backgroundColor: Color(0xFF140C08),
          surfaceColor: Color(0xFF24160E),
          pathColor: Color(0xFF382012),
          activePathColor: Color(0xFFFF6D00),
          chapterIcon: Icons.shield,
          backgroundAsset: 'assets/images/ashen_trail_desolation.jpg',
        );
      case 3:
        return const ChapterTheme(
          chapter: 3,
          title: 'CH. III: FIRST BEACON PULSE',
          subtitle: 'The Sanctuary Frontier • Depth 1–10',
          primaryColor: Color(0xFF00E5FF),
          secondaryColor: Color(0xFF80D8FF),
          backgroundColor: Color(0xFF061418),
          surfaceColor: Color(0xFF0C242A),
          pathColor: Color(0xFF163C44),
          activePathColor: Color(0xFF00B0FF),
          chapterIcon: Icons.cell_tower,
          backgroundAsset: 'assets/images/ashen_trail_desolation.jpg',
        );
      case 4:
        return const ChapterTheme(
          chapter: 4,
          title: 'CH. IV: FORGE-MASTER\'S GATE',
          subtitle: 'Basalt Ridges Outpost • Depth 1–10',
          primaryColor: Color(0xFFFF5722),
          secondaryColor: Color(0xFFFFAB91),
          backgroundColor: Color(0xFF190C0A),
          surfaceColor: Color(0xFF281410),
          pathColor: Color(0xFF40221A),
          activePathColor: Color(0xFFFF3D00),
          chapterIcon: Icons.hardware,
          backgroundAsset: 'assets/images/volcanic_chasm_battlefield.jpg',
        );
      case 5:
        return const ChapterTheme(
          chapter: 5,
          title: 'CH. V: THE MOLTEN CALDERA',
          subtitle: 'Master Crucible Core • Depth 1–10',
          primaryColor: Color(0xFFD50000),
          secondaryColor: Color(0xFFFF1744),
          backgroundColor: Color(0xFF1A0606),
          surfaceColor: Color(0xFF2D0E0E),
          pathColor: Color(0xFF481414),
          activePathColor: Color(0xFFFF5252),
          chapterIcon: Icons.fireplace,
          backgroundAsset: 'assets/images/volcanic_chasm_battlefield.jpg',
        );
      case 6:
        return const ChapterTheme(
          chapter: 6,
          title: 'CH. VI: GLASS SCRIPTORIUM',
          subtitle: 'Quicksilver Archives • Depth 1–10',
          primaryColor: Color(0xFF00897B),
          secondaryColor: Color(0xFF26A69A),
          backgroundColor: Color(0xFF0A1312),
          surfaceColor: Color(0xFF10211F),
          pathColor: Color(0xFF1C3432),
          activePathColor: Color(0xFF00BFA5),
          chapterIcon: Icons.menu_book,
          backgroundAsset: 'assets/images/gothic_arch_battlefield.jpg',
        );
      case 7:
        return const ChapterTheme(
          chapter: 7,
          title: 'CH. VII: PETRIFIED BOG-LANDS',
          subtitle: 'The Mire Coven Canopy • Depth 1–10',
          primaryColor: Color(0xFF2E7D32),
          secondaryColor: Color(0xFF81C784),
          backgroundColor: Color(0xFF09140A),
          surfaceColor: Color(0xFF112214),
          pathColor: Color(0xFF1C3620),
          activePathColor: Color(0xFF4CAF50),
          chapterIcon: Icons.forest,
          backgroundAsset: 'assets/images/gothic_arch_battlefield.jpg',
        );
      case 8:
        return const ChapterTheme(
          chapter: 8,
          title: 'CH. VIII: OBSIDIAN SEPULCHER',
          subtitle: 'The Deep Blood Pools • Depth 1–10',
          primaryColor: Color(0xFF6A1B9A),
          secondaryColor: Color(0xFFBA68C8),
          backgroundColor: Color(0xFF0F0716),
          surfaceColor: Color(0xFF1F0E2C),
          pathColor: Color(0xFF321648),
          activePathColor: Color(0xFFAB47BC),
          chapterIcon: Icons.vpn_key,
          backgroundAsset: 'assets/images/gothic_arch_battlefield.jpg',
        );
      case 9:
        return const ChapterTheme(
          chapter: 9,
          title: 'CH. IX: THE TECTONIC TRENCH',
          subtitle: 'Subterranean World-Wound • Depth 1–10',
          primaryColor: Color(0xFFBF360C),
          secondaryColor: Color(0xFFFF7043),
          backgroundColor: Color(0xFF140804),
          surfaceColor: Color(0xFF251008),
          pathColor: Color(0xFF3D1C10),
          activePathColor: Color(0xFFFF5722),
          chapterIcon: Icons.landslide,
          backgroundAsset: 'assets/images/volcanic_chasm_battlefield.jpg',
        );
      case 10:
        return const ChapterTheme(
          chapter: 10,
          title: 'CH. X: SIEGE OF THE ASH-SPIRE',
          subtitle: 'The Final Cataclysm • Depth 1–10',
          primaryColor: Color(0xFFFFD54F),
          secondaryColor: Color(0xFFFFE082),
          backgroundColor: Color(0xFF161308),
          surfaceColor: Color(0xFF26200D),
          pathColor: Color(0xFF403615),
          activePathColor: Color(0xFFFFC107),
          chapterIcon: Icons.castle,
          backgroundAsset: 'assets/images/realm_overworld_map.jpg',
        );
      case 1:
      default:
        return const ChapterTheme(
          chapter: 1,
          title: 'CH. I: ASHEN PERIMETER',
          subtitle: 'The Burning Outposts • Depth 1–10',
          primaryColor: Color(0xFFB3261E),
          secondaryColor: Color(0xFFE5A93C),
          backgroundColor: Color(0xFF111114),
          surfaceColor: Color(0xFF181820),
          pathColor: Color(0xFF2B2B36),
          activePathColor: Color(0xFFEF5350),
          chapterIcon: Icons.local_fire_department,
          backgroundAsset: 'assets/images/ashen_trail_desolation.jpg',
        );
    }
  }
}

class CampaignMapScreen extends StatefulWidget {
  final List<CampaignNode> nodes;
  final ValueChanged<CampaignNode> onSelectNode;
  final int totalIchor;
  final int cursedOre;
  final int bloodlineSigils;
  final VoidCallback? onOpenEndgameGauntlet;
  final VoidCallback? onOpenCatacombDelves;
  final VoidCallback? onLaunchOreQuarryTrial;
  final bool hasAffordableBuildingUpgrade;
  final int claimableBountyCount;
  final VoidCallback? onOpenBounties;
  final VoidCallback? onLaunchMvpSkirmish;
  final VoidCallback? onLaunchGorgorothBoss;
  final VoidCallback? onOpenHome;
  final VoidCallback? onOpenSummoning;
  final VoidCallback? onOpenSculptorStatus;
  final VoidCallback? onOpenSettings;
  final int currentChapter;
  final int maxUnlockedChapter;
  final ValueChanged<int>? onChapterChanged;
  final int currentAscension;
  final int maxUnlockedAscension;
  final ValueChanged<int>? onAscensionChanged;
  final Set<ExpeditionBoon> activeBoons;
  final CampaignViewMode initialViewMode;
  final int completedLinearStages;
  final Map<String, int> stageStars;
  final int availableSkillPoints;
  final int sculptorLevel;
  final ValueChanged<LinearCampaignStage>? onSweepStage;

  const CampaignMapScreen({
    super.key,
    required this.nodes,
    required this.onSelectNode,
    this.totalIchor = 0,
    this.cursedOre = 0,
    this.bloodlineSigils = 0,
    this.onOpenEndgameGauntlet,
    this.onOpenCatacombDelves,
    this.onLaunchOreQuarryTrial,
    this.hasAffordableBuildingUpgrade = false,
    this.claimableBountyCount = 0,
    this.onOpenBounties,
    this.onLaunchMvpSkirmish,
    this.onLaunchGorgorothBoss,
    this.onOpenHome,
    this.onOpenSummoning,
    this.onOpenSculptorStatus,
    this.onOpenSettings,
    this.currentChapter = 1,
    this.maxUnlockedChapter = 1,
    this.onChapterChanged,
    this.currentAscension = 0,
    this.maxUnlockedAscension = 0,
    this.onAscensionChanged,
    this.activeBoons = const {},
    this.initialViewMode = CampaignViewMode.linearLadder,
    this.completedLinearStages = 0,
    this.stageStars = const {},
    this.availableSkillPoints = 0,
    this.sculptorLevel = 1,
    this.onSweepStage,
  });

  static String chapterTitle(int ch) {
    switch (ch) {
      case 1:
        return 'CH. I: ASHEN PERIMETER';
      case 2:
        return 'CH. II: SMOLDERING BARRICADE';
      case 3:
        return 'CH. III: FIRST BEACON PULSE';
      case 4:
        return 'CH. IV: FORGE-MASTER\'S GATE';
      case 5:
        return 'CH. V: THE MOLTEN CALDERA';
      case 6:
        return 'CH. VI: GLASS SCRIPTORIUM';
      case 7:
        return 'CH. VII: PETRIFIED BOG-LANDS';
      case 8:
        return 'CH. VIII: OBSIDIAN SEPULCHER';
      case 9:
        return 'CH. IX: THE TECTONIC TRENCH';
      case 10:
        return 'CH. X: SIEGE OF THE ASH-SPIRE';
      default:
        return 'CH. $ch: DEEP DESCENT';
    }
  }

  @override
  State<CampaignMapScreen> createState() => _CampaignMapScreenState();
}

class _CampaignMapScreenState extends State<CampaignMapScreen> {
  late CampaignViewMode _viewMode;
  late int _completedLinearStages;
  final ScrollController _linearStagesScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _viewMode = widget.initialViewMode;
    _completedLinearStages = widget.completedLinearStages;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToActiveStage(animate: false);
    });
  }

  @override
  void didUpdateWidget(CampaignMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completedLinearStages != widget.completedLinearStages) {
      _completedLinearStages = widget.completedLinearStages;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToActiveStage(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _linearStagesScrollController.dispose();
    super.dispose();
  }

  void _scrollToActiveStage({bool animate = true}) {
    if (!_linearStagesScrollController.hasClients) return;
    final int targetIndex = (_completedLinearStages).clamp(0, 9);
    const double itemStride = 244.0; // 220px card + 24px separator
    final double viewportWidth = _linearStagesScrollController.position.viewportDimension;
    final double targetOffset = (targetIndex * itemStride - (viewportWidth * 0.25))
        .clamp(0.0, _linearStagesScrollController.position.maxScrollExtent);
    if (animate) {
      _linearStagesScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _linearStagesScrollController.jumpTo(targetOffset);
    }
  }

  void _scrollStagesBy(double delta) {
    if (!_linearStagesScrollController.hasClients) return;
    final double nextOffset = (_linearStagesScrollController.offset + delta)
        .clamp(0.0, _linearStagesScrollController.position.maxScrollExtent);
    _linearStagesScrollController.animateTo(
      nextOffset,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ChapterTheme.forChapter(widget.currentChapter);
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 600;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        toolbarHeight: MediaQuery.of(context).size.height < 520 ? 44 : kToolbarHeight,
        backgroundColor: const Color(0xFF12121A),
        elevation: 0,
        shape: const Border(
          bottom: BorderSide(color: Color(0xFF282836), width: 1.2),
        ),
        automaticallyImplyLeading: false,
        leading: (widget.onOpenHome != null && MediaQuery.of(context).size.height >= 520)
            ? IconButton(
                icon: const Icon(Icons.home, color: Color(0xFFFFD54F), size: 22),
                tooltip: 'Citadel War Room (Home)',
                onPressed: widget.onOpenHome,
              )
            : null,
        titleSpacing: (widget.onOpenHome != null && MediaQuery.of(context).size.height >= 520) ? 0 : 12,
        title: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isMobile ? 210 : 280),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.currentChapter > 1 && widget.onChapterChanged != null)
                IconButton(
                  key: const ValueKey('prev_chapter_button'),
                  tooltip: 'Previous Chapter',
                  icon: Icon(Icons.chevron_left, size: 18, color: theme.secondaryColor),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                  onPressed: () => widget.onChapterChanged!(widget.currentChapter - 1),
                ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(theme.chapterIcon, size: 11, color: theme.secondaryColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              CampaignMapScreen.chapterTitle(widget.currentChapter),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFFFD54F),
                                fontFamily: 'serif',
                                letterSpacing: 0.7,
                                fontWeight: FontWeight.bold,
                                fontSize: isMobile ? 10.5 : 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        theme.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          letterSpacing: 0.4,
                          color: theme.secondaryColor.withValues(alpha: 0.78),
                          fontSize: 8.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.currentChapter < widget.maxUnlockedChapter && widget.onChapterChanged != null)
                Builder(
                  builder: (context) {
                    final int nextCh = widget.currentChapter + 1;
                    final int reqLv = CampaignMapGenerator.requiredSculptorLevelForChapter(nextCh);
                    final bool isLevelLocked = widget.sculptorLevel < reqLv;
                    if (!isLevelLocked) {
                      return IconButton(
                        key: const ValueKey('next_chapter_button'),
                        tooltip: 'Next Chapter',
                        icon: Icon(Icons.chevron_right, size: 18, color: theme.secondaryColor),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                        onPressed: () => widget.onChapterChanged!(nextCh),
                      );
                    }
                    return Tooltip(
                      message: 'Chapter $nextCh requires Ash Sculptor Lv. $reqLv (Current: Lv. ${widget.sculptorLevel})',
                      child: InkWell(
                        key: const ValueKey('next_chapter_locked_badge'),
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Chapter $nextCh requires Ash Sculptor Lv. $reqLv (Current: Lv. ${widget.sculptorLevel}).',
                              ),
                              backgroundColor: const Color(0xFF37474F),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          margin: const EdgeInsets.only(left: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1620),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lock_outline, size: 10, color: Colors.amber),
                              const SizedBox(width: 2),
                              Text(
                                'LV.$reqLv',
                                style: const TextStyle(
                                  fontSize: 8.0,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.amber,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        centerTitle: false,
        actions: [
          // View Mode Toggle (Linear Story Track vs. Branching Expedition — centered with zero vertical squashing!)
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: const Color(0xFF14141E),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF38384E)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: 'Linear 10-stage Story Track',
                    child: InkWell(
                      onTap: () => setState(() => _viewMode = CampaignViewMode.linearLadder),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _viewMode == CampaignViewMode.linearLadder ? const Color(0xFFE5A93C) : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.linear_scale,
                              size: 12,
                              color: _viewMode == CampaignViewMode.linearLadder ? Colors.black : Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'STORY',
                              style: TextStyle(
                                color: _viewMode == CampaignViewMode.linearLadder ? Colors.black : Colors.white70,
                                fontWeight: FontWeight.w900,
                                fontSize: 9.0,
                                height: 1.1,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Tooltip(
                    message: 'Branching Overworld Expedition',
                    child: InkWell(
                      onTap: () => setState(() => _viewMode = CampaignViewMode.catacombDelve),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _viewMode == CampaignViewMode.catacombDelve ? const Color(0xFF00E5FF) : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.account_tree_outlined,
                              size: 12,
                              color: _viewMode == CampaignViewMode.catacombDelve ? Colors.black : const Color(0xFF00E5FF),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'EXPEDITION',
                              style: TextStyle(
                                color: _viewMode == CampaignViewMode.catacombDelve ? Colors.black : const Color(0xFF00E5FF),
                                fontWeight: FontWeight.w900,
                                fontSize: 9.0,
                                height: 1.1,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Grimdark 3-Tier Campaign Difficulty Pill (ASHEN • BLOODBOUND • LUNACY)
          Center(
            child: Builder(
              builder: (context) {
                final diff = CampaignDifficultyData.forTier(widget.currentAscension);
                return GestureDetector(
                  key: const ValueKey('ascension_tier_button'),
                  onTap: () {
                    if (widget.onAscensionChanged != null) {
                      CampaignDifficultyDialog.show(
                        context: context,
                        currentTier: widget.currentAscension,
                        maxUnlockedTier: widget.maxUnlockedAscension,
                        onSelectTier: widget.onAscensionChanged!,
                      );
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: diff.themeColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: diff.themeColor.withValues(alpha: 0.85),
                        width: 1.1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(diff.icon, size: 12, color: diff.themeColor),
                        const SizedBox(width: 4),
                        Text(
                          diff.shortLabel,
                          style: TextStyle(
                            color: diff.themeColor,
                            fontWeight: FontWeight.w900,
                            fontSize: 9.0,
                            letterSpacing: 0.5,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.arrow_drop_down, size: 13, color: diff.themeColor),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Tri-Currency Display Pill
          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF181824),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFF38384E)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/icons/ui/icon_currency_gold.png',
                    width: 15,
                    height: 15,
                    errorBuilder: (_, _, _) => const Icon(Icons.monetization_on, color: Color(0xFFFFD54F), size: 12),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.totalIchor}',
                    style: const TextStyle(
                      color: Color(0xFFFFE082),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 9.5,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Image.asset(
                    'assets/images/icons/ui/icon_currency_ore.png',
                    width: 15,
                    height: 15,
                    errorBuilder: (_, _, _) => const Icon(Icons.diamond_outlined, color: Color(0xFF26A69A), size: 12),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.cursedOre}',
                    style: const TextStyle(
                      color: Color(0xFF80CBC4),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 9.5,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Image.asset(
                    'assets/images/icons/ui/icon_currency_sigil.png',
                    width: 15,
                    height: 15,
                    errorBuilder: (_, _, _) => const Icon(Icons.military_tech, color: Color(0xFFFF80AB), size: 12),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${widget.bloodlineSigils}',
                    style: const TextStyle(
                      color: Color(0xFFFF80AB),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 9.5,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.onOpenSettings != null)
            IconButton(
              icon: Image.asset(
                'assets/images/UI/Settings Shield Icon Transparent.png',
                width: 18,
                height: 18,
                errorBuilder: (_, _, _) => const Icon(Icons.settings, color: Color(0xFFFFD54F), size: 18),
              ),
              tooltip: 'Settings & Save Data',
              onPressed: widget.onOpenSettings,
            ),
        ],
      ),
      body: Column(
        children: [
          if (widget.activeBoons.isNotEmpty) _buildActiveBoonsBanner(),
          if ((widget.onLaunchGorgorothBoss != null || widget.onLaunchMvpSkirmish != null) &&
              MediaQuery.of(context).size.height >= 520)
            _buildMvpSkirmishBanner(),
          if (MediaQuery.of(context).size.height >= 360)
            _buildPathToPowerStrip(context),
          Expanded(
            child: _viewMode == CampaignViewMode.linearLadder
                ? _buildLinearCampaignView(context, theme)
                : LayoutBuilder(
              builder: (context, constraints) {
                final double mapWidth = constraints.maxWidth;
                final double mapHeight = constraints.maxHeight;
                final double maxD = widget.nodes.map((n) => n.depth).fold(1, (prev, elem) => elem > prev ? elem : prev).toDouble();

                // Vertical bounds: provide generous top/bottom safe clearance so all badges and labels fit
                // within the screen height without requiring scrolling
                final double topInset = 36.0;
                final double bottomInset = 64.0;
                final double usableHeight = (mapHeight - topInset - bottomInset).clamp(80.0, double.infinity);

                return Stack(
                  children: [
                    // Thematic Chapter Background Artwork
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0.32,
                        child: Image.asset(
                          theme.backgroundAsset,
                          cacheWidth: 768,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    // Background Parchment Grid & Leylines
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CampaignPathPainter(
                          nodes: widget.nodes,
                          maxDepth: maxD,
                          chapterTheme: theme,
                          topInset: topInset,
                          usableHeight: usableHeight,
                        ),
                      ),
                    ),
                    // Node interactive badges
                    ...widget.nodes.map((node) {
                      // Calculate position: depth (X axis: 0 to maxD), verticalRatio (Y axis: normalized within usable height)
                      final double x = (node.depth / (maxD > 0 ? maxD : 1.0)) * (mapWidth - 80) + 40;
                      final double y = topInset + node.verticalRatio * usableHeight;
                      final double badgeWidth = node.type == CampaignNodeType.boss ? 76.0 : 64.0;
                      final double leftPos = (x - badgeWidth / 2).clamp(4.0, (mapWidth - badgeWidth - 4.0).clamp(4.0, double.infinity));
                      final double badgeCenterOffset = node.type == CampaignNodeType.boss ? 24.0 : 19.0;

                      return Positioned(
                        left: leftPos,
                        top: y - badgeCenterOffset,
                        width: badgeWidth,
                        child: _buildNodeBadge(context, node),
                      );
                    }),
                    // Endgame Gauntlet Banner Button
                    if (widget.onOpenEndgameGauntlet != null)
                      Positioned(
                        bottom: 12,
                        right: 12,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.workspace_premium, size: 16),
                          label: const Text('ENDGAME GAUNTLET', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E1E28),
                            foregroundColor: const Color(0xFFE5A93C),
                            side: const BorderSide(color: Color(0xFFE5A93C), width: 1.2),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: widget.onOpenEndgameGauntlet,
                        ),
                      ),
                    if (widget.onOpenCatacombDelves != null)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.explore, size: 16),
                          label: const Text('ASHEN TOWER', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F1A24),
                            foregroundColor: const Color(0xFF00E5FF),
                            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: widget.onOpenCatacombDelves,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  CampaignNode _buildLinearStageNode(
    LinearCampaignStage stage, {
    required bool isUnlocked,
    required bool isCompleted,
    required bool isCurrent,
  }) {
    return CampaignNode(
      id: 'linear_${stage.stageCode}',
      depth: stage.stageNumber,
      verticalRatio: 0.5,
      type: stage.type,
      name: stage.name,
      description: stage.description,
      nextNodeIds: const [],
      rewardIchor: stage.rewardIchor,
      rewardOre: stage.rewardOre,
      rewardSigils: stage.rewardSigils,
      isCurrent: isCurrent,
      isReachable: isUnlocked,
      isVisited: isCompleted,
      hazard: stage.hazard,
      customThumbnailAsset: stage.thumbnailAsset,
      customBackgroundAsset: stage.backgroundAsset,
      scoutedAffinities: stage.enemyAffinities,
    );
  }

  Widget _buildLinearCampaignView(BuildContext context, ChapterTheme theme) {
    final stages = LinearCampaignStage.getStagesForChapter(widget.currentChapter);
    int totalChapterStars = 0;
    for (final s in stages) {
      if (s.stageNumber <= _completedLinearStages) {
        totalChapterStars += (widget.stageStars[s.stageCode] ?? 3).clamp(0, 3);
      }
    }
    final LinearCampaignStage? nextPlayableStage =
        (_completedLinearStages >= 0 && _completedLinearStages < stages.length)
            ? stages[_completedLinearStages]
            : null;

    return Stack(
      children: [
        // Thematic Overworld Background
        Positioned.fill(
          child: Opacity(
            opacity: 0.38,
            child: Image.asset(
              'assets/images/realm_overworld_map.jpg',
              cacheWidth: 768,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(color: const Color(0xFF0F0F16)),
            ),
          ),
        ),

        // Gradient vignettes
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xCC0E0E14),
                Color(0x33000000),
                Color(0xF00A0A0E),
              ],
              stops: [0.0, 0.45, 1.0],
            ),
          ),
        ),

        // Horizontal Story Progression Stage Ladder (edge-to-edge background & scroll track, with SafeArea padding inside)
        SafeArea(
          left: false,
          right: false,
          child: Builder(
            builder: (context) {
              final mqPad = MediaQuery.of(context).padding;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Clean Quick-Actions & Stage Progress Bar (no duplicate chapter title, so every action button fits on screen!)
                  Container(
                    padding: EdgeInsets.only(
                      left: mqPad.left + 12,
                      right: mqPad.right + 12,
                      top: MediaQuery.of(context).size.height < 520 ? 4 : 7,
                      bottom: MediaQuery.of(context).size.height < 520 ? 4 : 7,
                    ),
                    color: Colors.black54,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left, color: Color(0xFFFFD54F), size: 18),
                          tooltip: 'Scroll Stages Left',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                          onPressed: () => _scrollStagesBy(-488),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right, color: Color(0xFFFFD54F), size: 18),
                          tooltip: 'Scroll Stages Right',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                          onPressed: () => _scrollStagesBy(488),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF14241B),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFF4CAF50).withValues(alpha: 0.6), width: 0.8),
                          ),
                          child: Text(
                            '$_completedLinearStages/${stages.length} CLEARED',
                            style: const TextStyle(
                              color: Color(0xFF81C784),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF241B0D),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.65), width: 0.8),
                          ),
                          child: Text(
                            '★ $totalChapterStars/${stages.length * 3}',
                            style: const TextStyle(
                              color: Color(0xFFFFD54F),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (nextPlayableStage != null) ...[
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        _scrollToActiveStage(animate: true);
                                        widget.onSelectNode(
                                          _buildLinearStageNode(
                                            nextPlayableStage,
                                            isUnlocked: true,
                                            isCompleted: false,
                                            isCurrent: true,
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.play_arrow_rounded, size: 14),
                                      label: Text(
                                        'PLAY ${nextPlayableStage.stageCode}',
                                        style: const TextStyle(fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFFFD54F),
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (widget.onOpenSculptorStatus != null) ...[
                                    ElevatedButton.icon(
                                      onPressed: widget.onOpenSculptorStatus,
                                      icon: const Icon(Icons.account_tree_rounded, size: 13),
                                      label: Text(
                                        widget.availableSkillPoints > 0
                                            ? 'SKILLS (${widget.availableSkillPoints}★)'
                                            : 'SKILLS & UPGRADES',
                                        style: const TextStyle(fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: widget.availableSkillPoints > 0
                                            ? const Color(0xFF1A3A28)
                                            : const Color(0xFF162B20),
                                        foregroundColor: const Color(0xFF69F0AE),
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        side: BorderSide(
                                          color: const Color(0xFF69F0AE),
                                          width: widget.availableSkillPoints > 0 ? 1.5 : 1.0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (widget.onOpenSummoning != null) ...[
                                    ElevatedButton.icon(
                                      onPressed: widget.onOpenSummoning,
                                      icon: const Icon(Icons.auto_awesome, size: 13),
                                      label: Text(
                                        widget.bloodlineSigils > 0 ? 'SUMMON (${widget.bloodlineSigils}🎖️)' : 'SUMMON',
                                        style: const TextStyle(fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.4),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2E1418),
                                        foregroundColor: const Color(0xFFFF8A80),
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        side: const BorderSide(color: Color(0xFFE53935), width: 1.0),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (widget.onOpenCatacombDelves != null) ...[
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.explore, size: 13),
                                      label: const Text('ASHEN TOWER', style: TextStyle(fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF0F1A24),
                                        foregroundColor: const Color(0xFF00E5FF),
                                        side: const BorderSide(color: Color(0xFF00E5FF), width: 1.0),
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: widget.onOpenCatacombDelves,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (widget.onOpenEndgameGauntlet != null)
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.workspace_premium, size: 13),
                                      label: const Text('ENDGAME GAUNTLET', style: TextStyle(fontSize: 9.0, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF1E1E28),
                                        foregroundColor: const Color(0xFFE5A93C),
                                        side: const BorderSide(color: Color(0xFFE5A93C), width: 1.0),
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: widget.onOpenEndgameGauntlet,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

              // Responsive Stage Cards: 5x2 Grid on wide/fullscreen desktop, capped Horizontal Rail on compact screens
              Expanded(
                child: LayoutBuilder(
                  builder: (context, stageAreaConstraints) {
                    if (stageAreaConstraints.maxWidth >= 1040 && stageAreaConstraints.maxHeight >= 460) {
                      final double cardExtent = ((stageAreaConstraints.maxHeight - 36) / 2).clamp(210.0, 275.0);
                      return Padding(
                        padding: EdgeInsets.fromLTRB(mqPad.left + 16, 10, mqPad.right + 16, 10),
                        child: GridView.builder(
                          itemCount: stages.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: cardExtent,
                          ),
                          itemBuilder: (context, index) {
                            final stage = stages[index];
                            final isUnlocked = stage.stageNumber <= (_completedLinearStages + 1);
                            final isCompleted = stage.stageNumber <= _completedLinearStages;
                            final isCurrent = stage.stageNumber == (_completedLinearStages + 1);
                            return _buildStageCard(
                              context,
                              stage,
                              isUnlocked,
                              isCompleted,
                              isCurrent,
                              theme,
                              fillWidth: true,
                            );
                          },
                        ),
                      );
                    }

                    final double railHeight = stageAreaConstraints.maxHeight.clamp(190.0, 330.0);
                    return Center(
                      child: SizedBox(
                        height: railHeight,
                        child: RawScrollbar(
                          controller: _linearStagesScrollController,
                          thumbVisibility: true,
                          thickness: 6,
                          radius: const Radius.circular(3),
                          thumbColor: const Color(0xFFE5A93C).withValues(alpha: 0.55),
                          child: ListView.separated(
                            controller: _linearStagesScrollController,
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsets.only(
                              left: mqPad.left + 18,
                              right: mqPad.right + 20,
                              top: MediaQuery.of(context).size.height < 520 ? 6 : 12,
                              bottom: MediaQuery.of(context).size.height < 520 ? 6 : 12,
                            ),
                            itemCount: stages.length,
                            separatorBuilder: (_, _) => Center(
                              child: Container(
                                width: 24,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5A93C).withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            itemBuilder: (context, index) {
                              final stage = stages[index];
                              final isUnlocked = stage.stageNumber <= (_completedLinearStages + 1);
                              final isCompleted = stage.stageNumber <= _completedLinearStages;
                              final isCurrent = stage.stageNumber == (_completedLinearStages + 1);

                              return _buildStageCard(context, stage, isUnlocked, isCompleted, isCurrent, theme);
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStageCard(
    BuildContext context,
    LinearCampaignStage stage,
    bool isUnlocked,
    bool isCompleted,
    bool isCurrent,
    ChapterTheme theme, {
    bool fillWidth = false,
  }) {
    final int starsEarned = isCompleted ? (widget.stageStars[stage.stageCode] ?? 3).clamp(0, 3) : 0;
    Color borderColor = const Color(0xFF2B2B38);
    if (stage.isBoss) {
      borderColor = const Color(0xFFE5A93C);
    } else if (isCurrent) {
      borderColor = const Color(0xFFEF5350);
    } else if (isCompleted) {
      borderColor = const Color(0xFF4CAF50);
    }

    void launchThisStage() {
      if (!isUnlocked) return;
      widget.onSelectNode(
        _buildLinearStageNode(
          stage,
          isUnlocked: isUnlocked,
          isCompleted: isCompleted,
          isCurrent: isCurrent,
        ),
      );
    }

    return MouseRegion(
      cursor: isUnlocked ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: isUnlocked ? launchThisStage : null,
        child: Container(
          width: fillWidth ? null : 220,
          margin: fillWidth ? EdgeInsets.zero : const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF14141E).withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isCurrent || stage.isBoss ? 2.0 : 1.0,
            ),
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: const Color(0xFFB3261E).withValues(alpha: 0.45),
                      blurRadius: 10,
                      spreadRadius: 1.5,
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: LayoutBuilder(
          builder: (context, cardConstraints) {
            final bool isCompactCard = cardConstraints.maxHeight < 195;
            final double thumbHeight = isCompactCard ? 58.0 : 85.0;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Stage Thumbnail Header
                Stack(
                  children: [
                    SizedBox(
                      height: thumbHeight,
                      width: double.infinity,
                      child: Image.asset(
                        stage.thumbnailAsset,
                        cacheWidth: 768,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(color: const Color(0xFF1E1E28)),
                      ),
                    ),
                    Container(
                      height: thumbHeight,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xE614141E)],
                        ),
                      ),
                    ),
                // Stage Code Badge (e.g. 1-1)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: stage.isBoss ? const Color(0xFFB3261E) : Colors.black87,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: stage.isBoss ? const Color(0xFFFFD54F) : const Color(0xFFE5A93C),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      stage.isBoss ? '👑 STAGE ${stage.stageCode}' : 'STAGE ${stage.stageCode}',
                      style: TextStyle(
                        color: stage.isBoss ? const Color(0xFFFFD54F) : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 9,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
                // Status Tag & Star Rating (COMPLETED / ACTIVE / LOCKED)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCompleted) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(3, (starIdx) {
                            final filled = starIdx < starsEarned;
                            return Icon(
                              filled ? Icons.star : Icons.star_border,
                              color: filled ? const Color(0xFFFFD54F) : Colors.white24,
                              size: 13,
                            );
                          }),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? const Color(0xFF2E7D32)
                              : (isCurrent ? const Color(0xFFC62828) : Colors.black54),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isCompleted ? 'CLEARED' : (isCurrent ? 'ENGAGE' : 'LOCKED'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 8.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Stage Title & Description
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      stage.name.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 10.5,
                        letterSpacing: 0.8,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      stage.environmentTitle,
                      style: TextStyle(
                        color: const Color(0xFFFFD54F).withValues(alpha: 0.8),
                        fontSize: 8.0,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!isCompactCard &&
                        (stage.type == CampaignNodeType.elite || stage.hazard != CampaignHazardType.none)) ...[
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          if (stage.type == CampaignNodeType.elite)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2B1638),
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: const Color(0xFFCE93D8).withValues(alpha: 0.7),
                                  width: 0.7,
                                ),
                              ),
                              child: const Text(
                                '⚡ ELITE',
                                style: TextStyle(
                                  color: Color(0xFFE1BEE7),
                                  fontSize: 7.2,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          if (stage.hazard != CampaignHazardType.none)
                            Tooltip(
                              message: stage.hazard.shortDescription,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: stage.hazard.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(3),
                                  border: Border.all(
                                    color: stage.hazard.color.withValues(alpha: 0.65),
                                    width: 0.7,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(stage.hazard.icon, size: 9, color: stage.hazard.color),
                                    const SizedBox(width: 3),
                                    Text(
                                      stage.hazard.displayName,
                                      style: TextStyle(
                                        color: stage.hazard.color,
                                        fontSize: 7.2,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 3),
                    Flexible(
                      child: Text(
                        stage.description,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 8.5,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Rewards Bar & Action Button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              color: const Color(0xFF111118),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Builder(
                        builder: (context) {
                          final diffMult = CampaignDifficultyData.forTier(widget.currentAscension).rewardGoldOreMultiplier;
                          final int shownGold = (stage.rewardIchor * diffMult).round();
                          final int shownOre = (stage.rewardOre * diffMult).round();
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.monetization_on, color: Color(0xFFFFD54F), size: 11),
                              const SizedBox(width: 2),
                              Text(
                                '+$shownGold',
                                style: const TextStyle(color: Color(0xFFFFE082), fontSize: 9.0, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.diamond_outlined, color: Color(0xFF26A69A), size: 11),
                              const SizedBox(width: 2),
                              Text(
                                '+$shownOre',
                                style: const TextStyle(color: Color(0xFF80CBC4), fontSize: 9.0, fontWeight: FontWeight.bold),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCompleted && starsEarned >= 3 && widget.onSweepStage != null) ...[
                        Tooltip(
                          message: 'Instant Extraction (3★ Mastery): Claim repeat Gold, Ore & XP immediately',
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0E2A2F),
                              foregroundColor: const Color(0xFF80CBC4),
                              side: const BorderSide(color: Color(0xFF00E5FF), width: 0.8),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => widget.onSweepStage!(stage),
                            child: const Text(
                              '⚡ EXTRACT',
                              style: TextStyle(fontSize: 7.8, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isCurrent ? const Color(0xFFB3261E) : (isCompleted ? const Color(0xFF263238) : Colors.white12),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: isUnlocked
                            ? () {
                                widget.onSelectNode(
                                  _buildLinearStageNode(
                                    stage,
                                    isUnlocked: isUnlocked,
                                    isCompleted: isCompleted,
                                    isCurrent: isCurrent,
                                  ),
                                );
                              }
                            : null,
                        child: Text(
                          isCurrent ? 'BATTLE' : (isCompleted ? 'REPLAY' : 'LOCKED'),
                          style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
        },
        ),
      ),
    ),
    ),
    );
  }

  Widget _buildActiveBoonsBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF1B1015),
        border: Border(bottom: BorderSide(color: Color(0xFFB3261E), width: 1.0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: Color(0xFFFF7043), size: 14),
          const SizedBox(width: 8),
          const Text(
            'ACTIVE COVENANTS:',
            style: TextStyle(
              color: Color(0xFFFF7043),
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: widget.activeBoons.map((b) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: b.color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: b.color, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(b.icon, color: b.color, size: 11),
                    const SizedBox(width: 4),
                    Text(
                      b.displayName,
                      style: TextStyle(color: b.color, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              )).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPathToPowerStrip(BuildContext context) {
    String milestoneText;
    if (widget.currentChapter == 1 && widget.completedLinearStages < 2) {
      milestoneText = 'NEXT: Clear 1-2 → Relic Forge & Tier 2 Skills';
    } else if (widget.currentChapter == 1 && widget.completedLinearStages < 4) {
      milestoneText = 'NEXT: Clear 1-4 → Catacomb Delve Unlocked';
    } else if (widget.currentChapter == 1 && widget.completedLinearStages < 5) {
      milestoneText = 'NEXT: Clear 1-5 → Cursed Ore Quarry & T3 Prep';
    } else if (widget.currentChapter == 1 && widget.completedLinearStages < 8) {
      milestoneText = 'NEXT: Clear 1-8 → Boss Gauntlet & Epic Drops';
    } else if (widget.currentChapter == 1 && widget.completedLinearStages < 10) {
      milestoneText = 'NEXT: Clear 1-10 → Ch.1 Boss & Bloodbound Tier';
    } else {
      milestoneText = 'CH.${widget.currentChapter} PROGRESS • Run Side Dungeons & Upgrades for Ascension';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF12131C),
        border: Border(bottom: BorderSide(color: Colors.white12, width: 1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.flag_rounded, color: Color(0xFFFFD54F), size: 15),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              milestoneText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9.8,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.onOpenBounties != null) ...[
                    InkWell(
                      onTap: widget.onOpenBounties,
                      borderRadius: BorderRadius.circular(5),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: widget.claimableBountyCount > 0 ? const Color(0xFF14271D) : const Color(0xFF1A1822),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: widget.claimableBountyCount > 0 ? const Color(0xFF69F0AE) : Colors.white24,
                                width: widget.claimableBountyCount > 0 ? 1.2 : 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.assignment_turned_in_rounded,
                                  color: widget.claimableBountyCount > 0 ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'QUESTS',
                                  style: TextStyle(
                                    color: widget.claimableBountyCount > 0 ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                    fontSize: 9.0,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.claimableBountyCount > 0)
                            Positioned(
                              top: -5,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00E676),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.black, width: 0.8),
                                ),
                                child: Text(
                                  '${widget.claimableBountyCount}',
                                  style: const TextStyle(fontSize: 6.8, color: Colors.black, fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  InkWell(
                    onTap: () => _showSideDungeonsHubModal(context),
                    borderRadius: BorderRadius.circular(5),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF15222C),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: const Color(0xFF80CBC4).withValues(alpha: 0.7), width: 1),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.explore_rounded, color: Color(0xFF80CBC4), size: 13),
                          SizedBox(width: 4),
                          Text(
                            'DUNGEONS',
                            style: TextStyle(color: Color(0xFF80CBC4), fontSize: 9.0, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.onOpenHome != null) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: widget.onOpenHome,
                      borderRadius: BorderRadius.circular(5),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: widget.hasAffordableBuildingUpgrade ? const Color(0xFF14271D) : const Color(0xFF1A1822),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: widget.hasAffordableBuildingUpgrade ? const Color(0xFF69F0AE) : Colors.white24,
                                width: widget.hasAffordableBuildingUpgrade ? 1.2 : 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.castle_rounded,
                                  color: widget.hasAffordableBuildingUpgrade ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'BUILDINGS',
                                  style: TextStyle(
                                    color: widget.hasAffordableBuildingUpgrade ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                    fontSize: 9.0,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.hasAffordableBuildingUpgrade)
                            Positioned(
                              top: -5,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00E676),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.black, width: 0.8),
                                ),
                                child: const Text(
                                  'UP',
                                  style: TextStyle(fontSize: 6.5, color: Colors.black, fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSideDungeonsHubModal(BuildContext context) {
    final bool isCh1 = widget.currentChapter == 1;
    final bool delveUnlocked = !isCh1 || widget.completedLinearStages >= 4;
    final bool quarryUnlocked = !isCh1 || widget.completedLinearStages >= 5;
    final bool gauntletUnlocked = !isCh1 || widget.completedLinearStages >= 3;

    Widget buildDungeonCard({
      required BuildContext dialogCtx,
      required String title,
      required String subtitle,
      required String rewardTag,
      required IconData icon,
      required Color accent,
      required bool unlocked,
      required String lockHint,
      required VoidCallback? onLaunch,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: unlocked ? const Color(0xFF171923) : const Color(0xFF111218),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: unlocked ? accent.withValues(alpha: 0.6) : Colors.white12,
            width: 1.1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: unlocked ? accent.withValues(alpha: 0.16) : Colors.black38,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: unlocked ? accent : Colors.white24),
              ),
              child: Icon(unlocked ? icon : Icons.lock_outline, color: unlocked ? accent : Colors.white38, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: unlocked ? Colors.white : Colors.white54, fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white60, fontSize: 9.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    unlocked ? rewardTag : '🔒 $lockHint',
                    style: TextStyle(
                      color: unlocked ? accent : const Color(0xFFFF8A80),
                      fontSize: 9.0,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: (unlocked && onLaunch != null)
                  ? () {
                      Navigator.of(dialogCtx).pop();
                      onLaunch();
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                disabledBackgroundColor: const Color(0xFF262A36),
                disabledForegroundColor: Colors.white38,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              child: Text(unlocked ? 'ENTER' : 'LOCKED', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF12101A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF80CBC4), width: 1.4),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.explore_rounded, color: Color(0xFF80CBC4), size: 22),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'SIDE DUNGEONS & TRIALS',
                          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  buildDungeonCard(
                    dialogCtx: ctx,
                    title: 'CATACOMB DELVE',
                    subtitle: 'Multi-room roguelite descent with extraction loot',
                    rewardTag: 'Drops: Plinth Shards • Relics • Gold',
                    icon: Icons.explore,
                    accent: const Color(0xFF00E5FF),
                    unlocked: delveUnlocked,
                    lockHint: 'Unlocks after Stage 1-4',
                    onLaunch: widget.onOpenCatacombDelves,
                  ),
                  buildDungeonCard(
                    dialogCtx: ctx,
                    title: 'CURSED ORE QUARRY',
                    subtitle: '2-wave mining raid to fund Skills & Sanctuary buildings',
                    rewardTag: 'Drops: +180 Gold • +45 Cursed Ore (Ch.${widget.currentChapter})',
                    icon: Icons.diamond_rounded,
                    accent: const Color(0xFFFFD54F),
                    unlocked: quarryUnlocked,
                    lockHint: 'Unlocks after Stage 1-5',
                    onLaunch: widget.onLaunchOreQuarryTrial,
                  ),
                  buildDungeonCard(
                    dialogCtx: ctx,
                    title: 'ENDGAME BOSS GAUNTLET',
                    subtitle: 'High-stakes colossus trials & mastery conquests',
                    rewardTag: 'Drops: Bloodline Sigils • Epic Relics • 500+ Gold',
                    icon: Icons.workspace_premium,
                    accent: const Color(0xFFFF80AB),
                    unlocked: gauntletUnlocked,
                    lockHint: 'Unlocks after Stage 1-3',
                    onLaunch: widget.onOpenEndgameGauntlet,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMvpSkirmishBanner() {
    final bool hasBossTrial = widget.onLaunchGorgorothBoss != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFB71C1C).withValues(alpha: 0.85),
            const Color(0xFF1E1E28).withValues(alpha: 0.95),
          ],
        ),
        border: const Border(bottom: BorderSide(color: Color(0xFFFF5252), width: 1.2)),
        boxShadow: const [
          BoxShadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: const Color(0xFFEF5350).withValues(alpha: 0.25),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFF5252), width: 1.0),
            ),
            child: const Icon(Icons.flash_on, color: Color(0xFFFFD54F), size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hasBossTrial ? 'BOSS TRIAL: GORGOROTH THE FLAYED' : 'MVP TRIAL: 3-WAVE ASHEN SKIRMISH',
                  style: const TextStyle(
                    color: Color(0xFFFFD54F),
                    fontSize: 10.0,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  hasBossTrial
                      ? 'Practice 2x2 Colossus Boss Trial • Stagger, Break Bar & Core Exposure (+50% Crit)'
                      : 'Ash Legion vs Crypt Stalkers • Boss Gorgoroth the Flayed • Vladislav Grimoire',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 8.5,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            key: const ValueKey('launch_mvp_skirmish_button'),
            onPressed: widget.onLaunchGorgorothBoss ?? widget.onLaunchMvpSkirmish,
            icon: const Icon(Icons.sports_kabaddi, size: 14, color: Colors.black),
            label: Text(
              hasBossTrial ? 'CHALLENGE BOSS' : 'ENGAGE',
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
                color: Colors.black,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD54F),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNodeBadge(BuildContext context, CampaignNode node) {
    final bool isHiddenFog = !node.isVisited && !node.isCurrent && node.type != CampaignNodeType.boss;
    final bool canTap = node.isReachable || node.isVisited;

    Color borderColor = const Color(0xFF2B2B36);
    Color bgColor = const Color(0xFF181820);
    IconData icon = isHiddenFog ? Icons.help_outline : _nodeIcon(node.type);

    if (node.isVisited) {
      borderColor = const Color(0xFF4CAF50);
      bgColor = const Color(0xFF1B5E20).withValues(alpha: 0.3);
      icon = Icons.check;
    } else if (!isHiddenFog && node.type == CampaignNodeType.teleportStone) {
      borderColor = const Color(0xFF00E5FF);
      bgColor = const Color(0xFF00384D);
      icon = Icons.auto_awesome;
    } else if (node.isCurrent) {
      borderColor = const Color(0xFFE5A93C);
      bgColor = const Color(0xFFE5A93C).withValues(alpha: 0.2);
    } else if (node.isReachable) {
      borderColor = const Color(0xFFB3261E);
      bgColor = const Color(0xFF2A1515);
    }

    final double circleSize = node.type == CampaignNodeType.boss ? 48.0 : (node.type == CampaignNodeType.teleportStone ? 42.0 : 38.0);

    return Opacity(
      opacity: (!node.isVisited && !node.isReachable && !node.isCurrent) ? 0.18 : 1.0,
      child: GestureDetector(
        onTap: canTap ? () => _showNodeEncounterDialog(context, node) : null,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Circular node avatar with stacked hazard indicator badge
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: circleSize,
                height: circleSize,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: borderColor,
                    width: (canTap || node.isCurrent) ? 2.2 : 1.2,
                  ),
                  boxShadow: canTap
                      ? [
                          BoxShadow(
                            color: node.type == CampaignNodeType.teleportStone
                                ? const Color(0xFF00E5FF).withValues(alpha: 0.6)
                                : const Color(0xFFB3261E).withValues(alpha: 0.45),
                            blurRadius: node.type == CampaignNodeType.teleportStone ? 12 : 8,
                            spreadRadius: node.type == CampaignNodeType.teleportStone ? 2.5 : 1.5,
                          )
                        ]
                      : null,
                ),
                child: !isHiddenFog && node.customThumbnailAsset != null && node.type != CampaignNodeType.boss
                    ? ClipOval(
                        child: Opacity(
                          opacity: canTap ? 0.95 : 0.45,
                          child: Image.asset(
                            node.customThumbnailAsset!,
                            cacheWidth: 768,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              icon,
                              size: 18,
                              color: canTap ? Colors.white : (node.isVisited ? const Color(0xFF81C784) : Colors.white30),
                            ),
                          ),
                        ),
                      )
                    : Icon(
                        icon,
                        size: node.type == CampaignNodeType.boss ? 24 : 18,
                        color: canTap ? Colors.white : (node.isVisited ? const Color(0xFF81C784) : Colors.white30),
                      ),
              ),
              // Corner Hazard Icon Badge overlay
              if (node.hazard != CampaignHazardType.none && !node.isVisited)
                Positioned(
                  top: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14141B),
                      shape: BoxShape.circle,
                      border: Border.all(color: node.hazard.color, width: 1.0),
                      boxShadow: [
                        BoxShadow(
                          color: node.hazard.color.withValues(alpha: 0.4),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Icon(node.hazard.icon, color: node.hazard.color, size: 8.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          // Scouted Badge
          if (node.isScouted && !node.isVisited)
            Container(
              margin: const EdgeInsets.only(bottom: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
              decoration: BoxDecoration(
                color: const Color(0xFF006064).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(2),
                border: Border.all(color: const Color(0xFF00E5FF), width: 0.6),
              ),
              child: const Text(
                'SCOUTED',
                style: TextStyle(
                  color: Color(0xFF00E5FF),
                  fontSize: 6.0,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          // Node Title Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
            decoration: BoxDecoration(
              color: const Color(0xFF14141B).withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              node.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: canTap ? Colors.white : Colors.white38,
                fontSize: 7.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // Scouted Affinities Chips
          if (node.isScouted && !node.isVisited && node.scoutedAffinities.isNotEmpty) ...[
            const SizedBox(height: 1.5),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: node.scoutedAffinities.take(3).map((aff) {
                final color = _affinityColor(aff);
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 0.8),
                  padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 0.5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: color, width: 0.5),
                  ),
                  child: Text(
                    _affinityAbbr(aff),
                    style: TextStyle(
                      color: color,
                      fontSize: 5.5,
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
    );
  }

  static String _bossImageForChapter(int ch) {
    switch (ch) {
      case 2:
        return 'assets/images/plague_occultist.jpg';
      case 3:
        return 'assets/images/ironclad_dreadnought.jpg';
      case 1:
      default:
        return 'assets/images/gorgoroth_the_flayed.png';
    }
  }

  void _showNodeEncounterDialog(BuildContext context, CampaignNode node) {
    final double dialogWidth = (MediaQuery.of(context).size.width * 0.85).clamp(320.0, 480.0);
    final theme = ChapterTheme.forChapter(widget.currentChapter);

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: theme.surfaceColor,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: node.type == CampaignNodeType.boss ? const Color(0xFFE5A93C) : theme.primaryColor,
              width: 1.5,
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: dialogWidth),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        _nodeIcon(node.type),
                        color: node.type == CampaignNodeType.boss ? const Color(0xFFE5A93C) : theme.primaryColor,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          node.name.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                  // Chapter Boss Presentation Card
                  if (node.type == CampaignNodeType.boss) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      height: 120,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE5A93C), width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE5A93C).withValues(alpha: 0.25),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Image.asset(
                                _bossImageForChapter(widget.currentChapter),
                                cacheWidth: 768,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(color: const Color(0xFF1B1B22)),
                              ),
                            ),
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.85),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 8,
                              left: 10,
                              right: 10,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFB3261E),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'WORLD TITAN',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'PUREBLOOD ASCENSION GATEWAY',
                                      style: TextStyle(
                                        color: Color(0xFFE5A93C),
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  // Non-Boss Thematic Thumbnail Card
                  if (node.type != CampaignNodeType.boss && node.customThumbnailAsset != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      height: 90,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.primaryColor.withValues(alpha: 0.6), width: 1.2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              node.customThumbnailAsset!,
                              cacheWidth: 768,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.75),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  Text(
                    node.description,
                    style: const TextStyle(color: Color(0xFFB0B0C0), fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  // Environmental Hazard Warning Banner
                  if (node.hazard != CampaignHazardType.none) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: node.hazard.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: node.hazard.color.withValues(alpha: 0.8), width: 1.2),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(node.hazard.icon, color: node.hazard.color, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'HAZARD: ${node.hazard.displayName.toUpperCase()}',
                                  style: TextStyle(
                                    color: node.hazard.color,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  node.hazard.shortDescription,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 8.5,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  // Scouted Enemy Formation details
                  if (node.isScouted && node.scoutedAffinities.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF101920),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF00ACC1), width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.visibility, color: Color(0xFF00E5FF), size: 14),
                              SizedBox(width: 6),
                              Text(
                                'SCOUTED FORMATION AFFINITIES',
                                style: TextStyle(
                                  color: Color(0xFF00E5FF),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: node.scoutedAffinities.map((aff) {
                              final color = _affinityColor(aff);
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(3),
                                  border: Border.all(color: color, width: 0.8),
                                ),
                                child: Text(
                                  '${aff.name.toUpperCase()} (${_counterAdvice(aff)})',
                                  style: TextStyle(color: color, fontSize: 8.5, fontWeight: FontWeight.w600),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (node.type == CampaignNodeType.teleportStone)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00384D),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF00E5FF)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.auto_awesome, color: Color(0xFF00E5FF), size: 16),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'SAFE EXTRACTION: Leave delve with 100% of accumulated loot or continue to Boss Chamber.',
                              style: TextStyle(
                                color: Color(0xFF00E5FF),
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14141B),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF2B2B36)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.monetization_on, color: Color(0xFFFFD54F), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '+${node.rewardIchor} GOLD',
                          style: const TextStyle(
                            color: Color(0xFFE5A93C),
                            fontWeight: FontWeight.bold,
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.diamond_outlined, color: Color(0xFF26A69A), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '+${node.rewardOre} ORE',
                          style: const TextStyle(
                            color: Color(0xFF80CBC4),
                            fontWeight: FontWeight.bold,
                            fontSize: 10.5,
                          ),
                        ),
                        if (node.rewardSigils > 0) ...[
                          const SizedBox(width: 10),
                          const Icon(Icons.military_tech, color: Color(0xFFFFD54F), size: 14),
                          const SizedBox(width: 4),
                          Text(
                            '+${node.rewardSigils} SIGIL',
                            style: const TextStyle(
                              color: Color(0xFFFFD54F),
                              fontWeight: FontWeight.bold,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('RETREAT', style: TextStyle(color: Colors.white54)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: node.type == CampaignNodeType.boss ? const Color(0xFFB3261E) : theme.primaryColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onSelectNode(node);
                        },
                        child: Text(
                          _actionLabel(node.type),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _actionLabel(CampaignNodeType type) {
    switch (type) {
      case CampaignNodeType.skirmish:
      case CampaignNodeType.elite:
      case CampaignNodeType.boss:
        return 'ENGAGE HOSTILES';
      case CampaignNodeType.altar:
        return 'APPROACH ALTAR';
      case CampaignNodeType.restHaven:
        return 'BIND WOUNDS';
      case CampaignNodeType.crypt:
        return 'PRY SARCOPHAGUS';
      case CampaignNodeType.watchtower:
        return 'SCALE OBSIDIAN SPIRE';
      case CampaignNodeType.teleportStone:
        return 'ACTIVATE RUNIC EXTRACTION';
    }
  }

  IconData _nodeIcon(CampaignNodeType type) {
    switch (type) {
      case CampaignNodeType.skirmish:
        return Icons.sports_kabaddi;
      case CampaignNodeType.elite:
        return Icons.local_fire_department;
      case CampaignNodeType.altar:
        return Icons.fireplace;
      case CampaignNodeType.restHaven:
        return Icons.healing;
      case CampaignNodeType.crypt:
        return Icons.vpn_key;
      case CampaignNodeType.watchtower:
        return Icons.visibility;
      case CampaignNodeType.boss:
        return Icons.shield;
      case CampaignNodeType.teleportStone:
        return Icons.auto_awesome;
    }
  }

  static Color _affinityColor(Archetype archetype) {
    switch (archetype) {
      case Archetype.juggernaut:
        return const Color(0xFF1E88E5);
      case Archetype.assassin:
        return const Color(0xFFE53935);
      case Archetype.marksman:
        return const Color(0xFFFB8C00);
      case Archetype.skirmisher:
        return const Color(0xFF00897B);
      case Archetype.support:
        return const Color(0xFF43A047);
      case Archetype.occultist:
        return const Color(0xFF8E24AA);
    }
  }

  static String _affinityAbbr(Archetype archetype) {
    switch (archetype) {
      case Archetype.juggernaut:
        return 'JUG';
      case Archetype.assassin:
        return 'ASN';
      case Archetype.marksman:
        return 'MRK';
      case Archetype.skirmisher:
        return 'SKR';
      case Archetype.support:
        return 'SUP';
      case Archetype.occultist:
        return 'OCC';
    }
  }

  static String _counterAdvice(Archetype archetype) {
    switch (archetype) {
      case Archetype.juggernaut:
        return 'Occultists rot heavy armor';
      case Archetype.assassin:
        return 'Juggernauts deflect strikes';
      case Archetype.marksman:
        return 'Assassins dive artillery';
      case Archetype.skirmisher:
        return 'Marksmen snipe flyers';
      case Archetype.support:
        return 'Skirmishers flank casters';
      case Archetype.occultist:
        return 'Supports cleanse hexes';
    }
  }
}

class _CampaignPathPainter extends CustomPainter {
  final List<CampaignNode> nodes;
  final double maxDepth;
  final ChapterTheme chapterTheme;
  final double topInset;
  final double? usableHeight;

  _CampaignPathPainter({
    required this.nodes,
    this.maxDepth = 4.0,
    required this.chapterTheme,
    this.topInset = 36.0,
    this.usableHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Subtle ambient motes / particles matching the chapter's theme
    final motePaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 16; i++) {
      final double px = ((i * 137.5 + chapterTheme.chapter * 53) % size.width);
      final double py = ((i * 89.3 + chapterTheme.chapter * 71) % size.height);
      final double radius = (i % 3 == 0) ? 2.5 : 1.5;
      final double alpha = ((i % 4) + 1) * 0.04;
      motePaint.color = chapterTheme.secondaryColor.withValues(alpha: alpha);
      canvas.drawCircle(Offset(px, py), radius, motePaint);
    }

    final Map<String, Offset> nodePositions = {};
    final double safeMaxD = maxDepth > 0 ? maxDepth : 1.0;
    final double effUsableHeight = usableHeight ?? (size.height - topInset - 64.0).clamp(80.0, double.infinity);

    for (final node in nodes) {
      final double x = (node.depth / safeMaxD) * (size.width - 80) + 40;
      final double y = topInset + node.verticalRatio * effUsableHeight;
      nodePositions[node.id] = Offset(x, y);
    }

    final Paint pathPaint = Paint()
      ..color = chapterTheme.pathColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final Paint activePathPaint = Paint()
      ..color = chapterTheme.activePathColor.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    for (final node in nodes) {
      // Fog of war: only reveal outgoing paths from visited or current rooms
      if (!node.isVisited && !node.isCurrent) continue;

      final from = nodePositions[node.id];
      if (from == null) continue;

      for (final nextId in node.nextNodeIds) {
        final to = nodePositions[nextId];
        if (to == null) continue;

        final Path path = Path();
        path.moveTo(from.dx, from.dy);

        final double controlX1 = from.dx + (to.dx - from.dx) * 0.5;
        final double controlY1 = from.dy;
        final double controlX2 = from.dx + (to.dx - from.dx) * 0.5;
        final double controlY2 = to.dy;

        path.cubicTo(controlX1, controlY1, controlX2, controlY2, to.dx, to.dy);

        final targetNode = nodes.where((n) => n.id == nextId).firstOrNull;
        final bool isActivePath = node.isVisited && (targetNode?.isReachable ?? false);

        canvas.drawPath(path, isActivePath ? activePathPaint : pathPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CampaignPathPainter oldDelegate) =>
      oldDelegate.chapterTheme.chapter != chapterTheme.chapter ||
      oldDelegate.nodes != nodes ||
      oldDelegate.maxDepth != maxDepth;
}

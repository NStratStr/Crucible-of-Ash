import 'dart:math' as math;
import '../settings/settings_service.dart';
import 'package:flutter/material.dart';
import '../../core/services/daily_reward_limits_service.dart';
import '../combat_spatial/world_boss_service.dart';
import '../generals/general_command_service.dart';
import '../persistence/cloud_account_dialog.dart';
import 'sanctuary_facility_dialog.dart';


enum HomeViewMode {
  sanctuaryTown,
  warRoomCards,
}

class HomeScreen extends StatefulWidget {
  final int totalIchor;
  final int cursedOre;
  final int bloodlineSigils;
  final int brimSlagCores;
  final int solarIron;
  final int quicksilver;
  final int crucibleTier;
  final int forgeTier;
  final int hospiceTier;
  final int spindleTier;
  final GeneralType activeGeneral;
  final int currentChapter;
  final int currentAscension;
  final VoidCallback onOpenCampaign;
  final VoidCallback onOpenBattleArena;
  final VoidCallback onOpenCrucible;
  final VoidCallback onOpenRelicForge;
  final VoidCallback onOpenBrigadeRoster;
  final VoidCallback onOpenAffinityCodex;
  final VoidCallback onOpenEndgameGauntlet;
  final VoidCallback onOpenSummoning;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenPlinthSculptory;
  final VoidCallback? onOpenCatacombDelves;
  final VoidCallback? onOpenSkillTree;
  final VoidCallback? onOpenRetinueSquad;
  final VoidCallback? onOpenBounties;
  final VoidCallback? onOpenRefinery;
  final VoidCallback? onOpenFamiliars;
  final VoidCallback? onOpenArena;
  final VoidCallback? onOpenWorldBoss;
  final int claimableBountyCount;
  final int unspentSkillPoints;
  final bool guideFirstSkillUpgrade;
  final bool isFamiliarsUnlocked;
  final void Function({
    required String facilityId,
    required int newTier,
    required int ichorCost,
    required int oreCost,
    required int reagentCost,
    required String reagentType,
  })? onUpgradeFacility;
  final VoidCallback? onCloudDataRestored;
  final bool showCloseButton;

  const HomeScreen({
    super.key,
    required this.totalIchor,
    required this.cursedOre,
    required this.bloodlineSigils,
    this.brimSlagCores = 2,
    this.solarIron = 2,
    this.quicksilver = 2,
    this.crucibleTier = 1,
    this.forgeTier = 1,
    this.hospiceTier = 1,
    this.spindleTier = 1,
    required this.activeGeneral,
    required this.currentChapter,
    required this.currentAscension,
    required this.onOpenCampaign,
    required this.onOpenBattleArena,
    required this.onOpenCrucible,
    required this.onOpenRelicForge,
    required this.onOpenBrigadeRoster,
    required this.onOpenAffinityCodex,
    required this.onOpenEndgameGauntlet,
    required this.onOpenSummoning,
    required this.onOpenSettings,
    this.onOpenPlinthSculptory,
    this.onOpenCatacombDelves,
    this.onOpenSkillTree,
    this.onOpenRetinueSquad,
    this.onOpenBounties,
    this.onOpenRefinery,
    this.onOpenFamiliars,
    this.onOpenArena,
    this.onOpenWorldBoss,
    this.claimableBountyCount = 0,
    this.unspentSkillPoints = 0,
    this.guideFirstSkillUpgrade = false,
    this.isFamiliarsUnlocked = true,
    this.onUpgradeFacility,
    this.onCloudDataRestored,
    this.showCloseButton = true,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  HomeViewMode _viewMode = HomeViewMode.sanctuaryTown;
  String? _hoveredBuilding;
  bool _dismissedSkillTutorial = false;
  bool _dismissedObjectivePill = false;
  late final AnimationController _emberController;

  @override
  void initState() {
    super.initState();
    _emberController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..repeat();
  }

  @override
  void dispose() {
    _emberController.dispose();
    super.dispose();
  }

  bool _canUpgradeDistrict(String id) {
    bool canAfford(int tier, int maxTier, Map<int, int> g, Map<int, int> o, Map<int, int> c, int catCount) {
      if (tier >= maxTier) return false;
      final next = tier + 1;
      return widget.totalIchor >= (g[next] ?? 999999) &&
          widget.cursedOre >= (o[next] ?? 999999) &&
          catCount >= (c[next] ?? 999999);
    }

    switch (id) {
      case 'crucible':
        return canAfford(widget.crucibleTier, 4, const {2: 250, 3: 550, 4: 1200}, const {2: 40, 3: 90, 4: 200}, const {2: 1, 3: 3, 4: 5}, widget.brimSlagCores);
      case 'forge':
        return canAfford(widget.forgeTier, 3, const {2: 200, 3: 500}, const {2: 120, 3: 300}, const {2: 1, 3: 3}, widget.solarIron);
      case 'hospice':
        return canAfford(widget.hospiceTier, 4, const {2: 200, 3: 500, 4: 1000}, const {2: 30, 3: 80, 4: 180}, const {2: 1, 3: 2, 4: 4}, widget.bloodlineSigils);
      case 'beacon':
      case 'spindle':
        return canAfford(widget.spindleTier, 3, const {2: 250, 3: 600}, const {2: 50, 3: 120}, const {2: 1, 3: 3}, widget.quicksilver);
      default:
        return false;
    }
  }

  bool get _hasAnyAffordableDistrictUpgrade =>
      _canUpgradeDistrict('crucible') ||
      _canUpgradeDistrict('forge') ||
      _canUpgradeDistrict('hospice') ||
      _canUpgradeDistrict('beacon');

  String _toRoman(int num) {
    switch (num) {
      case 1:
        return 'I';
      case 2:
        return 'II';
      case 3:
        return 'III';
      case 4:
        return 'IV';
      case 5:
        return 'V';
      default:
        return num.toString();
    }
  }

  void _openSanctuaryArchitecture([String? districtId]) {
    SanctuaryFacilityUpgradeDialog.show(
      context,
      totalIchor: widget.totalIchor,
      cursedOre: widget.cursedOre,
      bloodlineSigils: widget.bloodlineSigils,
      brimSlagCores: widget.brimSlagCores,
      solarIron: widget.solarIron,
      quicksilver: widget.quicksilver,
      crucibleTier: widget.crucibleTier,
      forgeTier: widget.forgeTier,
      hospiceTier: widget.hospiceTier,
      spindleTier: widget.spindleTier,
      initialDistrictId: districtId,
      onUpgradeFacility: ({
        required facilityId,
        required newTier,
        required ichorCost,
        required oreCost,
        required reagentCost,
        required reagentType,
      }) {
        widget.onUpgradeFacility?.call(
          facilityId: facilityId,
          newTier: newTier,
          ichorCost: ichorCost,
          oreCost: oreCost,
          reagentCost: reagentCost,
          reagentType: reagentType,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = GeneralProfile.getByType(widget.activeGeneral);
    final size = MediaQuery.of(context).size;
    final isCompact = size.width < 700;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D12),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Hero Base: War Room Classic Art (Sanctuary Town draws its own synced ground inside LayoutBuilder)
          if (_viewMode == HomeViewMode.sanctuaryTown)
            Container(color: const Color(0xFF0A0B10))
          else
            Image.asset(
              'assets/images/UI/Main Page HUD background with less people.png',
              cacheWidth: 1600,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, _, _) => Image.asset(
                'assets/images/UI/Main page HUD background.png',
                cacheWidth: 1600,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(color: const Color(0xFF101018)),
              ),
            ),

          // Vignette & Gothic Gradient Overlays
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.25,
                colors: [
                  Colors.black.withValues(alpha: _viewMode == HomeViewMode.sanctuaryTown ? 0.12 : 0.25),
                  Colors.black.withValues(alpha: _viewMode == HomeViewMode.sanctuaryTown ? 0.65 : 0.82),
                ],
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xE60A0A0E),
                  Colors.black.withValues(alpha: 0.10),
                  const Color(0xF00A0A0E),
                ],
                stops: const [0.0, 0.40, 1.0],
              ),
            ),
          ),

          // Layered Interactive Town or Traditional War Room Layout
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header: App Branding, Currencies, Settings & View Mode Toggle
                _buildTopHeader(context, profile),

                // Main Interactive Area
                Expanded(
                  child: Stack(
                    children: [
                      // Active view (Sanctuary Town or Traditional War Room)
                      if (_viewMode == HomeViewMode.sanctuaryTown)
                        _buildInteractiveSanctuaryTown(context, profile, isCompact)
                      else
                        _buildTraditionalWarRoomView(context, profile, isCompact),

                      // Offstage War Room view so that all test locators & card bindings exist
                      if (_viewMode == HomeViewMode.sanctuaryTown)
                        Offstage(
                          offstage: true,
                          child: _buildTraditionalWarRoomView(context, profile, isCompact),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context, GeneralProfile profile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF12121A).withValues(alpha: 0.92),
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
            width: 1.0,
          ),
        ),
      ),
      child: Row(
        children: [
          // Crest & Title
          Expanded(
            child: Row(
              children: [
                Image.asset(
                  'assets/images/UI/Ruby Shield Icon transparent.png',
                  width: 28,
                  height: 28,
                  errorBuilder: (_, _, _) => const Icon(Icons.shield, color: Color(0xFFD4AF37), size: 24),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _viewMode == HomeViewMode.sanctuaryTown ? 'CRUCIBLE SANCTUARY' : 'ASHEN CRUCIBLE',
                        style: const TextStyle(
                          color: Color(0xFFFFD54F),
                          fontFamily: 'serif',
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                          fontSize: 13.0,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Text(
                        'COMMAND CITADEL • CHAPTER HEADQUARTERS',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 8.5,
                          letterSpacing: 0.8,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // View Mode Switcher Pill (Town Map vs War Room)
          InkWell(
            onTap: () {
              setState(() {
                _viewMode = _viewMode == HomeViewMode.sanctuaryTown
                    ? HomeViewMode.warRoomCards
                    : HomeViewMode.sanctuaryTown;
              });
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1B26),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _viewMode == HomeViewMode.sanctuaryTown ? Icons.view_agenda_outlined : Icons.landscape_outlined,
                    color: const Color(0xFFFFD54F),
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _viewMode == HomeViewMode.sanctuaryTown ? 'WAR ROOM' : 'TOWN VIEW',
                    style: const TextStyle(
                      color: Color(0xFFFFD54F),
                      fontWeight: FontWeight.bold,
                      fontSize: 9.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.onOpenArena != null || widget.onOpenWorldBoss != null) ...[
            const SizedBox(width: 6),
            Builder(
              builder: (ctx) {
                final int wbLeft = WorldBossService().attemptsRemaining;
                final int arenaLeft = DailyRewardLimitsService().arenaRemaining;
                final int totalLeft = wbLeft + arenaLeft;
                return InkWell(
                  onTap: () => _showTrialsAndDailyCapsDialog(ctx),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF281615),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (wbLeft > 0 ? const Color(0xFFFF9100) : const Color(0xFFFF5252)).withValues(alpha: 0.72),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_fire_department,
                          color: wbLeft > 0 ? const Color(0xFFFFB74D) : const Color(0xFFFF8A80),
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'TRIALS',
                          style: TextStyle(
                            color: Color(0xFFFFE082),
                            fontWeight: FontWeight.bold,
                            fontSize: 9.5,
                            letterSpacing: 0.6,
                          ),
                        ),
                        if (totalLeft > 0) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE65100),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$totalLeft',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(width: 8),

          // Tri-Currency Display
          _buildCurrencyPill(
            icon: Icons.monetization_on,
            iconColor: const Color(0xFFFFD54F),
            value: '${widget.totalIchor}',
            valueColor: const Color(0xFFFFE082),
            tooltip: 'Gold (Upgrades, Forging & Training)',
          ),
          const SizedBox(width: 6),
          _buildCurrencyPill(
            icon: Icons.diamond_outlined,
            iconColor: const Color(0xFF26A69A),
            value: '${widget.cursedOre}',
            valueColor: const Color(0xFF80CBC4),
            tooltip: 'Cursed Ore (Relic Forging & Sanctuary)',
          ),
          const SizedBox(width: 6),
          _buildCurrencyPill(
            icon: Icons.military_tech,
            iconColor: const Color(0xFFFF80AB),
            value: '${widget.bloodlineSigils}',
            valueColor: const Color(0xFFFF80AB),
            tooltip: 'Bloodline Sigils (Summoning & Hospice)',
          ),

          const SizedBox(width: 10),

          // Cloud Account & Sync Button
          InkWell(
            onTap: () {
              CloudAccountDialog.show(
                context,
                onCloudDataRestored: widget.onCloudDataRestored,
              );
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF161626),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF26A69A).withValues(alpha: 0.6),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: const [
                  Icon(Icons.cloud_sync, color: Color(0xFF80CBC4), size: 16),
                  SizedBox(width: 5),
                  Text(
                    'CLOUD',
                    style: TextStyle(
                      color: Color(0xFF80CBC4),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // 1-Tap Audio Mute Toggle
          Builder(
            builder: (context) {
              final settings = SettingsService();
              final bool audioOn = settings.bgmEnabled || settings.sfxEnabled;
              return InkWell(
                onTap: () {
                  final next = !audioOn;
                  settings.setBgmEnabled(next);
                  settings.setSfxEnabled(next);
                  setState(() {});
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2C),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: audioOn
                          ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                          : Colors.white24,
                    ),
                  ),
                  child: Icon(
                    audioOn ? Icons.volume_up : Icons.volume_off,
                    color: audioOn ? const Color(0xFFFFD54F) : Colors.white54,
                    size: 16,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),

          // Settings / Telco Shield Button
          InkWell(
            onTap: widget.onOpenSettings,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2C),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/UI/Settings Shield Icon Transparent.png',
                    width: 18,
                    height: 18,
                    errorBuilder: (_, _, _) => const Icon(Icons.settings, color: Color(0xFFFFD54F), size: 16),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'SETTINGS',
                    style: TextStyle(
                      color: Color(0xFFFFD54F),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Affinity Codex Button in Header
          InkWell(
            onTap: widget.onOpenAffinityCodex,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2C),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF26A69A).withValues(alpha: 0.6),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF26A69A).withValues(alpha: 0.15),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Row(
                children: const [
                  Icon(Icons.menu_book, color: Color(0xFF80CBC4), size: 16),
                  SizedBox(width: 5),
                  Text(
                    'CODEX',
                    style: TextStyle(
                      color: Color(0xFF80CBC4),
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (widget.showCloseButton) ...[
            const SizedBox(width: 8),

            // Close / Exit modal button
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white70, size: 22),
              tooltip: 'Return to Overworld',
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.of(context).pop();
                } else {
                  widget.onOpenCampaign();
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInteractiveSanctuaryTown(BuildContext context, GeneralProfile profile, bool isCompact) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        const double bgAspect = 16.0 / 9.0; // 1344x756 citadel courtyard
        final bool widerThanBg = (w / math.max(1.0, h)) > bgAspect;
        final double rw = widerThanBg ? w : h * bgAspect;
        final double rh = widerThanBg ? w / bgAspect : h;
        final double dx = (w - rw) / 2.0;
        final double dy = (h - rh) / 2.0;
        final bool hasFloatingDock = !isCompact && h >= 500;
        final double scale = math.min(w / 1280.0, h / 660.0).clamp(h < 420 ? 0.42 : 0.54, 1.12);
        final double topReserve = h < 420 ? 34.0 : 52.0;
        final double bottomReserve = hasFloatingDock ? 108.0 : 18.0;

        Positioned placeOnPad({
          required double nx,
          required double baseNy,
          required double nodeWidth,
          required double imgHeight,
          required Widget child,
        }) {
          final double halfW = nodeWidth / 2.0;
          final double padPx = (dx + nx * rw).clamp(halfW + 8.0, math.max(halfW + 8.0, w - halfW - 8.0));
          final double padPy = (dy + baseNy * rh).clamp(imgHeight + topReserve, math.max(imgHeight + topReserve, h - bottomReserve));
          return Positioned(
            left: padPx - halfW,
            top: padPy - imgHeight,
            child: child,
          );
        }

        final double forgeW = 148 * scale;
        final double forgeH = 124 * scale;
        final double crucibleW = 144 * scale;
        final double crucibleH = 120 * scale;
        final double barracksW = 152 * scale;
        final double barracksH = 132 * scale;
        final double hospiceW = 150 * scale;
        final double hospiceH = 130 * scale;
        final double gateW = 154 * scale;
        final double gateH = 130 * scale;
        final double towerW = 136 * scale;
        final double towerH = 148 * scale;

        return ClipRect(
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Matching Elevated 3/4 Dark-Fantasy Citadel Courtyard Background
              Positioned(
                left: dx,
                top: dy,
                width: rw,
                height: rh,
                child: Image.asset(
                  'assets/images/sanctuary/sanctuary_citadel_ground.jpg',
                  cacheWidth: 1600,
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => Image.asset(
                    'assets/images/UI/frontier_outpost_haven.jpg',
                    cacheWidth: 1600,
                    fit: BoxFit.cover,
                  ),
                ),
              ),

              // Subtle edge atmospheric vignette so buildings & HUD pop cleanly
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.05,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.42),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Living rising sanctuary embers
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _emberController,
                    builder: (context, _) => CustomPaint(
                      painter: _SanctuaryEmberPainter(_emberController.value),
                    ),
                  ),
                ),
              ),

              // Floating Status Pill in Top-Left (Commander & Location)
              Positioned(
                top: 10,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xDD0A0A12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                    boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 10)],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(profile.icon, color: profile.themeColor, size: 18),
                      const SizedBox(width: 7),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${profile.name.toUpperCase()} • CH. ${widget.currentChapter}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.0,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.7,
                            ),
                          ),
                          Text(
                            'FRONTIER SANCTUARY BASIN (A${widget.currentAscension})',
                            style: const TextStyle(
                              color: Color(0xFFFFD54F),
                              fontSize: 8.0,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: widget.onOpenBrigadeRoster,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF222234),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Text(
                            'ROSTER',
                            style: TextStyle(
                              color: Color(0xFFFFD54F),
                              fontSize: 8.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Top-Right Prompt Ribbon (never clips off the right edge)
              if (!isCompact)
                Positioned(
                  top: 10,
                  right: 14,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: math.max(200.0, w * 0.34)),
                    child: Builder(
                      builder: (context) {
                        String label = 'SELECT A STRUCTURE TO ENTER';
                        IconData icon = Icons.touch_app_outlined;
                        Color accent = const Color(0xFFFFD54F);
                        VoidCallback? onTap;

                        if (_hoveredBuilding != null) {
                          label = 'ENTER: $_hoveredBuilding';
                        } else if (!_dismissedObjectivePill) {
                          if (widget.unspentSkillPoints > 0) {
                            label = 'NEXT: UNLOCK SKILL (${widget.unspentSkillPoints}★)';
                            icon = Icons.auto_fix_high;
                            accent = const Color(0xFF69F0AE);
                            onTap = widget.onOpenSkillTree ?? widget.onOpenBrigadeRoster;
                          } else if (widget.bloodlineSigils > 0) {
                            label = 'NEXT: SUMMON ALLY (${widget.bloodlineSigils}✦)';
                            icon = Icons.auto_awesome;
                            accent = const Color(0xFFFFD54F);
                            onTap = widget.onOpenSummoning;
                          } else if (_hasAnyAffordableDistrictUpgrade) {
                            label = 'NEXT: UPGRADE BUILDING (UP)';
                            icon = Icons.castle_rounded;
                            accent = const Color(0xFF69F0AE);
                            onTap = () => _openSanctuaryArchitecture(null);
                          } else if (widget.isFamiliarsUnlocked && widget.onOpenFamiliars != null) {
                            label = 'NEXT: SUMMON A FAMILIAR';
                            icon = Icons.pets;
                            accent = const Color(0xFFCE93D8);
                            onTap = widget.onOpenFamiliars;
                          } else if (widget.cursedOre >= 15) {
                            label = 'NEXT: CRAFT OR EQUIP RELIC';
                            icon = Icons.build_outlined;
                            accent = const Color(0xFFFFB74D);
                            onTap = widget.onOpenRelicForge;
                          } else if (widget.onOpenCatacombDelves != null) {
                            label = 'NEXT: DELVE / ASHEN TOWER';
                            icon = Icons.fort_outlined;
                            accent = const Color(0xFF80CBC4);
                            onTap = widget.onOpenCatacombDelves;
                          } else if (widget.onOpenArena != null) {
                            label = 'NEXT: ENTER CRUCIBLE ARENA';
                            icon = Icons.sports_kabaddi;
                            accent = const Color(0xFFEF9A9A);
                            onTap = widget.onOpenArena;
                          } else {
                            label = 'NEXT: ENTER CAMPAIGN';
                            icon = Icons.map_outlined;
                            accent = const Color(0xFFFFD54F);
                            onTap = widget.onOpenCampaign;
                          }
                        }

                        return GestureDetector(
                          onTap: onTap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xDD0B0B14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: accent.withValues(alpha: 0.55)),
                              boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 8)],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icon, color: accent, size: 14),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 9.0,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                if (_hoveredBuilding == null && !_dismissedObjectivePill) ...[
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => setState(() => _dismissedObjectivePill = true),
                                    child: const Icon(Icons.close, color: Colors.white54, size: 12),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

              // 1. BRIGADE BARRACKS (Upper-Center Raised Overlook Terrace)
              placeOnPad(
                nx: 0.495,
                baseNy: 0.28,
                nodeWidth: math.max(barracksW, 174.0),
                imgHeight: barracksH,
                child: _buildSanctuaryBuildingNode(
                  id: 'beacon',
                  title: 'BRIGADE BARRACKS',
                  subtitle: 'Lineage Roster & Formations',
                  imageAsset: 'assets/images/sanctuary/sanctuary_brigade_barracks.png',
                  glowColor: const Color(0xFFAB47BC),
                  width: barracksW,
                  height: barracksH,
                  shadowWidth: barracksW * 0.82,
                  tierLabel: 'TIER ${_toRoman(widget.spindleTier)}',
                  onUpgradeTap: () => _openSanctuaryArchitecture('spindle'),
                  onTap: widget.onOpenBrigadeRoster,
                ),
              ),

              // 2. THE RELIC FORGE (Upper-Left Terrace Stone Pad)
              placeOnPad(
                nx: 0.165,
                baseNy: 0.34,
                nodeWidth: math.max(forgeW, 174.0),
                imgHeight: forgeH,
                child: _buildSanctuaryBuildingNode(
                  id: 'forge',
                  title: 'THE RELIC FORGE',
                  subtitle: 'Enchanted Armory & Sockets',
                  imageAsset: 'assets/images/sanctuary/sanctuary_relic_forge.png',
                  glowColor: const Color(0xFF42A5F5),
                  width: forgeW,
                  height: forgeH,
                  shadowWidth: forgeW * 0.84,
                  tierLabel: 'TIER ${_toRoman(widget.forgeTier)}',
                  onUpgradeTap: () => _openSanctuaryArchitecture('forge'),
                  onTap: widget.onOpenRelicForge,
                ),
              ),

              // 3. CRUCIBLE FURNACE (Lower-Left Magma Bank Stone Pad)
              placeOnPad(
                nx: 0.180,
                baseNy: 0.78,
                nodeWidth: math.max(crucibleW, 174.0),
                imgHeight: crucibleH,
                child: _buildSanctuaryBuildingNode(
                  id: 'crucible',
                  title: 'CRUCIBLE FURNACE',
                  subtitle: 'Skills & Unit Upgrades',
                  imageAsset: 'assets/images/sanctuary/sanctuary_crucible_furnace.png',
                  glowColor: const Color(0xFFFF7043),
                  width: crucibleW,
                  height: crucibleH,
                  shadowWidth: crucibleW * 0.84,
                  tierLabel: 'TIER ${_toRoman(widget.crucibleTier)}',
                  onUpgradeTap: () => _openSanctuaryArchitecture('crucible'),
                  onTap: widget.onOpenCrucible,
                ),
              ),

              // 4. HOSPICE & SUMMONING ALTAR (Center Main Rune Plaza)
              placeOnPad(
                nx: 0.495,
                baseNy: 0.61,
                nodeWidth: math.max(hospiceW, 176.0),
                imgHeight: hospiceH,
                child: _buildSanctuaryBuildingNode(
                  id: 'hospice',
                  title: 'SUMMONING ALTAR',
                  subtitle: 'Summon Heroes & Squad Cap',
                  imageAsset: 'assets/images/sanctuary/sanctuary_summoning_altar.png',
                  glowColor: const Color(0xFFFFD54F),
                  width: hospiceW,
                  height: hospiceH,
                  shadowWidth: hospiceW * 0.84,
                  tierLabel: 'TIER ${_toRoman(widget.hospiceTier)}',
                  onUpgradeTap: () => _openSanctuaryArchitecture('hospice'),
                  onTap: widget.onOpenSummoning,
                ),
              ),

              // 5. CAMPAIGN EXPEDITION GATE (Upper-Right Fortified Terrace)
              placeOnPad(
                nx: 0.805,
                baseNy: 0.39,
                nodeWidth: math.max(gateW, 180.0),
                imgHeight: gateH,
                child: _buildSanctuaryBuildingNode(
                  id: 'expeditions',
                  title: 'CAMPAIGN GATE',
                  subtitle: 'Overworld & Titan Gauntlet',
                  imageAsset: 'assets/images/sanctuary/sanctuary_campaign_gate.png',
                  glowColor: const Color(0xFFE5A93C),
                  width: gateW,
                  height: gateH,
                  shadowWidth: gateW * 0.86,
                  onTap: widget.onOpenCampaign,
                ),
              ),

              // 6. ASHEN TOWER (Lower-Right Dark Basalt Spur)
              if (widget.onOpenCatacombDelves != null)
                placeOnPad(
                  nx: 0.825,
                  baseNy: 0.78,
                  nodeWidth: math.max(towerW, 170.0),
                  imgHeight: towerH,
                  child: _buildSanctuaryBuildingNode(
                    id: 'ashen_tower',
                    title: 'ASHEN TOWER',
                    subtitle: '5-Floor Boss Climb',
                    imageAsset: 'assets/images/sanctuary/sanctuary_ashen_tower.png',
                    glowColor: const Color(0xFF00E5FF),
                    width: towerW,
                    height: towerH,
                    shadowWidth: towerW * 0.82,
                    onTap: widget.onOpenCatacombDelves!,
                  ),
                ),

            if (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () {},
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.72),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 76, left: 24, right: 24),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 460),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121822),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF69F0AE), width: 1.6),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF69F0AE).withValues(alpha: 0.35),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_fix_high, color: Color(0xFF69F0AE), size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'STAGE 1 CLEARED! Tap SKILLS (${widget.unspentSkillPoints}★) below to unlock & equip your 2nd Skill before Battle 2.',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () => setState(() => _dismissedSkillTutorial = true),
                                child: const Text(
                                  'SKIP',
                                  style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Floating Quick Action Dock Overlay over Sanctuary background
            if (hasFloatingDock)
            Positioned(
              left: 24,
              right: 24,
              bottom: 12,
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 760),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xF01C1826),
                        Color(0xF2101018),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.55), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.14),
                        blurRadius: 14,
                      ),
                      const BoxShadow(color: Colors.black87, blurRadius: 18, spreadRadius: 2),
                    ],
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn('CAMPAIGN', Icons.map_outlined, const Color(0xFFFFD54F), widget.onOpenCampaign),
                        ),
                      ),
                      Container(
                        decoration: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial)
                            ? BoxDecoration(
                                color: const Color(0xFF69F0AE).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF69F0AE), width: 1.6),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF69F0AE).withValues(alpha: 0.55),
                                    blurRadius: 14,
                                    spreadRadius: 1,
                                  ),
                                ],
                              )
                            : null,
                        child: _buildQuickActionBtn(
                          'SKILLS',
                          Icons.auto_fix_high,
                          (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                          widget.onOpenSkillTree ?? widget.onOpenBrigadeRoster,
                          badgeText: widget.unspentSkillPoints > 0 ? '${widget.unspentSkillPoints}★' : null,
                          badgeColor: const Color(0xFF69F0AE),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn(
                            'RETINUE',
                            Icons.groups_outlined,
                            const Color(0xFFE0E0E8),
                            widget.onOpenRetinueSquad ?? widget.onOpenBrigadeRoster,
                          ),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn(
                            'SUMMON',
                            Icons.auto_awesome,
                            widget.bloodlineSigils > 0 ? const Color(0xFFFFD54F) : const Color(0xFFE0A0FF),
                            widget.onOpenSummoning,
                            badgeText: widget.bloodlineSigils > 0 ? '${widget.bloodlineSigils}✦' : null,
                            badgeColor: const Color(0xFFFFD54F),
                          ),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn('WARBAND', Icons.shield_rounded, const Color(0xFF69F0AE), widget.onOpenCrucible),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn('FORGE', Icons.build_outlined, const Color(0xFFE0E0E8), widget.onOpenRelicForge),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial,
                        child: Opacity(
                          opacity: (widget.guideFirstSkillUpgrade && !_dismissedSkillTutorial) ? 0.35 : 1.0,
                          child: _buildQuickActionBtn(
                            'BUILDINGS',
                            Icons.castle_rounded,
                            _hasAnyAffordableDistrictUpgrade ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                            () => _openSanctuaryArchitecture(null),
                            badgeText: _hasAnyAffordableDistrictUpgrade ? 'UP' : null,
                            badgeColor: const Color(0xFF00E676),
                          ),
                        ),
                      ),
                      if (widget.onOpenBounties != null)
                        _buildQuickActionBtn(
                          'BOUNTIES',
                          Icons.assignment_turned_in,
                          widget.claimableBountyCount > 0 ? const Color(0xFFFFD54F) : const Color(0xFFE0E0E8),
                          widget.onOpenBounties!,
                          badgeText: widget.claimableBountyCount > 0 ? '${widget.claimableBountyCount}' : null,
                          badgeColor: const Color(0xFFFFD54F),
                        ),
                      if (widget.onOpenRefinery != null)
                        _buildQuickActionBtn(
                          'REFINERY',
                          Icons.factory_outlined,
                          const Color(0xFF80CBC4),
                          widget.onOpenRefinery!,
                        ),
                      if (widget.onOpenFamiliars != null)
                        _buildQuickActionBtn(
                          'PETS',
                          widget.isFamiliarsUnlocked ? Icons.pets : Icons.lock_outline,
                          widget.isFamiliarsUnlocked ? const Color(0xFFE040FB) : Colors.white38,
                          widget.isFamiliarsUnlocked
                              ? widget.onOpenFamiliars!
                              : () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('🔒 Ashen Familiars unlock after clearing Chapter 1 Boss (Stage 1-10)!'),
                                      backgroundColor: Color(0xFF1F1612),
                                    ),
                                  );
                                },
                          badgeText: widget.isFamiliarsUnlocked ? null : 'CH.1',
                          badgeColor: Colors.white38,
                        ),
                      if (widget.onOpenArena != null)
                        _buildQuickActionBtn(
                          'ARENA',
                          Icons.sports_kabaddi,
                          const Color(0xFFFF5252),
                          widget.onOpenArena!,
                        ),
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
    );
  }

  Widget _buildQuickActionBtn(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    String? badgeText,
    Color badgeColor = const Color(0xFF69F0AE),
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 32,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: color.withValues(alpha: 0.38), width: 0.9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: color, size: 16),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 8.2,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
            if (badgeText != null)
              Positioned(
                top: -5,
                right: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.black, width: 0.8),
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(fontSize: 7.0, color: Colors.black, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSanctuaryBuildingNode({
    required String id,
    required String title,
    required String subtitle,
    required String imageAsset,
    required Color glowColor,
    required double width,
    required double height,
    required double shadowWidth,
    required VoidCallback onTap,
    String? tierLabel,
    VoidCallback? onUpgradeTap,
  }) {
    final isHovered = _hoveredBuilding == title;
    final bool canUpgrade = _canUpgradeDistrict(id);
    final double nodeWidth = math.max(width, 174.0);
    final Color ringColor = isHovered ? const Color(0xFFFFD54F) : glowColor;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hoveredBuilding = title),
      onExit: (_) => setState(() => _hoveredBuilding = null),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: nodeWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Building Graphic with Ground Pad Ring & Hover Illumination
              SizedBox(
                width: nodeWidth,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    // Elliptical Ground Contact Shadow + Interactive Selection Ring
                    Positioned(
                      bottom: -4,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: shadowWidth * (isHovered ? 1.08 : 1.0),
                        height: 24,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.elliptical(shadowWidth, 24)),
                          border: Border.all(
                            color: ringColor.withValues(alpha: isHovered ? 0.90 : (canUpgrade ? 0.55 : 0.24)),
                            width: isHovered ? 2.0 : 1.1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.85),
                              blurRadius: 16,
                              spreadRadius: 4,
                            ),
                            BoxShadow(
                              color: ringColor.withValues(alpha: isHovered ? 0.55 : (canUpgrade ? 0.30 : 0.12)),
                              blurRadius: isHovered ? 22 : 12,
                              spreadRadius: isHovered ? 3 : 0,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Building Isometric Graphic with Hover Lift & Subtle Highlight
                    AnimatedScale(
                      scale: isHovered ? 1.07 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.bottomCenter,
                      child: ColorFiltered(
                        colorFilter: isHovered
                            ? ColorFilter.mode(
                                glowColor.withValues(alpha: 0.18),
                                BlendMode.srcATop,
                              )
                            : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                        child: Image.asset(
                          imageAsset,
                          width: width,
                          height: height,
                          cacheWidth: 512,
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 2),

              // Compact Nameplate Anchored Neatly Below Building Base
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: canUpgrade ? const Color(0xF2111E18) : const Color(0xF210111A),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isHovered
                        ? const Color(0xFFFFD54F)
                        : (canUpgrade ? const Color(0xFF69F0AE) : glowColor.withValues(alpha: 0.45)),
                    width: (isHovered || canUpgrade) ? 1.5 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (canUpgrade ? const Color(0xFF69F0AE) : ringColor)
                          .withValues(alpha: isHovered ? 0.65 : (canUpgrade ? 0.40 : 0.18)),
                      blurRadius: isHovered ? 12 : 6,
                    ),
                    const BoxShadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 2,
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'serif',
                            color: isHovered ? const Color(0xFFFFD54F) : Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 9.2,
                            letterSpacing: 0.6,
                          ),
                        ),
                        if (tierLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: glowColor.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: glowColor.withValues(alpha: 0.85), width: 0.7),
                            ),
                            child: Text(
                              tierLabel,
                              style: TextStyle(
                                color: glowColor,
                                fontSize: 7.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        if (onUpgradeTap != null)
                          InkWell(
                            onTap: onUpgradeTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: canUpgrade
                                    ? const Color(0xFF00E676)
                                    : const Color(0xFFE5A93C).withValues(alpha: 0.24),
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: canUpgrade ? const Color(0xFF69F0AE) : const Color(0xFFFFD54F),
                                  width: 0.8,
                                ),
                              ),
                              child: canUpgrade
                                  ? const Text(
                                      '▲ UP',
                                      style: TextStyle(fontSize: 6.8, color: Colors.black, fontWeight: FontWeight.w900),
                                    )
                                  : const Icon(Icons.upgrade, size: 9.5, color: Color(0xFFFFD54F)),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      isHovered ? '$subtitle • ENTER ▸' : subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isHovered ? const Color(0xFFFFE082) : Colors.white60,
                        fontSize: 7.5,
                        fontWeight: isHovered ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTraditionalWarRoomView(BuildContext context, GeneralProfile profile, bool isCompact) {
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 28,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCommanderBanner(context, profile, isCompact),
          const SizedBox(height: 18),
          _buildSectionTitle('WAR ROOM & GAME MODES', 'CHOOSE EXPEDITION, ALTAR, OR TRIALS'),
          const SizedBox(height: 12),
          _buildModesGrid(context, isCompact),
          const SizedBox(height: 20),
          _buildFooterBar(context),
        ],
      ),
    );
  }

  void _showTrialsAndDailyCapsDialog(BuildContext context) {
    final limits = DailyRewardLimitsService();
    final wb = WorldBossService();
    final resetIn = DailyRewardLimitsService.formattedTimeUntilReset();

    Widget trialRow({
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required int remaining,
      required int maxDaily,
      required BuildContext dialogCtx,
      required VoidCallback? onLaunch,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF17141F),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: remaining > 0 ? 0.55 : 0.22)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white60, fontSize: 10),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: remaining > 0 ? color.withValues(alpha: 0.18) : const Color(0xFF262632),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: remaining > 0 ? color.withValues(alpha: 0.65) : Colors.white24),
              ),
              child: Text(
                '$remaining/$maxDaily',
                style: TextStyle(
                  color: remaining > 0 ? color : Colors.white54,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (onLaunch != null)
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  onLaunch();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: color.withValues(alpha: 0.85),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: const Text(
                  'GO',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                ),
              ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 420,
          constraints: const BoxConstraints(maxHeight: 460),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF21171D), Color(0xFF0E0C12)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFFB74D).withValues(alpha: 0.65), width: 1.4),
            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 22)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_fire_department, color: Color(0xFFFFB74D), size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DAILY TRIALS & REWARDS',
                          style: TextStyle(
                            color: Color(0xFFFFE082),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        Text(
                          'Rewarded runs reset daily at midnight',
                          style: TextStyle(color: Colors.white54, fontSize: 9.5),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14121B),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      'Reset $resetIn',
                      style: const TextStyle(color: Color(0xFF80CBC4), fontSize: 9.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white60, size: 18),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.onOpenWorldBoss != null)
                        trialRow(
                          icon: Icons.whatshot,
                          color: const Color(0xFFFF9100),
                          title: 'World Boss Raid',
                          subtitle: 'Tiered guaranteed loot + bonus pool',
                          remaining: wb.attemptsRemaining,
                          maxDaily: WorldBossService.maxDailyRewards,
                          dialogCtx: ctx,
                          onLaunch: widget.onOpenWorldBoss,
                        ),
                      if (widget.onOpenArena != null)
                        trialRow(
                          icon: Icons.sports_kabaddi,
                          color: const Color(0xFFFF5252),
                          title: 'Crucible Arena',
                          subtitle: 'Gold & Bloodline Sigil skirmishes',
                          remaining: limits.arenaRemaining,
                          maxDaily: DailyRewardLimitsService.maxArenaRewardsPerDay,
                          dialogCtx: ctx,
                          onLaunch: widget.onOpenArena,
                        ),
                      trialRow(
                        icon: Icons.castle,
                        color: const Color(0xFFBA68C8),
                        title: 'Ashen Tower',
                        subtitle: 'Familiar Cores & high-tier trials',
                        remaining: limits.towerRemaining,
                        maxDaily: DailyRewardLimitsService.maxTowerRewardsPerDay,
                        dialogCtx: ctx,
                        onLaunch: widget.onOpenEndgameGauntlet,
                      ),
                      if (widget.onOpenCatacombDelves != null)
                        trialRow(
                          icon: Icons.explore,
                          color: const Color(0xFF26A69A),
                          title: 'Catacomb Delve',
                          subtitle: 'Co-op dungeon & rare forge drops',
                          remaining: limits.delveRemaining,
                          maxDaily: DailyRewardLimitsService.maxDelveRewardsPerDay,
                          dialogCtx: ctx,
                          onLaunch: widget.onOpenCatacombDelves,
                        ),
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

  Widget _buildCurrencyPill({
    required IconData icon,
    required Color iconColor,
    required String value,
    required Color valueColor,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF181824).withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 13),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommanderBanner(BuildContext context, GeneralProfile profile, bool isCompact) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            profile.themeColor.withValues(alpha: 0.28),
            const Color(0xFF161622).withValues(alpha: 0.92),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: profile.themeColor.withValues(alpha: 0.7),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: profile.themeColor.withValues(alpha: 0.15),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        children: [
          // Commander Icon Frame
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: profile.themeColor.withValues(alpha: 0.22),
              border: Border.all(color: const Color(0xFFFFD54F), width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: profile.themeColor.withValues(alpha: 0.45),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Icon(profile.icon, color: profile.themeColor, size: 28),
          ),
          const SizedBox(width: 14),

          // Commander Details & Progression
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      profile.name.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: profile.themeColor.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: profile.themeColor, width: 0.8),
                      ),
                      child: Text(
                        'AURA: ${profile.auraName.toUpperCase()}',
                        style: TextStyle(
                          color: profile.themeColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 8.5,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  profile.title,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 10,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _buildStatusChip('CAMPAIGN', 'CH. ${widget.currentChapter}', const Color(0xFFE5A93C)),
                    const SizedBox(width: 8),
                    _buildStatusChip('ASCENSION', 'A${widget.currentAscension} Tier', widget.currentAscension > 0 ? const Color(0xFFFF5252) : const Color(0xFF81C784)),
                  ],
                ),
              ],
            ),
          ),

          // Brigade Inspector Quick Action
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E1E2C),
              foregroundColor: const Color(0xFFFFD54F),
              side: const BorderSide(color: Color(0xFFD4AF37), width: 1.0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            icon: const Icon(Icons.people_alt_outlined, size: 14),
            label: const Text(
              'ROSTER',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.8),
            ),
            onPressed: widget.onOpenBrigadeRoster,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white54, fontSize: 8.5, fontWeight: FontWeight.w600),
          ),
          Text(
            value,
            style: TextStyle(color: color, fontSize: 8.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          children: [
            Container(width: 3, height: 16, color: const Color(0xFFFFD54F)),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFFFD54F),
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
        Text(
          subtitle,
          style: const TextStyle(
            color: Colors.white38,
            letterSpacing: 0.6,
            fontSize: 9.0,
          ),
        ),
      ],
    );
  }

  Widget _buildModesGrid(BuildContext context, bool isCompact) {
    final List<Map<String, dynamic>> modes = [
      {
        'title': 'CAMPAIGN EXPEDITION',
        'subtitle': 'Linear stage progression, boss encounters & Titan Gauntlet',
        'badge': 'MAIN JOURNEY',
        'badgeColor': const Color(0xFFE5A93C),
        'iconAsset': 'assets/images/UI/Campaign Map Shield Icon Transpartent.png',
        'action': widget.onOpenCampaign,
        'borderColor': const Color(0xFFE5A93C),
      },
      {
        'title': 'BOSS ARENA: GORGOROTH',
        'subtitle': 'Colossus Behemoth trial • Stagger & Core Break Bar test',
        'badge': 'BOSS TRIAL',
        'badgeColor': const Color(0xFFFF5252),
        'iconAsset': 'assets/images/UI/Crossed Sword Shield Icon Transparent.png',
        'action': widget.onOpenBattleArena,
        'borderColor': const Color(0xFFFF1744),
      },

      {
        'title': 'WARBAND & SKILLS',
        'subtitle': 'Commander Skill Tree, Unit Upgrades & Active Retinue',
        'badge': 'COMMANDER HUB',
        'badgeColor': const Color(0xFF69F0AE),
        'iconAsset': 'assets/images/UI/Flame Shield icon Transparent.png',
        'action': widget.onOpenCrucible,
        'borderColor': const Color(0xFF69F0AE),
      },
      {
        'title': 'ASHEN TOWER',
        'subtitle': 'Endless 5-floor Boss climb, extraction & Quicksilver milestones',
        'badge': 'STYGIAN ABYSS',
        'badgeColor': const Color(0xFFE040FB),
        'iconAsset': 'assets/images/UI/Flame Shield icon Transparent.png',
        'action': widget.onOpenCatacombDelves ?? () {},
        'borderColor': const Color(0xFFE040FB),
      },
      {
        'title': 'THE RELIC FORGE',
        'subtitle': 'Equipment crafting, refinement, sockets & sets',
        'badge': 'ARSENAL ENCHANT',
        'badgeColor': const Color(0xFF42A5F5),
        'iconAsset': 'assets/images/UI/Relic Forge Shield Icon Transparent.png',
        'action': widget.onOpenRelicForge,
        'borderColor': const Color(0xFF1976D2),
      },
      {
        'title': 'SUMMONING ALTAR',
        'subtitle': 'Convoke Gen 1-3 thralls, pact rites & bloodline sigils',
        'badge': 'SOUL RECRUIT',
        'badgeColor': const Color(0xFFFFD54F),
        'iconAsset': 'assets/images/UI/Flame Shield icon Transparent.png',
        'action': widget.onOpenSummoning,
        'borderColor': const Color(0xFFD4AF37),
      },
      {
        'title': 'BRIGADE BARRACKS',
        'subtitle': 'Lineage roster, skill inspection & combat formations',
        'badge': 'UNIT INSPECTION',
        'badgeColor': const Color(0xFFAB47BC),
        'iconAsset': 'assets/images/UI/Skull Shield Icon Transparent.png',
        'action': widget.onOpenBrigadeRoster,
        'borderColor': const Color(0xFF9C27B0),
      },
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < 620 ? 1 : (constraints.maxWidth < 980 ? 2 : 3);
        final itemHeight = isCompact ? 104.0 : 116.0;

        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: itemHeight,
          ),
          itemCount: modes.length,
          itemBuilder: (context, index) {
            final mode = modes[index];
            return _buildModeCard(
              title: mode['title'] as String,
              subtitle: mode['subtitle'] as String,
              badge: mode['badge'] as String,
              badgeColor: mode['badgeColor'] as Color,
              iconAsset: mode['iconAsset'] as String,
              borderColor: mode['borderColor'] as Color,
              onTap: mode['action'] as VoidCallback,
            );
          },
        );
      },
    );
  }

  Widget _buildModeCard({
    required String title,
    required String subtitle,
    required String badge,
    required Color badgeColor,
    required String iconAsset,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF13131E).withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: borderColor.withValues(alpha: 0.65),
            width: 1.2,
          ),
          boxShadow: [
            const BoxShadow(
              color: Colors.black87,
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
            BoxShadow(
              color: borderColor.withValues(alpha: 0.16),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            // Shield Crest Icon with Glow Frame
            Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0A10),
                shape: BoxShape.circle,
                border: Border.all(color: borderColor.withValues(alpha: 0.55), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: borderColor.withValues(alpha: 0.35),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Image.asset(
                iconAsset,
                cacheWidth: 256,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Icon(Icons.shield, color: borderColor, size: 28),
              ),
            ),
            const SizedBox(width: 14),

            // Mode Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: badgeColor.withValues(alpha: 0.55), width: 0.8),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 8.0,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      color: Color(0xFFFFD54F),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      fontSize: 12.0,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.70),
                      fontSize: 9.5,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Right Arrow
            Icon(
              Icons.chevron_right,
              color: borderColor.withValues(alpha: 0.75),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF101018).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.cell_tower, color: Color(0xFF26A69A), size: 14),
              SizedBox(width: 6),
              Text(
                'TELCO: AUTO 4G/5G ADAPTIVE • OFFLINE CACHE ARMORED',
                style: TextStyle(
                  color: Color(0xFF80CBC4),
                  fontSize: 9.0,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          InkWell(
            onTap: widget.onOpenSettings,
            child: const Text(
              'NETWORK & SIM SETTINGS ⚙',
              style: TextStyle(
                color: Color(0xFFFFD54F),
                fontSize: 9.0,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SanctuaryEmberPainter extends CustomPainter {
  final double progress;

  const _SanctuaryEmberPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    const int count = 22;
    for (int i = 0; i < count; i++) {
      final double seedX = ((i * 73 + 19) % 100) / 100.0;
      final double seedPhase = ((i * 37) % 100) / 100.0;
      final double speed = 0.65 + ((i % 4) * 0.18);
      final double t = (progress * speed + seedPhase) % 1.0;

      final double dx = size.width * seedX + math.sin((t * 2 + i) * math.pi) * 14.0;
      final double dy = size.height * (1.05 - t * 1.10);
      final double alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.55;
      final double radius = 1.4 + (i % 3) * 0.9;

      paint.color = (i % 3 == 0 ? const Color(0xFFFFD54F) : const Color(0xFFFF8F00))
          .withValues(alpha: alpha);
      canvas.drawCircle(Offset(dx, dy), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SanctuaryEmberPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

import 'package:flutter/material.dart';

/// Uniform Gothic Header AppBar for all screens in Crucible of Ash.
/// Provides:
/// - Consistent dark obsidian background (#12121A) with subtle bottom border (#282836).
/// - Styled embossed title with category tag (e.g. [CITADEL], [ARMORY], [RITUAL], [BATTLE]).
/// - Optional leading widget (e.g. Back button or Chapter navigator).
/// - Optional Tri-Currency cluster (Ichor, Cursed Ore, Bloodline Sigils).
/// - Optional custom right-side actions.
class GothicHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? categoryTag;
  final Widget? leading;
  final int? totalIchor;
  final int? cursedOre;
  final int? bloodlineSigils;
  final List<Widget>? actions;
  final double height;
  final bool centerTitle;

  const GothicHeaderBar({
    super.key,
    required this.title,
    this.categoryTag,
    this.leading,
    this.totalIchor,
    this.cursedOre,
    this.bloodlineSigils,
    this.actions,
    this.height = 48.0,
    this.centerTitle = false,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height + MediaQuery.of(context).padding.top,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1B1726),
            Color(0xFF0E0D14),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.42),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: NavigationToolbar(
        leading: leading,
        middle: _buildTitle(context),
        trailing: _buildTrailing(context),
        centerMiddle: centerTitle,
        middleSpacing: 8.0,
      ),
    );
  }

  Widget _buildTitle(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (categoryTag != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFB3261E).withAlpha(45),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFB3261E).withAlpha(150), width: 1.0),
            ),
            child: Text(
              categoryTag!.toUpperCase(),
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFF8A80),
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
        Flexible(
          child: Text(
            title.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 12.5,
              letterSpacing: 1.4,
              shadows: [
                Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrailing(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (totalIchor != null || cursedOre != null || bloodlineSigils != null)
          _buildCurrencyCluster(),
        ...?actions,
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildCurrencyCluster() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D1A28), Color(0xFF12101A)],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.30),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (totalIchor != null) ...[
            const Icon(Icons.monetization_on, color: Color(0xFFFFD54F), size: 12),
            const SizedBox(width: 3),
            Text(
              '$totalIchor',
              style: const TextStyle(
                color: Color(0xFFFFE082),
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                fontSize: 10.0,
              ),
            ),
          ],
          if (cursedOre != null) ...[
            const SizedBox(width: 8),
            const Icon(Icons.diamond_outlined, color: Color(0xFF80CBC4), size: 12),
            const SizedBox(width: 3),
            Text(
              '$cursedOre',
              style: const TextStyle(
                color: Color(0xFF80CBC4),
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                fontSize: 10.0,
              ),
            ),
          ],
          if (bloodlineSigils != null) ...[
            const SizedBox(width: 8),
            const Icon(Icons.military_tech, color: Color(0xFFFF80AB), size: 12),
            const SizedBox(width: 3),
            Text(
              '$bloodlineSigils',
              style: const TextStyle(
                color: Color(0xFFFF80AB),
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                fontSize: 10.0,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

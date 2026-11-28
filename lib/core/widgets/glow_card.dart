import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Dark card with a glowing orange edge and a warm light in the bottom
/// right corner (Phase 22 look). [accent] tints the edge and the glow, for
/// example red for "Out of stock".
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.accent = AppColors.actionPrimary,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin = EdgeInsets.zero,
    this.strong = false,
  });

  final Widget child;
  final Color accent;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  /// Brighter glow for the main card on a screen.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.cardAll,
          border: Border.all(
            color: accent.withValues(alpha: strong ? 0.9 : 0.65),
            width: strong ? 1.5 : 1.2,
          ),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E140B), Color(0xFF0C0806)],
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: strong ? 0.35 : 0.22),
              blurRadius: strong ? 24 : 16,
              spreadRadius: -6,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadius.cardAll,
          child: Stack(
            children: [
              // The warm "light" in the corner.
              Positioned(
                right: -60,
                bottom: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 220,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: strong ? 0.45 : 0.3),
                          accent.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  splashColor: accent.withValues(alpha: 0.15),
                  highlightColor: accent.withValues(alpha: 0.08),
                  child: Padding(padding: padding, child: child),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

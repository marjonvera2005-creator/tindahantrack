import 'package:flutter/material.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';

import '../constants/app_strings.dart';
import '../utils/date_formats.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum SyncIndicator { backedUp, offline, syncing, problem }

/// Small status pill for the green Home app bar (see HomeSyncChip for the
/// version connected to SyncService).
class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({
    super.key,
    required this.indicator,
    this.pendingCount = 0,
    this.lastBackedUpAt,
    this.onTap,
    this.label,
    this.iconOnly = false,
  });

  /// Shows just the icon (the text is still read by screen readers), so
  /// the store name has room when there is nothing to worry about.
  final bool iconOnly;

  final SyncIndicator indicator;
  final int pendingCount;
  final DateTime? lastBackedUpAt;
  final VoidCallback? onTap;

  /// Replaces the standard text (for example "5 waiting").
  final String? label;

  String _label() =>
      label ??
      switch (indicator) {
        SyncIndicator.backedUp =>
          lastBackedUpAt == null
              ? AppStrings.syncBackedUpPrefix
              : '${AppStrings.syncBackedUpPrefix} '
                    '${AppDateFormats.time.format(lastBackedUpAt!)}',
        SyncIndicator.offline => AppStrings.syncOffline(pendingCount),
        SyncIndicator.syncing => AppStrings.syncSyncing,
        SyncIndicator.problem => AppStrings.syncProblem,
      };

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor) = switch (indicator) {
      SyncIndicator.backedUp => (AppIcons.cloudCheck, AppColors.onHeader),
      SyncIndicator.offline => (AppIcons.cloudSlash, AppColors.onHeader),
      SyncIndicator.syncing => (AppIcons.arrowsClockwise, AppColors.onHeader),
      SyncIndicator.problem => (AppIcons.warning, AppColors.mustard500),
    };

    return Semantics(
      button: onTap != null,
      label: _label(),
      excludeSemantics: true,
      child: Material(
        color: const Color(0x1FFFFFFF), // white at 12%
        shape: StadiumBorder(
          side: BorderSide(
            color: indicator == SyncIndicator.problem
                ? AppColors.mustard500
                : const Color(0x33FFFFFF),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: iconOnly ? AppSpacing.sm : AppSpacing.md,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: iconColor),
                  if (!iconOnly) ...[
                    const SizedBox(width: AppSpacing.xs + 2),
                    Flexible(
                      child: Text(
                        _label(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.label.copyWith(
                          fontSize: 13,
                          color: AppColors.onHeader,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

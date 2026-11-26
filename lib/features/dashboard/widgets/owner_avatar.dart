import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app_services.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/product_query.dart';
import '../../../providers/session_provider.dart';
import '../../../services/product_image_store.dart';
import '../providers/dashboard_provider.dart';

/// The owner's photo in the Home bar with the selling streak as a small
/// flame badge. Tap to open the profile sheet (streak + change photo).
/// The photo stays on this phone only.
class OwnerAvatar extends StatefulWidget {
  const OwnerAvatar({super.key});

  @override
  State<OwnerAvatar> createState() => _OwnerAvatarState();
}

enum _PhotoAction { camera, gallery, remove }

class _OwnerAvatarState extends State<OwnerAvatar> {
  String? _path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final path =
        await context.read<SessionProvider>().session.settings.ownerPhotoPath();
    // A restored backup may point to a photo from another phone.
    final exists = path != null && await File(path).exists();
    if (mounted) setState(() => _path = exists ? path : null);
  }

  Future<void> _openProfile(SalesStreak streak) async {
    final storeName = context.read<SessionProvider>().settings?.storeName ?? '';
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _ProfileSheet(
        photoPath: _path,
        storeName: storeName,
        streak: streak,
      ),
    );
    if (action == null || !mounted) return;
    await _changePhoto(action);
  }

  Future<void> _changePhoto(_PhotoAction action) async {
    final images = context.read<AppServices>().imageStore;
    final settings = context.read<SessionProvider>().session.settings;
    final messenger = ScaffoldMessenger.of(context);
    final old = _path;
    try {
      String? next;
      if (action != _PhotoAction.remove) {
        next = await images.pick(
          fromCamera: action == _PhotoAction.camera,
          folder: ProductImageStore.ownerFolder,
        );
        if (next == null) return; // cancelled
      }
      await settings.setOwnerPhotoPath(next);
      await images.delete(old);
      if (mounted) setState(() => _path = next);
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.photoFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final streak =
        context.watch<DashboardProvider>().data?.streak ??
        const SalesStreak.none();
    return Semantics(
      button: true,
      label: '${AppStrings.ownerPhoto}. ${AppStrings.streakTitle(streak.current)}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: () => _openProfile(streak),
        radius: 28,
        child: Center(
          child: SizedBox(
            width: 52,
            height: 48,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 4,
                  top: 2,
                  child: _Photo(
                    path: _path,
                    radius: 20,
                    ring: streak.current > 0,
                  ),
                ),
                if (streak.current > 0)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: _FlameBadge(days: streak.current),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round photo, or a person icon when there is none. [ring] draws the
/// mustard "streak alive" ring.
class _Photo extends StatelessWidget {
  const _Photo({required this.path, required this.radius, this.ring = false});

  final String? path;
  final double radius;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final p = path;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ring ? AppColors.mustard500 : AppColors.onHeaderMuted,
      ),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: AppColors.mustard100,
        foregroundImage: p == null ? null : FileImage(File(p)),
        child: Icon(
          Icons.person,
          color: AppColors.green700,
          size: radius * 1.2,
        ),
      ),
    );
  }
}

class _FlameBadge extends StatelessWidget {
  const _FlameBadge({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 1, 6, 1),
      decoration: BoxDecoration(
        color: AppColors.mustard500,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.bgHeader, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department,
            size: 13,
            color: AppColors.orange700,
          ),
          Text(
            days > 99 ? '99+' : '$days',
            style: AppTypography.caption.copyWith(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: AppColors.green900,
            ),
          ),
        ],
      ),
    );
  }
}

/// Profile: big photo, the streak, and photo options.
class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({
    required this.photoPath,
    required this.storeName,
    required this.streak,
  });

  final String? photoPath;
  final String storeName;
  final SalesStreak streak;

  @override
  Widget build(BuildContext context) {
    final s = streak;
    final alive = s.current > 0;
    final message = s.soldToday
        ? AppStrings.streakDoneToday
        : alive
        ? AppStrings.streakKeepItUp
        : AppStrings.streakStart;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _Photo(path: photoPath, radius: 48, ring: alive),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Material(
                    color: AppColors.green700,
                    shape: const CircleBorder(
                      side: BorderSide(color: AppColors.surface, width: 3),
                    ),
                    child: IconButton(
                      tooltip: AppStrings.choosePhoto,
                      iconSize: 18,
                      color: AppColors.onHeader,
                      icon: const Icon(Icons.photo_camera_outlined),
                      onPressed: () =>
                          Navigator.pop(context, _PhotoAction.gallery),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              storeName,
              textAlign: TextAlign.center,
              style: AppTypography.title,
            ),
            const SizedBox(height: AppSpacing.lg),
            // Streak
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: alive
                      ? const [AppColors.mustard100, AppColors.warmWhite]
                      : const [AppColors.green50, AppColors.warmWhite],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: alive ? AppColors.mustard500 : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department,
                    size: 48,
                    color: alive ? AppColors.orange600 : AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.streakTitle(s.current),
                          style: AppTypography.heading,
                        ),
                        const SizedBox(height: 2),
                        Text(message, style: AppTypography.body),
                        if (s.best > 1) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            AppStrings.streakBest(s.best),
                            style: AppTypography.caption,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              AppStrings.ownerPhotoHint,
              textAlign: TextAlign.center,
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.xs),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(AppStrings.takePhoto),
              onTap: () => Navigator.pop(context, _PhotoAction.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(AppStrings.choosePhoto),
              onTap: () => Navigator.pop(context, _PhotoAction.gallery),
            ),
            if (photoPath != null)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                ),
                title: Text(AppStrings.removePhoto),
                onTap: () => Navigator.pop(context, _PhotoAction.remove),
              ),
          ],
        ),
      ),
    );
  }
}

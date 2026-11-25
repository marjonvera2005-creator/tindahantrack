import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app_services.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../providers/session_provider.dart';
import '../../../services/local_notification_service.dart';

/// Explains stock alerts before Android's own permission prompt
/// (Android 13+). Shown once per owner, after store setup and the PIN offer.
class NotificationPermissionScreen extends StatefulWidget {
  const NotificationPermissionScreen({super.key});

  @override
  State<NotificationPermissionScreen> createState() =>
      _NotificationPermissionScreenState();
}

class _NotificationPermissionScreenState
    extends State<NotificationPermissionScreen> {
  bool _asking = false;

  Future<void> _allow() async {
    setState(() => _asking = true);
    final session = context.read<SessionProvider>();
    try {
      await context.read<AppServices>().notifications.requestPermission();
    } catch (e, s) {
      logNotificationError(e, s);
    }
    // Allowed or not, the step is done; Settings can change it later.
    await session.finishNotificationPrompt();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.mustard100,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.bellActive,
                  size: 36,
                  color: AppColors.green700,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Semantics(
                header: true,
                child: Text(
                  AppStrings.permissionTitle,
                  style: AppTypography.title,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(AppStrings.permissionMessage, style: AppTypography.body),
              const SizedBox(height: AppSpacing.md),
              Text(
                AppStrings.permissionDetail,
                style: AppTypography.body.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(flex: 2),
              AppButton.primary(
                label: AppStrings.allowNotifications,
                icon: AppIcons.bell,
                isLoading: _asking,
                onPressed: _allow,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(
                label: AppStrings.notNow,
                expand: true,
                large: true,
                onPressed: _asking
                    ? null
                    : () => context
                          .read<SessionProvider>()
                          .finishNotificationPrompt(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

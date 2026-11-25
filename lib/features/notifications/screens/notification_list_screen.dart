import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../models/app_notification.dart';
import '../../../models/enums.dart';
import '../../../providers/session_provider.dart';
import '../../products/screens/product_detail_screen.dart';
import '../providers/notification_providers.dart';

/// N01: low-stock and out-of-stock alerts, newest first (from the bell on
/// Home). Tapping a row marks it read and opens the product.
class NotificationListScreen extends StatelessWidget {
  const NotificationListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          NotificationListProvider(ctx.read<SessionProvider>().session),
      child: const _NotificationListView(),
    );
  }
}

class _NotificationListView extends StatelessWidget {
  const _NotificationListView();

  Future<void> _markAll(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await context.read<SessionProvider>().session.notifications.markAllRead();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(AppStrings.allMarkedRead)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationListProvider>();
    final hasUnread = provider.data?.any((n) => !n.isRead) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.notificationsTitle),
        actions: [
          if (hasUnread)
            // An icon keeps the bar from overflowing with large fonts.
            IconButton(
              tooltip: AppStrings.markAllRead,
              color: AppColors.onHeader,
              icon: const Icon(Icons.done_all),
              onPressed: () => _markAll(context),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: LoadView<List<AppNotification>>(
        provider: provider,
        errorMessage: AppStrings.loadAlertsFailed,
        skeleton: const SkeletonList(),
        builder: (context, items) {
          if (items.isEmpty) {
            return EmptyState(
              icon: AppIcons.bell,
              title: AppStrings.noAlertsTitle,
              message: AppStrings.noAlertsMessage,
            );
          }
          final now = DateTime.now();
          return RefreshIndicator(
            onRefresh: provider.reload,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(
                indent: AppSpacing.screen + 40 + AppSpacing.md,
              ),
              itemBuilder: (context, i) =>
                  NotificationRow(notification: items[i], now: now),
            ),
          );
        },
      ),
    );
  }
}

/// One alert: colored icon, message, time, and a dot while unread.
class NotificationRow extends StatelessWidget {
  const NotificationRow({
    super.key,
    required this.notification,
    required this.now,
  });

  final AppNotification notification;
  final DateTime now;

  Future<void> _open(BuildContext context) async {
    final session = context.read<SessionProvider>().session;
    final navigator = Navigator.of(context);
    await session.notifications.markRead(notification.id);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(productId: notification.productId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final out = n.type == NotificationType.outOfStock;
    final unread = !n.isRead;

    return Semantics(
      button: true,
      label: unread ? AppStrings.unreadLabel : null,
      child: InkWell(
        onTap: () => _open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.listRow),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: out ? AppColors.dangerTint : AppColors.warningTint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    out ? AppIcons.xCircle : AppIcons.warning,
                    size: AppSizes.iconSmall,
                    color: out ? AppColors.danger : AppColors.warning,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.message,
                        style: unread
                            ? AppTypography.bodyStrong
                            : AppTypography.body,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppDates.relative(n.createdAt, now),
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                SizedBox(
                  width: 10,
                  child: unread
                      ? Container(
                          key: const ValueKey('unread-dot'),
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: AppColors.mustard500,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

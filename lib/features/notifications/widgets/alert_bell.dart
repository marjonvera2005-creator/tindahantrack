import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../providers/session_provider.dart';
import '../providers/notification_providers.dart';
import '../screens/notification_list_screen.dart';

/// Bell on the Home app bar with the number of unread stock alerts.
class AlertBell extends StatelessWidget {
  const AlertBell({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          UnreadAlertsProvider(ctx.read<SessionProvider>().session),
      child: Consumer<UnreadAlertsProvider>(
        builder: (context, p, _) {
          final unread = p.data ?? 0;
          return IconButton(
            tooltip: unread == 0
                ? AppStrings.openAlerts
                : AppStrings.unreadAlerts(unread),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationListScreen(),
              ),
            ),
            icon: Badge(
              isLabelVisible: unread > 0,
              backgroundColor: AppColors.mustard500,
              textColor: AppColors.green900,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(AppIcons.bell),
            ),
          );
        },
      ),
    );
  }
}

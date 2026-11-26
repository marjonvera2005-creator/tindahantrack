import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../providers/session_provider.dart';
import '../../../sync/sync_service.dart';
import '../screens/sync_backup_screen.dart';

/// The Home app bar pill, connected to SyncService. Tap for Sync & Backup.
class HomeSyncChip extends StatelessWidget {
  const HomeSyncChip({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.read<SessionProvider>().session.sync;
    if (!sync.enabled) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final (indicator, label) = _look(sync);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SyncStatusChip(
            indicator: indicator,
            pendingCount: sync.waiting,
            lastBackedUpAt: sync.lastBackup?.toLocal(),
            label: label,
            // All good: a quiet cloud-check icon; words only when the
            // owner should notice something.
            iconOnly: indicator == SyncIndicator.backedUp && label == null,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SyncBackupScreen()),
            ),
          ),
        );
      },
    );
  }

  static (SyncIndicator, String?) _look(SyncService s) {
    if (s.needsSignIn) return (SyncIndicator.problem, AppStrings.syncSignIn);
    if (s.hasProblems) return (SyncIndicator.problem, null);
    if (s.syncing) return (SyncIndicator.syncing, null);
    if (!s.online) return (SyncIndicator.offline, null);
    if (s.waiting > 0) {
      return (SyncIndicator.syncing, AppStrings.syncWaitingShort(s.waiting));
    }
    return (SyncIndicator.backedUp, null);
  }
}

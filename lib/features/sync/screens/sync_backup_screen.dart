import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app_services.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../models/enums.dart';
import '../../../providers/session_provider.dart';
import '../../../services/auth_service.dart';
import '../../../services/backup_service.dart';
import '../../../sync/sync_service.dart';
import '../../../sync/sync_store.dart';

/// Sync & Backup (section 5.8): status, Sync now, sign in again, and the
/// rows that need the owner's attention.
class SyncBackupScreen extends StatefulWidget {
  const SyncBackupScreen({super.key});

  @override
  State<SyncBackupScreen> createState() => _SyncBackupScreenState();
}

class _SyncBackupScreenState extends State<SyncBackupScreen> {
  late final SyncService _sync = context.read<SessionProvider>().session.sync;
  List<FailedRow> _failed = const [];
  List<SyncConflict> _conflicts = const [];
  int _seenProblems = -1;

  @override
  void initState() {
    super.initState();
    _sync.addListener(_onSync);
    _loadProblems();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSync);
    super.dispose();
  }

  void _onSync() {
    final n = _sync.failed + _sync.conflicts;
    if (n != _seenProblems) _loadProblems();
  }

  Future<void> _loadProblems() async {
    _seenProblems = _sync.failed + _sync.conflicts;
    final failed = await _sync.failedRows();
    final conflicts = await _sync.openConflicts();
    if (!mounted) return;
    setState(() {
      _failed = failed;
      _conflicts = conflicts;
    });
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _syncNow() async {
    final outcome = await _sync.sync(manual: true);
    if (!mounted) return;
    switch (outcome) {
      case SyncOutcome.done:
        _say(AppStrings.syncDoneMessage);
      case SyncOutcome.offline:
        _say(AppStrings.syncOfflineMessage);
      case SyncOutcome.signInNeeded ||
          SyncOutcome.disabled ||
          SyncOutcome.busy:
        break;
    }
    await _loadProblems();
  }

  Future<void> _signInAgain() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _SignInAgainDialog(),
    );
    if (ok == true) _sync.signedInAgain();
  }

  bool _backingUp = false;

  Future<void> _saveBackup() async {
    final session = context.read<SessionProvider>().session;
    final backups = context.read<AppServices>().backups;
    setState(() => _backingUp = true);
    try {
      final file = await backups.create(session.database);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          subject: AppStrings.backupShareSubject,
        ),
      );
    } catch (_) {
      if (mounted) _say(AppStrings.backupFailed);
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _restoreBackup() async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.restoreWarningTitle,
      message: AppStrings.restoreWarningMessage,
      confirmLabel: AppStrings.chooseFile,
      isDanger: true,
    );
    if (!ok || !mounted) return;
    final backups = context.read<AppServices>().backups;
    final sessions = context.read<SessionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty || !mounted) return;
    setState(() => _backingUp = true);
    String path;
    try {
      path = await backups.copyPicked(picked.first.readAsByteStream());
    } catch (_) {
      if (mounted) setState(() => _backingUp = false);
      _say(AppStrings.restoreFailed);
      return;
    }
    final problem = await backups.check(path, sessions.session.ownerId);
    if (problem != null) {
      if (mounted) setState(() => _backingUp = false);
      _say(_problemText(problem));
      return;
    }
    // Every open screen uses the current data, so close them first.
    navigator.popUntil((r) => r.isFirst);
    try {
      final result = await sessions.restoreFromFile(path, backups);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              result == null ? AppStrings.restoreSuccess : _problemText(result),
            ),
          ),
        );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.restoreFailed)),
      );
    }
  }

  static String _problemText(BackupProblem p) => switch (p) {
    BackupProblem.notBackup => AppStrings.restoreNotBackup,
    BackupProblem.tooNew => AppStrings.restoreTooNew,
    BackupProblem.wrongAccount => AppStrings.restoreWrongAccount,
  };

  Future<void> _resolve(SyncConflict c, {required bool keepPhone}) async {
    if (keepPhone) {
      await _sync.keepLocal(c);
    } else {
      await _sync.keepRemote(c);
    }
    if (!mounted) return;
    _say(AppStrings.conflictResolved);
    await _loadProblems();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.syncTitle)),
      body: ListenableBuilder(
        listenable: _sync,
        builder: (context, _) {
          final s = _sync;
          final last = s.lastBackup;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            s.online ? AppIcons.cloudCheck : AppIcons.cloudSlash,
                            color: s.online
                                ? AppColors.successText
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              s.online
                                  ? AppStrings.statusOnline
                                  : AppStrings.statusOffline,
                              style: AppTypography.bodyStrong,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        last == null
                            ? AppStrings.neverBackedUp
                            : AppStrings.lastBackedUp(
                                AppDates.relative(last, DateTime.now()),
                              ),
                        style: AppTypography.body,
                      ),
                      Text(
                        s.waiting == 0
                            ? AppStrings.allBackedUp
                            : AppStrings.waitingToBackUp(s.waiting),
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppButton.primary(
                        label: AppStrings.syncNow,
                        icon: AppIcons.arrowsClockwise,
                        large: false,
                        isLoading: s.syncing,
                        onPressed: s.online && !s.needsSignIn ? _syncNow : null,
                      ),
                      if (!s.online) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Center(
                          child: Text(
                            AppStrings.noInternetNow,
                            style: AppTypography.caption,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (s.needsSignIn) ...[
                const SizedBox(height: AppSpacing.md),
                Card(
                  color: AppColors.warningTint,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.signInAgainTitle,
                          style: AppTypography.heading,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          AppStrings.signInAgainMessage,
                          style: AppTypography.body,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton.secondary(
                          label: AppStrings.signInAgain,
                          icon: Icons.login,
                          onPressed: _signInAgain,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_conflicts.isNotEmpty) ...[
                _SectionTitle(AppStrings.conflictsTitle),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    AppStrings.conflictHint,
                    style: AppTypography.caption,
                  ),
                ),
                for (final c in _conflicts)
                  _ConflictCard(
                    conflict: c,
                    onKeepPhone: () => _resolve(c, keepPhone: true),
                    onKeepCloud: () => _resolve(c, keepPhone: false),
                  ),
              ],
              if (_failed.isNotEmpty) ...[
                _SectionTitle(AppStrings.problemsTitle),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    AppStrings.failedRowsHint,
                    style: AppTypography.caption,
                  ),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final f in _failed)
                        ListTile(
                          leading: const Icon(
                            AppIcons.warningCircle,
                            color: AppColors.warning,
                          ),
                          title: Text(
                            AppStrings.failedRowLabel(
                              AppStrings.tableKind(f.table.name),
                              f.label,
                            ),
                          ),
                          subtitle: Text(
                            f.error,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              ListenableBuilder(
                listenable: context.read<SessionProvider>().session.sync,
                builder: (context, _) {
                  final missing = context
                      .read<SessionProvider>()
                      .session
                      .sync
                      .tablesNotSetUp;
                  if (missing.isEmpty) return const SizedBox.shrink();
                  return Card(
                    color: AppColors.warningTint,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        AppStrings.syncNotSetUp,
                        style: AppTypography.body.copyWith(
                          color: AppColors.warningText,
                        ),
                      ),
                    ),
                  );
                },
              ),
              _SectionTitle(AppStrings.backupFileTitle),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppStrings.backupFileHint,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton.secondary(
                        label: AppStrings.saveBackup,
                        icon: Icons.save_alt_outlined,
                        isLoading: _backingUp,
                        onPressed: _saveBackup,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.text(
                        label: AppStrings.restoreBackup,
                        icon: Icons.settings_backup_restore,
                        expand: true,
                        onPressed: _backingUp ? null : _restoreBackup,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(AppStrings.syncExplain, style: AppTypography.caption),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: AppSpacing.section,
      bottom: AppSpacing.xs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTypography.label.copyWith(color: AppColors.textSecondary),
      ),
    ),
  );
}

/// Phone and cloud side by side, with the two choices.
class _ConflictCard extends StatelessWidget {
  const _ConflictCard({
    required this.conflict,
    required this.onKeepPhone,
    required this.onKeepCloud,
  });

  final SyncConflict conflict;
  final VoidCallback onKeepPhone;
  final VoidCallback onKeepCloud;

  static String _title(SyncConflict c) {
    final r = c.local;
    final name = switch (c.table.name) {
      'settings' => r['store_name'],
      'sales' => r['transaction_no'],
      'notifications' => r['message'],
      _ => r['name'],
    };
    return AppStrings.failedRowLabel(
      AppStrings.tableKind(c.table.name),
      '${name ?? ''}',
    );
  }

  /// The few values an owner can compare.
  static List<String> _facts(SyncConflict c, Map<String, Object?> r) {
    int? n(String k) => (r[k] as num?)?.toInt();
    switch (c.table.name) {
      case 'products':
        final unitCode = r['unit'] as String?;
        final unit = unitCode == null ? null : ProductUnit.fromCode(unitCode);
        final stock = n('stock_qty_milli');
        final price = n('selling_price_centavos');
        return [
          '${r['name'] ?? ''}',
          if (stock != null && unit != null) Quantity.format(stock, unit),
          if (price != null) Money.format(price),
        ];
      case 'settings':
        return ['${r['store_name'] ?? ''}'];
      case 'categories':
        return [
          '${r['name'] ?? ''}',
          if (r['deleted_at'] != null) 'Deleted',
        ];
      case 'notifications':
        final read = r['is_read'];
        return [read == true || read == 1 ? 'Read' : 'Unread'];
      default:
        return ['${r['status'] ?? ''}'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = conflict;
    Widget side(String title, List<String> facts) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: AppRadius.controlAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTypography.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final f in facts) Text(f, style: AppTypography.body),
          ],
        ),
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_title(c), style: AppTypography.bodyStrong),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                side(AppStrings.onThisPhone, _facts(c, c.local)),
                const SizedBox(width: AppSpacing.sm),
                side(AppStrings.inTheCloud, _facts(c, c.remote)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton.primary(
              label: AppStrings.keepPhone,
              large: false,
              onPressed: onKeepPhone,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.secondary(
              label: AppStrings.keepCloud,
              onPressed: onKeepCloud,
            ),
          ],
        ),
      ),
    );
  }
}

/// Re-enter the password when the cloud session expired.
class _SignInAgainDialog extends StatefulWidget {
  const _SignInAgainDialog();

  @override
  State<_SignInAgainDialog> createState() => _SignInAgainDialogState();
}

class _SignInAgainDialogState extends State<_SignInAgainDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = context.read<SessionProvider>().session;
    final auth = context.read<AppServices>().authService;
    setState(() {
      _busy = true;
      _error = null;
    });
    final outcome = await auth.signIn(session.owner.email, _password.text);
    if (!mounted) return;
    if (outcome is AuthSuccess) {
      if (outcome.owner.userId != session.ownerId) {
        await auth.signOut();
        setState(() {
          _busy = false;
          _error = AppStrings.signInWrongAccount;
        });
        return;
      }
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = AppStrings.signInFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final email = context.read<SessionProvider>().session.owner.email;
    return AlertDialog(
      title: Text(AppStrings.signInAgain),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(email, style: AppTypography.bodyStrong),
          const SizedBox(height: AppSpacing.md),
          FieldShell(
            label: AppStrings.passwordLabel,
            errorText: _error,
            child: TextField(
              controller: _password,
              obscureText: true,
              autofocus: true,
              decoration: appInputDecoration(hasError: _error != null),
              onSubmitted: (_) => _submit(),
            ),
          ),
        ],
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        AppButton.primary(
          label: AppStrings.signInAgain,
          expand: false,
          large: false,
          isLoading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}

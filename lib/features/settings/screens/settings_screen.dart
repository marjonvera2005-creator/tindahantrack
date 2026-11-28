import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shell/app_shell.dart';
import '../../../services/language_store.dart';
import '../../../app_services.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../providers/app_lock_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../services/local_notification_service.dart';
import '../../authentication/screens/pin_setup_screen.dart';
import '../../customers/screens/customers_screen.dart';
import '../../products/screens/import_products_screen.dart';
import '../../products/screens/product_list_screen.dart';
import '../../staff/screens/staff_screen.dart';
import '../../sync/screens/sync_backup_screen.dart';
import 'change_password_screen.dart';
import 'component_gallery_screen.dart';

/// Settings tab. Phase 10 adds backup settings.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _removePin(BuildContext context) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.removePinConfirmTitle,
      message: AppStrings.removePinConfirmMessage,
      confirmLabel: AppStrings.removePinButton,
      isDanger: true,
    );
    if (!ok || !context.mounted) return;
    await context.read<AppLockProvider>().removePin();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(AppStrings.pinRemoved)));
  }

  Future<void> _signOut(BuildContext context) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.signOutConfirmTitle,
      message: AppStrings.signOutConfirmMessage,
      confirmLabel: AppStrings.signOut,
      isDanger: true,
    );
    if (!ok || !context.mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    await context.read<AuthProvider>().signOut();
  }

  void _openPinSetup(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const PinSetupScreen(mode: PinSetupMode.settings),
      ),
    );
  }

  Future<void> _editStoreName(BuildContext context, String current) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _StoreNameDialog(initial: current),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppStrings.storeNameSaved)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final hasPin = context.select<AppLockProvider, bool>((l) => l.hasPin);
    final storeName = context.select<SessionProvider, String>(
      (s) => s.settings?.storeName ?? '',
    );

    return Scaffold(
      appBar: AppBar(
        leading: const TabBackButton(),
        title: Text(AppStrings.navSettings),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          _GroupTitle(AppStrings.settingsStore),
          _Group(
            children: [
              ListTile(
                leading: const Icon(AppIcons.storefront),
                title: Text(storeName),
                subtitle: Text(AppStrings.editStoreName),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editStoreName(context, storeName),
              ),
              const _QuickSaleTile(),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(AppStrings.utangTitle),
                subtitle: Text(AppStrings.utangSettingsSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CustomersScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add),
                title: Text(AppStrings.importTitle),
                subtitle: Text(AppStrings.importSettingsSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ImportProductsScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(AppStrings.archivedProductsTitle),
                subtitle: Text(AppStrings.trashSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProductListScreen(archived: true),
                  ),
                ),
              ),
            ],
          ),

          _GroupTitle(AppStrings.settingsNotifications),
          const _NotificationSettings(),

          _GroupTitle(AppStrings.languageTitle),
          RadioGroup<AppLanguage>(
            groupValue: AppStrings.language.value,
            onChanged: (v) {
              if (v == null) return;
              LanguageStore(context.read<AppServices>().keyValueStore).set(v);
            },
            child: _Group(
              children: [
                for (final lang in AppLanguage.values)
                  RadioListTile<AppLanguage>(
                    value: lang,
                    title: Text(
                      lang == AppLanguage.english
                          ? AppStrings.languageEnglish
                          : AppStrings.languageTaglish,
                    ),
                  ),
              ],
            ),
          ),
          _GroupTitle(AppStrings.settingsSecurity),
          _Group(
            children: [
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(hasPin ? AppStrings.changePin : AppStrings.setPin),
                subtitle: Text(
                  hasPin ? AppStrings.pinOnSubtitle : AppStrings.pinOffSubtitle,
                ),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => _openPinSetup(context),
              ),
              if (hasPin)
                ListTile(
                  leading: const Icon(Icons.lock_open_outlined),
                  title: Text(AppStrings.removePinButton),
                  onTap: () => _removePin(context),
                ),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(AppStrings.staffTitle),
                subtitle: Text(AppStrings.staffSettingsSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const StaffScreen()),
                ),
              ),
            ],
          ),

          _GroupTitle(AppStrings.settingsAccount),
          _Group(
            children: [
              ListTile(
                leading: const Icon(AppIcons.arrowsClockwise),
                title: Text(AppStrings.syncTitle),
                subtitle: Text(AppStrings.syncSettingsSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SyncBackupScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: Icon(
                  auth.hasCloudSession
                      ? AppIcons.cloudCheck
                      : AppIcons.cloudSlash,
                ),
                title: Text(auth.owner?.email ?? ''),
                subtitle: Text(
                  auth.hasCloudSession
                      ? AppStrings.cloudConnected
                      : AppStrings.cloudWaiting,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: Text(AppStrings.changePasswordTitle),
                subtitle: Text(AppStrings.changePasswordSubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.danger),
                title: Text(
                  AppStrings.signOut,
                  style: AppTypography.bodyStrong.copyWith(
                    color: AppColors.dangerText,
                  ),
                ),
                onTap: () => _signOut(context),
              ),
            ],
          ),

          _GroupTitle(AppStrings.settingsDeveloper),
          _Group(
            children: [
              ListTile(
                leading: const Icon(AppIcons.palette),
                title: Text(AppStrings.galleryTitle),
                subtitle: Text(AppStrings.gallerySubtitle),
                trailing: const Icon(AppIcons.caretRight),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ComponentGalleryScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}

/// Low/out-of-stock pop-up switches and the Android permission status.
/// The status is checked again when the owner comes back from phone
/// settings.
/// Quick sale on/off (this phone only).
class _QuickSaleTile extends StatefulWidget {
  const _QuickSaleTile();

  @override
  State<_QuickSaleTile> createState() => _QuickSaleTileState();
}

class _QuickSaleTileState extends State<_QuickSaleTile> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    context.read<SessionProvider>().session.settings.quickSale().then((on) {
      if (mounted) setState(() => _on = on);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      secondary: const Icon(Icons.bolt_outlined),
      title: Text(AppStrings.quickSaleTitle),
      subtitle: Text(AppStrings.quickSaleSubtitle),
      value: _on ?? false,
      onChanged: _on == null
          ? null
          : (v) async {
              setState(() => _on = v);
              await context
                  .read<SessionProvider>()
                  .session
                  .settings
                  .setQuickSale(v);
            },
    );
  }
}

class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();

  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings>
    with WidgetsBindingObserver {
  bool? _allowed;

  LocalNotificationService get _notifier =>
      context.read<AppServices>().notifications;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    bool allowed;
    try {
      allowed = await _notifier.areEnabled();
    } catch (_) {
      allowed = true;
    }
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _fixPermission() async {
    try {
      // Android shows its prompt only if it was never refused; otherwise
      // the owner turns it on in phone settings.
      if (!await _notifier.requestPermission()) {
        await _notifier.openSettings();
      }
    } catch (e, s) {
      logNotificationError(e, s);
    }
    await _checkPermission();
  }

  Future<void> _save({bool? low, bool? out}) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await context
        .read<SessionProvider>()
        .session
        .settings
        .setAlertPreferences(notifyLowStock: low, notifyOutOfStock: out);
    if (!result.isOk) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppStrings.alertPrefSaveFailed)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final low = context.select<SessionProvider, bool>(
      (s) => s.settings?.notifyLowStock ?? true,
    );
    final out = context.select<SessionProvider, bool>(
      (s) => s.settings?.notifyOutOfStock ?? true,
    );
    final allowed = _allowed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Group(
          children: [
            SwitchListTile(
              secondary: const Icon(AppIcons.warning),
              title: Text(AppStrings.lowStockAlerts),
              subtitle: Text(AppStrings.lowStockAlertsHint),
              value: low,
              onChanged: (v) => _save(low: v),
            ),
            SwitchListTile(
              secondary: const Icon(AppIcons.xCircle),
              title: Text(AppStrings.outOfStockAlerts),
              subtitle: Text(AppStrings.outOfStockAlertsHint),
              value: out,
              onChanged: (v) => _save(out: v),
            ),
            ListTile(
              leading: Icon(
                allowed == false ? AppIcons.bellOff : AppIcons.bell,
                color: allowed == false ? AppColors.danger : null,
              ),
              title: Text(AppStrings.notificationPermission),
              subtitle: Text(
                switch (allowed) {
                  null => AppStrings.permissionChecking,
                  true => AppStrings.permissionAllowed,
                  false => AppStrings.permissionBlocked,
                },
                style: allowed == false
                    ? const TextStyle(color: AppColors.dangerText)
                    : null,
              ),
              trailing: allowed == false
                  ? const Icon(AppIcons.caretRight)
                  : null,
              onTap: allowed == false ? _fixPermission : null,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            0,
          ),
          child: Text(AppStrings.alertsHistoryNote, style: AppTypography.caption),
        ),
      ],
    );
  }
}

class _StoreNameDialog extends StatefulWidget {
  const _StoreNameDialog({required this.initial});

  final String initial;

  @override
  State<_StoreNameDialog> createState() => _StoreNameDialogState();
}

class _StoreNameDialogState extends State<_StoreNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    final problem = AppStrings.storeNameError(text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await context
        .read<SessionProvider>()
        .session
        .settings
        .renameStore(text);
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = AppStrings.storeSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppStrings.editStoreName),
      content: FieldShell(
        label: AppStrings.storeNameLabel,
        errorText: _error,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: AppConstants.storeNameMax,
          textCapitalization: TextCapitalization.words,
          decoration: appInputDecoration(
            hasError: _error != null,
          ).copyWith(counterText: ''),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        ),
        AppButton.primary(
          label: AppStrings.save,
          expand: false,
          large: false,
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.sm,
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
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: AppSpacing.screenPadding,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: AppSpacing.screen),
            children[i],
          ],
        ],
      ),
    );
  }
}

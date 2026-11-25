import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../core/utils/result.dart';
import '../../../providers/session_provider.dart';
import '../../../sync/sync_service.dart';

/// Store information (S03). Saved on the phone; uploaded later by sync.
class StoreSetupScreen extends StatefulWidget {
  const StoreSetupScreen({super.key});

  @override
  State<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends State<StoreSetupScreen> {
  final _name = TextEditingController();
  bool _attempted = false;
  bool _saving = false;
  String? _saveError;

  /// A new phone first looks for a store saved in the cloud.
  bool _checking = false;
  bool _couldNotCheck = false;

  @override
  void initState() {
    super.initState();
    _checkCloud();
  }

  Future<void> _checkCloud() async {
    final sync = context.read<SessionProvider>().session.sync;
    if (!sync.enabled) return;
    setState(() {
      _checking = true;
      _couldNotCheck = false;
    });
    final outcome = await sync.restore();
    if (!mounted) return;
    // When a store was restored, the settings change moves the app on.
    setState(() {
      _checking = false;
      _couldNotCheck = outcome == RestoreOutcome.offline ||
          outcome == RestoreOutcome.signInNeeded;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _nameError {
    if (_saveError != null) return _saveError;
    if (!_attempted) return null;
    return AppStrings.storeNameError(_name.text);
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _saveError = null;
    });
    if (_nameError != null) return;
    setState(() => _saving = true);
    final result = await context.read<SessionProvider>().createStore(
      _name.text,
    );
    if (!mounted) return;
    // On success the root screen moves on by itself.
    if (result is Err) {
      setState(() {
        _saving = false;
        _saveError = AppStrings.storeSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppLogo(size: 88),
                  SizedBox(height: AppSpacing.xxl),
                  CircularProgressIndicator(),
                  SizedBox(height: AppSpacing.lg),
                  Text(
                    AppStrings.restoreChecking,
                    textAlign: TextAlign.center,
                    style: AppTypography.body,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.storeSetupTitle),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: AppLogo(size: 88),
            ),
            const SizedBox(height: AppSpacing.xxl),
            Text(
              AppStrings.storeSetupHeading,
              style: AppTypography.title,
            ),
            if (_couldNotCheck) ...[
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  color: AppColors.warningTint,
                  borderRadius: AppRadius.controlAll,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.restoreOfflineNote,
                      style: AppTypography.body,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton.text(
                      label: AppStrings.checkAgain,
                      icon: AppIcons.arrowsClockwise,
                      onPressed: _checkCloud,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            FieldShell(
              label: AppStrings.storeNameLabel,
              isRequired: true,
              helperText: AppStrings.storeNameHelper,
              errorText: _nameError,
              child: TextField(
                controller: _name,
                autofocus: true,
                maxLength: AppConstants.storeNameMax,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: appInputDecoration(
                  hasError: _nameError != null,
                  hintText: AppStrings.storeNameHint,
                ).copyWith(counterText: ''),
                onChanged: (_) {
                  if (_attempted || _saveError != null) {
                    setState(() => _saveError = null);
                  }
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(height: AppSpacing.xxxl),
            AppButton.primary(
              label: AppStrings.continueButton,
              isLoading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../providers/app_lock_provider.dart';
import '../widgets/pin_pad.dart';

enum PinSetupMode {
  /// Shown once after sign-in: offers a PIN with a "Skip for now" option.
  onboarding,

  /// Opened from Settings to set or change the PIN.
  settings,
}

enum _Step { offer, choose, confirm }

/// Optional app PIN (S04).
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key, required this.mode});

  final PinSetupMode mode;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  late _Step _step = widget.mode == PinSetupMode.onboarding
      ? _Step.offer
      : _Step.choose;
  int _length = 4;
  String? _firstPin;
  String? _error;
  bool _saving = false;

  Future<void> _onPin(String pin) async {
    if (_step == _Step.choose) {
      setState(() {
        _firstPin = pin;
        _error = null;
        _step = _Step.confirm;
      });
      return;
    }
    if (pin != _firstPin) {
      setState(() {
        _error = AppStrings.pinsDontMatch;
        _firstPin = null;
        _step = _Step.choose;
      });
      return;
    }

    setState(() => _saving = true);
    final lock = context.read<AppLockProvider>();
    await lock.setPin(pin);
    if (!mounted) return;
    if (widget.mode == PinSetupMode.settings) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppStrings.pinSaved)));
      Navigator.of(context).pop();
    }
    // Onboarding: the root screen moves on by itself once the PIN is saved.
  }

  @override
  Widget build(BuildContext context) {
    final isOnboarding = widget.mode == PinSetupMode.onboarding;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.setPin),
        automaticallyImplyLeading: !isOnboarding || _step != _Step.offer,
        leading: isOnboarding && _step != _Step.offer
            ? BackButton(
                onPressed: () => setState(() {
                  _step = _Step.offer;
                  _error = null;
                }),
              )
            : null,
      ),
      body: SafeArea(child: _step == _Step.offer ? _buildOffer() : _buildPad()),
    );
  }

  Widget _buildOffer() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.green50,
                borderRadius: AppRadius.cardAll,
              ),
              child: const Icon(
                Icons.lock_outline,
                size: 32,
                color: AppColors.green700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(AppStrings.pinOfferTitle, style: AppTypography.title),
          const SizedBox(height: AppSpacing.md),
          Text(
            AppStrings.pinOfferMessage,
            style: AppTypography.body.copyWith(color: AppColors.textSecondary),
          ),
          const Spacer(flex: 2),
          AppButton.primary(
            label: AppStrings.setPin,
            onPressed: () => setState(() => _step = _Step.choose),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton.text(
            label: AppStrings.skipForNow,
            expand: true,
            large: true,
            onPressed: () => context.read<AppLockProvider>().skipOffer(),
          ),
        ],
      ),
    );
  }

  Widget _buildPad() {
    final title = _step == _Step.choose
        ? AppStrings.enterNewPin
        : AppStrings.confirmNewPin;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        children: [
          Text(
            title,
            style: AppTypography.heading,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          if (_step == _Step.choose)
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 4, label: Text(AppStrings.pinDigits4)),
                ButtonSegment(value: 6, label: Text(AppStrings.pinDigits6)),
              ],
              selected: {_length},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _length = s.first),
            ),
          SizedBox(
            height: 48,
            child: Center(
              child: _error == null
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          AppIcons.warningCircle,
                          size: 18,
                          color: AppColors.dangerText,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          _error!,
                          style: AppTypography.label.copyWith(
                            color: AppColors.dangerText,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xxxl),
              child: CircularProgressIndicator(),
            )
          else
            PinPad(
              key: ValueKey('$_step-$_length'),
              length: _length,
              onCompleted: _onPin,
            ),
        ],
      ),
    );
  }
}

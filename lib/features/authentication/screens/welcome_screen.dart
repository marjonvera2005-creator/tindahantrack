import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_logo.dart';
import 'auth_screen.dart';

/// First screen on a new phone (S01).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _open(BuildContext context, AuthMode mode) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => AuthScreen(mode: mode)));
  }

  @override
  Widget build(BuildContext context) {
    // White status bar icons over the green half.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 6,
              child: ColoredBox(
                color: AppColors.bgHeader,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final logo = (constraints.maxHeight - 96).clamp(
                          120.0,
                          240.0,
                        );
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppLogo(size: logo),
                            const SizedBox(height: AppSpacing.xl),
                            Text(
                              AppStrings.welcomeTagline,
                              textAlign: TextAlign.center,
                              style: AppTypography.body.copyWith(
                                color: AppColors.onHeader,
                                fontSize: 18,
                                height: 26 / 18,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AppButton.primary(
                        label: AppStrings.getStarted,
                        onPressed: () => _open(context, AuthMode.createAccount),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton.secondary(
                        label: AppStrings.haveAccount,
                        large: true,
                        onPressed: () => _open(context, AuthMode.signIn),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

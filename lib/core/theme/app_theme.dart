import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Builds the app's single theme: black and orange (Phase 22).
/// [light] keeps its name so callers don't change.
abstract final class AppTheme {
  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.green700,
      onPrimary: AppColors.green900,
      primaryContainer: AppColors.green50,
      onPrimaryContainer: AppColors.green900,
      secondary: AppColors.mustard500,
      onSecondary: AppColors.green900,
      secondaryContainer: AppColors.mustard100,
      onSecondaryContainer: AppColors.green900,
      error: AppColors.red600,
      onError: AppColors.white,
      errorContainer: AppColors.red50,
      onErrorContainer: AppColors.red600,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.black,
      surfaceContainerLow: AppColors.night,
      surfaceContainer: AppColors.night,
      surfaceContainerHigh: AppColors.nightRaised,
      surfaceContainerHighest: AppColors.nightRaised,
      outline: AppColors.ink600,
      outlineVariant: AppColors.line200,
      shadow: AppColors.shadow,
      // Stops Material 3 from tinting raised surfaces green.
      surfaceTint: Colors.transparent,
    );

    final textTheme = AppTypography.textTheme();

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadius.controlAll,
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      // New screens slide in from the right, and a swipe from the left
      // edge goes back. Phones with animations off skip the motion.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      colorScheme: colorScheme,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.bgApp,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,

      appBarTheme: const AppBarThemeData(
        backgroundColor: AppColors.bgHeader,
        foregroundColor: AppColors.onHeader,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: AppSpacing.screen,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 22,
          height: 28 / 22,
          fontWeight: FontWeight.w700,
          color: AppColors.onHeader,
        ),
        iconTheme: IconThemeData(color: AppColors.onHeader, size: 24),
        actionsIconTheme: IconThemeData(color: AppColors.onHeader, size: 24),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.bgHeader,
        indicatorColor: AppColors.actionPrimary,
        surfaceTintColor: Colors.transparent,
        indicatorShape: const StadiumBorder(),
        height: AppSizes.navBarHeight,
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppSizes.icon,
            color: states.contains(WidgetState.selected)
                ? AppColors.onActionPrimary
                : AppColors.onHeaderMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 13,
            height: 18 / 13,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.onHeader
                : AppColors.onHeaderMuted,
          ),
        ),
      ),

      // Dark cards with a thin glowing orange edge.
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 6,
        shadowColor: AppColors.glow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
          side: BorderSide(color: Color(0xAAFF8A1A), width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle: AppTypography.body.copyWith(color: AppColors.textSecondary),
        prefixStyle: AppTypography.body,
        suffixStyle: AppTypography.body.copyWith(
          color: AppColors.textSecondary,
        ),
        border: inputBorder(AppColors.border),
        enabledBorder: inputBorder(AppColors.border),
        focusedBorder: inputBorder(AppColors.green700, 2),
        errorBorder: inputBorder(AppColors.danger, 1.5),
        focusedErrorBorder: inputBorder(AppColors.danger, 2),
        disabledBorder: inputBorder(AppColors.border),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.actionPrimary,
          foregroundColor: AppColors.onActionPrimary,
          disabledBackgroundColor: AppColors.disabledFill,
          disabledForegroundColor: AppColors.disabledText,
          elevation: 4,
          shadowColor: AppColors.glow,
          minimumSize: const Size(64, AppSizes.buttonLarge),
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.controlAll,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.actionSecondary,
          minimumSize: const Size(64, AppSizes.buttonMedium),
          textStyle: AppTypography.button,
          side: const BorderSide(color: AppColors.actionSecondary, width: 1.5),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.controlAll,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.actionSecondary,
          minimumSize: const Size(48, AppSizes.touchTarget),
          textStyle: AppTypography.button,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.controlAll,
          ),
        ),
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.actionPrimary,
        foregroundColor: AppColors.onActionPrimary,
        elevation: 6,
        highlightElevation: 8,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        extendedTextStyle: AppTypography.button,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.selectedTint,
        disabledColor: AppColors.disabledFill,
        side: const BorderSide(color: AppColors.border),
        shape: const StadiumBorder(),
        labelStyle: AppTypography.label,
        secondaryLabelStyle: AppTypography.label,
        checkmarkColor: AppColors.onActionPrimary,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        showCheckmark: false,
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
          textStyle: const WidgetStatePropertyAll(AppTypography.label),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.border),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.selectedTint
                : AppColors.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.onActionPrimary
                : AppColors.textPrimary,
          ),
        ),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        elevation: 8,
        modalElevation: 8,
        shadowColor: AppColors.shadow,
        showDragHandle: true,
        dragHandleColor: AppColors.border,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
        clipBehavior: Clip.antiAlias,
      ),

      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
        elevation: 8,
        shadowColor: AppColors.shadow,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        titleTextStyle: AppTypography.heading,
        contentTextStyle: AppTypography.body,
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.nightRaised,
        contentTextStyle: AppTypography.body.copyWith(color: AppColors.white),
        actionTextColor: AppColors.mustard500,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.controlAll),
        insetPadding: const EdgeInsets.all(AppSpacing.screen),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),

      listTileTheme: const ListTileThemeData(
        minVerticalPadding: AppSpacing.md,
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        iconColor: AppColors.green700,
        titleTextStyle: AppTypography.bodyStrong,
        subtitleTextStyle: AppTypography.caption,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.green700,
        linearTrackColor: AppColors.green50,
      ),

      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.green700,
        selectionColor: AppColors.mustard100,
        selectionHandleColor: AppColors.green700,
      ),

      iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 24),

      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.nightRaised,
        surfaceTintColor: Colors.transparent,
        textStyle: AppTypography.body,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: AppColors.border),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.onActionPrimary
              : AppColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.actionPrimary
              : AppColors.disabledFill,
        ),
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.actionPrimary
              : AppColors.textSecondary,
        ),
      ),

      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}

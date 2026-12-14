import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lb_tokens.dart';

/// Builds the app's [ThemeData] from the LinkBank tokens, so Material widgets
/// (buttons, fields, dialogs, snack bars, menus …) get the design without
/// per-call styling.
abstract final class LbTheme {
  /// Status and navigation bars over the blush app pages.
  static const SystemUiOverlayStyle pageOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark, // Android
    statusBarBrightness: Brightness.light, // iOS
    systemNavigationBarColor: LbColors.page,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  /// Status and navigation bars around a website (shell chrome is Midnight).
  static const SystemUiOverlayStyle shellOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: LbColors.midnight,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: LbColors.violet,
          brightness: Brightness.light,
        ).copyWith(
          primary: LbColors.violet,
          onPrimary: LbColors.cream,
          secondary: LbColors.mauve,
          onSecondary: LbColors.card,
          tertiary: LbColors.plum,
          surface: LbColors.card,
          onSurface: LbColors.text,
          onSurfaceVariant: LbColors.textSecondary,
          surfaceContainerHighest: LbColors.segmentTrack,
          outline: LbColors.outline,
          outlineVariant: LbColors.hairline,
          error: LbColors.danger,
          onError: LbColors.card,
          errorContainer: LbColors.dangerBg,
          onErrorContainer: LbColors.danger,
          scrim: LbColors.scrim,
        );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LbRadius.md),
    );
    const buttonSize = Size(LbSize.touch, LbSize.button);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 18);

    OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(LbRadius.md),
      borderSide: width == 0
          ? BorderSide.none
          : BorderSide(color: color, width: width),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      fontFamily: LbFonts.body,
      scaffoldBackgroundColor: LbColors.page,
      canvasColor: LbColors.page,
      dividerColor: LbColors.hairline,
      focusColor: LbColors.violet.withValues(alpha: 0.12),
      hoverColor: LbColors.violet.withValues(alpha: 0.05),
      splashColor: LbColors.mauve.withValues(alpha: 0.12),
      highlightColor: Colors.transparent,
      textTheme: TextTheme(
        headlineSmall: LbType.title,
        titleLarge: LbType.section,
        titleMedium: LbType.sheetTitle,
        bodyLarge: LbType.input,
        bodyMedium: LbType.body,
        bodySmall: LbType.caption,
        labelLarge: LbType.button,
        labelMedium: LbType.chip,
        labelSmall: LbType.tiny,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: LbColors.page,
        foregroundColor: LbColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: pageOverlay,
        titleTextStyle: LbType.wordmark,
      ),
      iconTheme: const IconThemeData(color: LbColors.text, size: 22),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LbColors.violet,
          foregroundColor: LbColors.cream,
          disabledBackgroundColor: LbColors.violet.withValues(alpha: 0.4),
          disabledForegroundColor: LbColors.cream.withValues(alpha: 0.8),
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          textStyle: LbType.button,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: LbColors.card,
          foregroundColor: LbColors.text,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: buttonShape,
          side: const BorderSide(color: LbColors.outline),
          textStyle: LbType.button.copyWith(fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: LbColors.mauve,
          minimumSize: buttonSize,
          padding: const EdgeInsets.symmetric(horizontal: LbSpace.sm),
          shape: buttonShape,
          textStyle: LbType.button,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: LbColors.violet,
        foregroundColor: LbColors.cream,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        extendedTextStyle: LbType.button.copyWith(fontSize: 16),
        shape: const StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LbColors.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        hintStyle: LbType.input.copyWith(color: LbColors.textMuted),
        labelStyle: LbType.label,
        floatingLabelBehavior: FloatingLabelBehavior.never,
        errorStyle: LbType.caption.copyWith(color: LbColors.danger),
        prefixIconColor: LbColors.textMuted,
        suffixIconColor: LbColors.text,
        border: field(LbColors.card, 0),
        enabledBorder: field(LbColors.card, 0),
        focusedBorder: field(LbColors.mauve, 1.5),
        errorBorder: field(LbColors.danger, 1.5),
        focusedErrorBorder: field(LbColors.danger, 1.5),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: LbColors.mauve,
        selectionColor: LbColors.rose.withValues(alpha: 0.6),
        selectionHandleColor: LbColors.mauve,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: LbColors.mauve,
        linearTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(LbColors.card),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? LbColors.mauve
              : LbColors.switchOff,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: LbColors.page,
        surfaceTintColor: Colors.transparent,
        barrierColor: LbColors.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LbRadius.xxl),
        ),
        titleTextStyle: LbType.sheetTitle,
        contentTextStyle: LbType.body.copyWith(
          color: LbColors.textSecondary,
          height: 1.5,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: LbColors.page,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: LbColors.scrim,
        dragHandleColor: LbColors.sheetHandle,
        dragHandleSize: const Size(36, 5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(LbRadius.xl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: LbColors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: LbColors.midnight.withValues(alpha: 0.3),
        textStyle: LbType.body,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LbRadius.lg),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: LbColors.midnight,
        contentTextStyle: LbType.body.copyWith(color: LbColors.cream),
        actionTextColor: LbColors.rose,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LbRadius.lg),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: LbColors.midnight,
          borderRadius: BorderRadius.circular(LbRadius.sm),
        ),
        textStyle: LbType.caption.copyWith(color: LbColors.cream),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: LbColors.text,
        textColor: LbColors.text,
        titleTextStyle: LbType.body,
        subtitleTextStyle: LbType.caption,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LbRadius.lg),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/download_progress_event.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static final ThemeData dark = _build(AppColors.dark);
  static final ThemeData light = _build(AppColors.light);

  static ThemeData _build(AppColors c) {
    final scheme = ColorScheme(
      brightness: c.brightness,
      primary: c.text,
      onPrimary: c.background,
      primaryContainer: c.raised,
      onPrimaryContainer: c.text,
      secondary: c.cyan,
      onSecondary: c.background,
      secondaryContainer: c.line,
      onSecondaryContainer: c.text,
      tertiary: c.amber,
      onTertiary: c.background,
      error: c.red,
      onError: c.background,
      surface: c.background,
      onSurface: c.text,
      onSurfaceVariant: c.muted,
      surfaceContainerLowest: c.background,
      surfaceContainerLow: c.raised,
      surfaceContainer: c.raised,
      surfaceContainerHigh: c.raised,
      surfaceContainerHighest: c.line,
      outline: c.muted,
      outlineVariant: c.line,
      inverseSurface: c.text,
      onInverseSurface: c.background,
      inversePrimary: c.background,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      colorScheme: scheme,
      fontFamily: 'Rubik',
      scaffoldBackgroundColor: c.background,
      // The default one draws a cloud of sparkles, too much for old phones.
      splashFactory: InkRipple.splashFactory,
      extensions: [c],
    );
    final icons = c.brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    final buttonShape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    const buttonText = TextStyle(
      fontFamily: 'Rubik',
      fontSize: 16,
      fontWeight: FontWeight.w500,
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    const buttonSize = Size(48, 52);

    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: icons,
          statusBarBrightness: c.brightness,
          systemNavigationBarColor: c.background,
          systemNavigationBarIconBrightness: icons,
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Rubik',
          color: c.text,
          fontSize: 20,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.raised,
        hintStyle: TextStyle(color: c.muted),
        labelStyle: TextStyle(color: c.muted),
        floatingLabelStyle: TextStyle(color: c.text),
        border: fieldBorder(c.raised),
        enabledBorder: fieldBorder(c.raised),
        disabledBorder: fieldBorder(c.raised),
        focusedBorder: fieldBorder(c.text, 2),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.text,
          foregroundColor: c.background,
          disabledBackgroundColor: c.line,
          disabledForegroundColor: c.muted,
          padding: buttonPadding,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          side: BorderSide(color: c.line, width: 1.5),
          padding: buttonPadding,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.text,
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          textStyle: buttonText.copyWith(fontSize: 15),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: const CircleBorder(),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? BorderSide.none
              : BorderSide(color: c.muted, width: 2),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.text : c.muted,
        ),
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: c.text, linearTrackColor: c.line),
      listTileTheme: ListTileThemeData(
        iconColor: c.text,
        textColor: c.text,
        titleTextStyle: TextStyle(
          fontFamily: 'Rubik',
          fontSize: 16,
          color: c.text,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: 'Rubik',
          fontSize: 14,
          height: 1.35,
          color: c.muted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.text,
        contentTextStyle: TextStyle(
          fontFamily: 'Rubik',
          fontSize: 15,
          height: 1.35,
          color: c.background,
        ),
        actionTextColor: c.background,
        behavior: SnackBarBehavior.floating,
        shape: buttonShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.raised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          fontFamily: 'Rubik',
          fontSize: 20,
          fontWeight: FontWeight.w500,
          color: c.text,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Rubik',
          fontSize: 15,
          height: 1.45,
          color: c.muted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.raised,
        dragHandleColor: c.muted,
        // On a tablet it would else be as wide as the screen.
        constraints: const BoxConstraints(maxWidth: 560),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  static Color statusColor(AppColors colors, DownloadStatus status) =>
      switch (status) {
        DownloadStatus.completed || DownloadStatus.queueFinished => colors.text,
        DownloadStatus.downloading => colors.cyan,
        DownloadStatus.error => colors.red,
        DownloadStatus.skipped ||
        DownloadStatus.waitingNetwork ||
        DownloadStatus.paused =>
          colors.amber,
        DownloadStatus.cancelled || DownloadStatus.queued => colors.muted,
      };
}

import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Identidade compartilhada pelos três produtos, sem fontes externas.
class AppTheme {
  static const radius = 20.0;
  static ThemeData build({
    Brightness brightness = Brightness.light,
    bool administrative = false,
    bool citizen = false,
  }) {
    final dark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xFF91D795) : AppColors.primary,
          onPrimary: AppColors.navy,
          secondary: dark ? const Color(0xFFAEC6E8) : AppColors.blueDark,
          surface: dark ? const Color(0xFF152438) : AppColors.surface,
          onSurface: dark ? AppColors.textLight : AppColors.textDark,
          error: dark ? const Color(0xFFFFB4AB) : AppColors.error,
        );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(administrative ? 12 : radius),
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final button = FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        fontFamily: administrative || citizen ? 'Roboto' : null,
      ),
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      primaryColor: scheme.primary,
      scaffoldBackgroundColor: dark ? AppColors.navyDark : AppColors.background,
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: administrative ? scheme.surface : AppColors.navy,
        foregroundColor: administrative ? scheme.onSurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: !administrative,
        titleTextStyle: TextStyle(
          fontFamily: citizen ? 'Roboto' : null,
          color: administrative ? scheme.onSurface : Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: border(scheme.outlineVariant),
        enabledBorder: border(scheme.outlineVariant),
        focusedBorder: border(AppColors.blueDark, 2),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: button.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: .12)
                : scheme.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: .38)
                : scheme.onPrimary,
          ),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: administrative
              ? (dark ? AppColors.textLight : AppColors.blueDark)
              : citizen
              ? (dark ? AppColors.textLight : AppColors.operationalGreenDark)
              : null,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: administrative
              ? (dark ? AppColors.textLight : AppColors.blueDark)
              : citizen
              ? (dark ? AppColors.textLight : AppColors.operationalGreenDark)
              : null,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primary.withValues(alpha: .12),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.navy,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      dataTableTheme: administrative
          ? DataTableThemeData(
              headingRowColor: WidgetStatePropertyAll(
                dark ? const Color(0xFF1E3A5F) : const Color(0xFFE9F3FA),
              ),
              headingTextStyle: TextStyle(
                color: scheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              dataTextStyle: TextStyle(color: scheme.onSurface, fontSize: 13),
              horizontalMargin: 16,
              columnSpacing: 24,
              dividerThickness: .6,
              dataRowMinHeight: 64,
              dataRowMaxHeight: 96,
            )
          : base.dataTableTheme,
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lapakpindah/core/theme/app_colors.dart';
import 'package:lapakpindah/core/theme/app_spacing.dart';

class AppTheme {
  AppTheme._();

  static final TextTheme _textTheme = GoogleFonts.plusJakartaSansTextTheme(
    const TextTheme(

      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 34 / 28,
        letterSpacing: -0.7,
        color: AppColors.textPrimary,
      ),

      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 30 / 24,
        letterSpacing: -0.6,
        color: AppColors.textPrimary,
      ),

      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 26 / 20,
        color: AppColors.textPrimary,
      ),

      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 24 / 18,
        letterSpacing: -0.45,
        color: AppColors.textPrimary,
      ),

      titleSmall: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 20 / 15,
        color: AppColors.textPrimary,
      ),

      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 20 / 16,
        color: AppColors.textPrimary,
      ),

      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        color: AppColors.textSecondary,
      ),

      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 16 / 12,
        color: AppColors.textSecondary,
      ),

      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 18 / 13,
        color: AppColors.textPrimary,
      ),

      labelMedium: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 14 / 11,
        color: AppColors.textSecondary,
      ),

      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 14 / 11,
        color: AppColors.textSecondary,
      ),
    ),
  );

  static final ColorScheme _colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    onPrimary: AppColors.onPrimary,
    primaryContainer: AppColors.primarySoft,
    onPrimaryContainer: AppColors.primaryDark,
    surface: AppColors.surfaceCard,
    onSurface: AppColors.textPrimary,
    onSurfaceVariant: AppColors.textSecondary,
    surfaceContainer: AppColors.surfaceChip,
    outline: AppColors.inputIcon,
    outlineVariant: AppColors.inputBorder,
    error: AppColors.error,
  );

  static final _radiusSmall = BorderRadius.circular(AppSpacing.borderRadius);
  static final _radiusCard = BorderRadius.circular(AppSpacing.borderRadiusCard);

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: _radiusSmall,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: _colorScheme,
      textTheme: _textTheme,
      scaffoldBackgroundColor: AppColors.surfaceBackground,

      appBarTheme: AppBarTheme(
        backgroundColor: _colorScheme.surface,
        foregroundColor: _colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: _textTheme.titleMedium,
        iconTheme: IconThemeData(color: _colorScheme.onSurfaceVariant),
        shape: Border(
          bottom: BorderSide(
            color: _colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _colorScheme.primary,
          foregroundColor: _colorScheme.onPrimary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: _textTheme.titleSmall,
          elevation: 1,
          shadowColor: AppColors.shadow,
          side: const BorderSide(color: AppColors.primaryDark),
          shape: RoundedRectangleBorder(borderRadius: _radiusSmall),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: _colorScheme.surface,
          foregroundColor: _colorScheme.onPrimaryContainer,
          minimumSize: const Size(44, 42),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: _textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          side: BorderSide(color: _colorScheme.primary),
          shape: RoundedRectangleBorder(borderRadius: _radiusSmall),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: _colorScheme.onPrimaryContainer,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: _radiusSmall),
          textStyle: _textTheme.labelLarge,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: _textTheme.bodyLarge?.copyWith(
          color: AppColors.inputPlaceholder,
        ),
        prefixIconColor: _colorScheme.outline,
        suffixIconColor: _colorScheme.outline,
        border: _inputBorder(
          _colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
        enabledBorder: _inputBorder(
          _colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
        disabledBorder: _inputBorder(
          _colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
        focusedBorder: _inputBorder(_colorScheme.primary, width: 1.6),
        errorBorder: _inputBorder(_colorScheme.error),
        focusedErrorBorder: _inputBorder(_colorScheme.error, width: 1.6),
      ),

      cardTheme: CardThemeData(
        color: _colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
        shadowColor: AppColors.shadow.withValues(alpha: 0.14),
        margin: EdgeInsets.zero,
        clipBehavior:
            Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: _radiusCard,
          side: BorderSide(
            color: _colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),

      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: _radiusSmall),
        side: BorderSide(
          color: _colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
        selectedColor: _colorScheme.primaryContainer,
        backgroundColor: _colorScheme.surface,
        labelStyle: _textTheme.labelLarge,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? _colorScheme.onPrimaryContainer
              : null,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: _colorScheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(
        color: _colorScheme.outlineVariant.withValues(alpha: 0.5),
        thickness: 1,
        space: 1,
      ),
    );
  }
}

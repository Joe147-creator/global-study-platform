import 'package:material_ui/material_ui.dart';

class AppTheme {
  const AppTheme._();

  static const navy = Color(0xFF10243A);
  static const cyan = Color(0xFF007F9E);
  static const lightSurface = Color(0xFFF5F7FA);
  static const darkSurface = Color(0xFF111C2A);

  static final light = _buildTheme(
    brightness: Brightness.light,
    primary: navy,
    onPrimary: Colors.white,
    surface: lightSurface,
    onSurface: const Color(0xFF172B3D),
  );

  static final dark = _buildTheme(
    brightness: Brightness.dark,
    primary: const Color(0xFFB8D7F2),
    onPrimary: const Color(0xFF10243A),
    surface: darkSurface,
    onSurface: const Color(0xFFE7EEF5),
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required Color primary,
    required Color onPrimary,
    required Color surface,
    required Color onSurface,
  }) {
    final base = ColorScheme.fromSeed(seedColor: navy, brightness: brightness);
    final colorScheme = base.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      secondary: cyan,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: onSurface,
    );
    final textTheme = Typography.material2021().black.apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      textTheme: textTheme.copyWith(
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        bodyLarge: textTheme.bodyLarge?.copyWith(height: 1.5),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light ? Colors.white : darkSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

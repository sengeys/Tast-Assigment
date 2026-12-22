import 'package:material_ui/material_ui.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData auth(Color themeSeed) => _base(themeSeed);

  static ThemeData app(Color themeSeed) => _base(
        themeSeed,
        inputDecorationTheme: _inputDecorationTheme(themeSeed),
      );

  static ThemeData _base(
    Color themeSeed, {
    InputDecorationTheme? inputDecorationTheme,
  }) {
    final colorScheme = ColorScheme.fromSeed(seedColor: themeSeed);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );

    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      fontFamily: 'NotoSansKhmer',
      inputDecorationTheme: inputDecorationTheme,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: buttonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: buttonShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape),
      ),
    );
  }

  static InputDecorationTheme _inputDecorationTheme(Color themeSeed) {
    final colorScheme = ColorScheme.fromSeed(seedColor: themeSeed);
    const borderRadius = BorderRadius.all(Radius.circular(10));

    return InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: const TextStyle(
        color: Color(0xFF9696A0),
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      ),
      floatingLabelStyle: TextStyle(
        color: colorScheme.primary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      ),
      hintStyle: const TextStyle(
        color: Color(0xFF787885),
        fontSize: 20,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.44,
      ),
      border: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Color(0xFFB4B4BB)),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Color(0xFFB4B4BB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: colorScheme.primary, width: 2),
      ),
      disabledBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Color(0xFFB4B4BB)),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
    );
  }
}

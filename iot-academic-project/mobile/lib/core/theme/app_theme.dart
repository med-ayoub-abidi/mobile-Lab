import 'package:material_ui/material_ui.dart';

class AppTheme {
  const AppTheme._();

  static const _forest = Color(0xFF1F4D3A);

  static final light = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _forest,
      primary: _forest,
      surface: const Color(0xFFF7F8F3),
    ),
    scaffoldBackgroundColor: const Color(0xFFF7F8F3),
    useMaterial3: true,
    fontFamily: 'Roboto',
  );

  static final dark = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF79B88E),
      brightness: Brightness.dark,
      surface: const Color(0xFF151D18),
    ),
    scaffoldBackgroundColor: const Color(0xFF101713),
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
}

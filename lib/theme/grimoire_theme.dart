import 'package:material_ui/material_ui.dart';

/// Dark Victorian Engraving & Candlelight palette ("Karanlık Gravür & Mum Işığı").
/// Strictly avoids generic neon-purple-on-black tropes.
class GrimoireColors {
  GrimoireColors._();

  static const Color ink = Color(0xFF0D0C0F);
  static const Color slate = Color(0xFF19181E);
  static const Color slateLight = Color(0xFF26242C);
  static const Color leather = Color(0xFF2B1F1B);
  static const Color leatherDark = Color(0xFF1A1210);
  static const Color brass = Color(0xFFC49B54);
  static const Color brassHi = Color(0xFFF0D594);
  static const Color brassDark = Color(0xFF6F5327);
  static const Color parchment = Color(0xFFE6D9C2);
  static const Color parchmentMuted = Color(0xFFA8967B);

  // Deep alchemy element tones
  static const Color ember = Color(0xFFE06528);
  static const Color water = Color(0xFF3A8FD6);
  static const Color frost = Color(0xFF7DC2D6);
  static const Color venom = Color(0xFF74B33D);
  static const Color volt = Color(0xFFE5B53A);
  static const Color oil = Color(0xFF8E5B32);
  static const Color bloodHoney = Color(0xFFB52B3B);
  static const Color bloodVoid = Color(0xFFB52B3B);
  static const Color voidAsh = Color(0xFF3E8273);

  static const Color danger = Color(0xFFC9343E);
  static const Color heal = Color(0xFF4F9E68);
  static const Color shield = Color(0xFF7DC2D6);
}

class GrimoireTheme {
  GrimoireTheme._();

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: GrimoireColors.brass,
      brightness: Brightness.dark,
      surface: GrimoireColors.slate,
      primary: GrimoireColors.brass,
      secondary: GrimoireColors.ember,
      onSurface: GrimoireColors.parchment,
      onPrimary: GrimoireColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: GrimoireColors.ink,
      appBarTheme: const AppBarTheme(
        backgroundColor: GrimoireColors.ink,
        foregroundColor: GrimoireColors.brassHi,
        elevation: 0,
        centerTitle: false,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontWeight: FontWeight.w900,
          color: GrimoireColors.parchment,
          letterSpacing: 0.4,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w800,
          color: GrimoireColors.parchment,
        ),
        bodyMedium: TextStyle(
          color: GrimoireColors.parchment,
          height: 1.35,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: GrimoireColors.leather,
          foregroundColor: GrimoireColors.brassHi,
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.65),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: GrimoireColors.brass, width: 1.8),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Color de acento (ámbar). El cuervo sigue en blanco y negro; el acento
/// resalta lo importante: racha, brillos, botón principal de las misiones…
const Color kAccent = Color(0xFFFFB020);
const Color kAccentDark = Color(0xFFC98A00);
const Color kRed = Color(0xFFE5484D);
const Color kGreen = Color(0xFF3DBE7A);
const Color kBlue = Color(0xFF4C8DFF);
const Color kPink = Color(0xFFFF8FB1);

const String kFont = 'Nunito';
const String kHandFont = 'Caveat';

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? const Color(0xFF0B0B0B) : const Color(0xFFF6F5F2);
  final card = dark ? const Color(0xFF1A1A1A) : Colors.white;
  final fg = dark ? Colors.white : const Color(0xFF141414);
  final scheme = ColorScheme.fromSeed(seedColor: kAccent, brightness: b)
      .copyWith(
    surface: bg,
    onSurface: fg,
    primary: fg,
    onPrimary: bg,
    secondary: kAccent,
    onSecondary: const Color(0xFF141414),
    surfaceContainerHighest: card,
    surfaceContainerHigh: card,
    surfaceContainer: card,
    surfaceContainerLow: card,
    outlineVariant: fg.withValues(alpha: 0.12),
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: kFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
  );
  final rounded =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: kFont,
          fontSize: 24,
          fontWeight: FontWeight.w900,
          color: fg),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: rounded,
        textStyle: const TextStyle(
            fontFamily: kFont, fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: rounded,
        foregroundColor: fg,
        side: BorderSide(color: fg.withValues(alpha: 0.25), width: 1.5),
        textStyle: const TextStyle(
            fontFamily: kFont, fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      selectedColor: kAccent,
      labelStyle: TextStyle(fontFamily: kFont, color: fg),
      secondaryLabelStyle:
          const TextStyle(fontFamily: kFont, color: Color(0xFF141414)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: kAccent,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(
          fontFamily: kFont, fontSize: 12, fontWeight: FontWeight.w700)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: kAccent),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? kAccent : null),
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : null),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

/// Tarjeta redondeada estilo Clucky.
class CrowCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  const CrowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Contador de brillos (la "moneda" del nido).
class ShinyChip extends StatelessWidget {
  final int value;
  final VoidCallback? onTap;
  const ShinyChip({super.key, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kAccent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome,
                  size: 18, color: Color(0xFF141414)),
              const SizedBox(width: 6),
              Text('$value',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: Color(0xFF141414))),
            ],
          ),
        ),
      ),
    );
  }
}

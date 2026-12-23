import 'package:material_ui/material_ui.dart';

/// Cool neutrals, one cobalt accent, a little lime.
class Palette {
  const Palette._({
    required this.ground,
    required this.backdrop,
    required this.card,
    required this.ink,
    required this.muted,
    required this.hairline,
    required this.accentText,
    required this.avatar,
    required this.scrim,
    required this.openShadows,
    required this.selectedChip,
  });

  static const accent = Color(0xFF2F5BFF);
  static const lime = Color(0xFFC6F04D);
  static const onLime = Color(0xFF0E1116);

  static const light = Palette._(
    ground: Color(0xFFF3F4F6),
    backdrop: Color(0xFFD9DCE3),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF0E1116),
    muted: Color(0xFF535A67),
    hairline: Color(0xFFE0E3E9),
    accentText: Color(0xFF2448D6),
    avatar: Color(0xFFF3F4F6),
    // Ink at 10%.
    scrim: Color(0x1A0E1116),
    openShadows: [
      BoxShadow(color: Color(0x2E0E1116), blurRadius: 48, offset: Offset(0, 20), spreadRadius: -8),
      BoxShadow(color: Color(0x1A0E1116), blurRadius: 8, offset: Offset(0, 2)),
    ],
    // The accent at 14%.
    selectedChip: Color(0x242F5BFF),
  );

  static const dark = Palette._(
    ground: Color(0xFF0D0F12),
    backdrop: Color(0xFF000000),
    card: Color(0xFF1B1F27),
    ink: Color(0xFFF2F4F7),
    muted: Color(0xFFA3AAB8),
    hairline: Color(0xFF2B303A),
    accentText: Color(0xFF93A9FF),
    avatar: Color(0xFF242932),
    // Black at 40%.
    scrim: Color(0x66000000),
    openShadows: [
      BoxShadow(color: Color(0x99000000), blurRadius: 48, offset: Offset(0, 20), spreadRadius: -8),
      BoxShadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 2)),
    ],
    // The accent at 28%.
    selectedChip: Color(0x472F5BFF),
  );

  static Palette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color ground;

  /// What shows around a screen while it recedes.
  final Color backdrop;
  final Color card;
  final Color ink;
  final Color muted;
  final Color hairline;

  /// The accent, adjusted to stay readable as text on [ground] and [card].
  final Color accentText;

  /// The circle behind a row's initials.
  final Color avatar;

  /// Washed over the screen behind an opening card.
  final Color scrim;

  /// The depth of a card on its way to full screen.
  final List<BoxShadow> openShadows;
  final Color selectedChip;

  Color get pressed => ink.withValues(alpha: 0.07);

  /// A rounded card with a hairline edge.
  RoundedRectangleBorder cardShape([double radius = 20]) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(color: hairline),
  );
}

const tabularFigures = <FontFeature>[FontFeature.tabularFigures()];

ThemeData walletTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20)));
  const buttonSize = Size(48, 56);
  final scheme = ColorScheme.fromSeed(seedColor: Palette.accent, brightness: brightness).copyWith(
    primary: Palette.accent,
    onPrimary: Colors.white,
    surface: p.ground,
    onSurface: p.ink,
    onSurfaceVariant: p.muted,
    outline: p.muted,
    outlineVariant: p.hairline,
  );
  final base = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.ground,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize, shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: buttonShape,
        foregroundColor: p.accentText,
        side: BorderSide(color: p.hairline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: p.accentText),
    ),
  );
  // Material 3 tracks its text loosely, and plain TextStyles inherit it.
  final theme = base.copyWith(textTheme: _untracked(base.textTheme));
  // Built on the theme's own label style, which carries the platform font.
  final label = theme.textTheme.labelLarge!.copyWith(color: p.ink, fontSize: 14, fontWeight: FontWeight.w600);
  return theme.copyWith(
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      showCheckmark: false,
      side: BorderSide(color: p.hairline),
      color: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.selectedChip : Colors.transparent,
      ),
      labelStyle: label,
      secondaryLabelStyle: label,
    ),
  );
}

TextTheme _untracked(TextTheme text) => text.copyWith(
  displayLarge: text.displayLarge?.copyWith(letterSpacing: 0),
  displayMedium: text.displayMedium?.copyWith(letterSpacing: 0),
  displaySmall: text.displaySmall?.copyWith(letterSpacing: 0),
  headlineLarge: text.headlineLarge?.copyWith(letterSpacing: 0),
  headlineMedium: text.headlineMedium?.copyWith(letterSpacing: 0),
  headlineSmall: text.headlineSmall?.copyWith(letterSpacing: 0),
  titleLarge: text.titleLarge?.copyWith(letterSpacing: -0.3),
  titleMedium: text.titleMedium?.copyWith(letterSpacing: 0),
  titleSmall: text.titleSmall?.copyWith(letterSpacing: 0),
  bodyLarge: text.bodyLarge?.copyWith(letterSpacing: 0),
  bodyMedium: text.bodyMedium?.copyWith(letterSpacing: 0),
  bodySmall: text.bodySmall?.copyWith(letterSpacing: 0),
  labelLarge: text.labelLarge?.copyWith(letterSpacing: 0),
  labelMedium: text.labelMedium?.copyWith(letterSpacing: 0),
  labelSmall: text.labelSmall?.copyWith(letterSpacing: 0),
);

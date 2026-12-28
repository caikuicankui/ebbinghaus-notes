import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import '../features/settings/display_page.dart';

class _DetailTransition extends CupertinoPageTransitionsBuilder {
  const _DetailTransition();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 290);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 245);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return super.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

ThemeData notesTheme(Brightness brightness, Accent accent) {
  final dark = brightness == Brightness.dark;
  final canvas = dark ? const Color(0xff101012) : const Color(0xfff5f6f8);
  final paper = dark ? const Color(0xff1d1d20) : Colors.white;
  final ink = dark ? const Color(0xfff6f6f8) : const Color(0xff18181b);
  final secondaryInk = dark ? const Color(0xffb5b5bf) : const Color(0xff62626c);
  final line = dark ? const Color(0xff39393e) : const Color(0xffe4e5e9);
  final primary = Color(dark ? accent.dark : accent.light);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Color(accent.seed),
        brightness: brightness,
      ).copyWith(
        primary: primary,
        onPrimary: dark ? const Color(0xff101012) : Colors.white,
        primaryContainer: Color.alphaBlend(
          primary.withValues(alpha: dark ? .19 : .1),
          paper,
        ),
        onPrimaryContainer: primary,
        secondary: primary,
        secondaryContainer: Color.alphaBlend(
          primary.withValues(alpha: dark ? .18 : .09),
          paper,
        ),
        onSecondaryContainer: primary,
        surface: paper,
        surfaceContainerLowest: paper,
        surfaceContainerLow: paper,
        surfaceContainer: canvas,
        surfaceContainerHigh: dark
            ? const Color(0xff2b2b30)
            : const Color(0xffededef),
        surfaceContainerHighest: dark
            ? const Color(0xff35353a)
            : const Color(0xffe7e8ed),
        onSurface: ink,
        onSurfaceVariant: secondaryInk,
        outlineVariant: line,
        error: dark ? const Color(0xffff8c87) : const Color(0xffbc2929),
      );
  final base = ThemeData(colorScheme: scheme, brightness: brightness);
  final text = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  final type = text.copyWith(
    headlineMedium: text.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.6,
    ),
    headlineSmall: text.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
    ),
    titleLarge: text.titleLarge?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 21,
    ),
    titleMedium: text.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    titleSmall: text.titleSmall?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
    bodyLarge: text.bodyLarge?.copyWith(
      fontSize: 16,
      letterSpacing: 0,
      height: 1.46,
    ),
    bodyMedium: text.bodyMedium?.copyWith(
      fontSize: 15,
      letterSpacing: 0,
      height: 1.45,
    ),
    bodySmall: text.bodySmall?.copyWith(
      fontSize: 13,
      letterSpacing: 0,
      color: secondaryInk,
    ),
    labelLarge: text.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
    ),
  );
  final actionShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  final panelShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(18),
  );
  return base.copyWith(
    textTheme: type,
    scaffoldBackgroundColor: canvas,
    dividerColor: line,
    dividerTheme: DividerThemeData(color: line, thickness: .65, space: 1),
    splashFactory: InkRipple.splashFactory,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _DetailTransition(),
        TargetPlatform.iOS: _DetailTransition(),
      },
    ),
    appBarTheme: AppBarThemeData(
      centerTitle: true,
      backgroundColor: canvas,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: type.titleMedium,
      iconTheme: IconThemeData(color: primary, size: 24),
    ),
    cardTheme: CardThemeData(
      color: paper,
      shape: panelShape,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: type.bodyLarge,
      subtitleTextStyle: type.bodySmall,
      iconColor: secondaryInk,
      selectedColor: primary,
      horizontalTitleGap: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: actionShape,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        textStyle: type.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: actionShape,
        minimumSize: const Size(64, 48),
        side: BorderSide(color: primary.withValues(alpha: .36)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: actionShape,
        minimumSize: const Size(44, 44),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: type.bodyLarge?.copyWith(color: secondaryInk),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: paper,
      selectedColor: scheme.primaryContainer,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: type.labelLarge?.copyWith(fontSize: 14),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 0,
      titleTextStyle: type.titleLarge,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: paper,
      shape: panelShape,
      elevation: 4,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: paper,
      showDragHandle: true,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: canvas,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: actionShape,
      elevation: 0,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: primary,
      linearTrackColor: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}

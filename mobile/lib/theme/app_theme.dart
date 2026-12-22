import 'package:material_ui/material_ui.dart';

/// The app's colours (dark theme). One place, so every screen looks the same.
class AppColors {
  AppColors._();

  static const canvas = Color(0xFF0E1211); // page background (near black, a hint of green)
  static const surface = Color(0xFF1A1F1E); // cards
  static const raised = Color(0xFF252B29); // inputs, chips, the bottom bar
  static const ink = Color(0xFFF1F5F3); // main text
  static const muted = Color(0xFF9AA7A3); // secondary text
  static const line = Color(0xFF2E3533); // hairlines, outlines
  static const teal = Color(0xFF4FC38A); // primary green: buttons, selection
  static const onTeal = Color(0xFF0B1F15); // text on the green
  static const tealSoft = Color(0xFF1B3528); // green-tinted backgrounds
  static const pine = Color(0xFF8BE0B4); // light green text / icons on tinted backgrounds
  static const mint = Color(0xFF8BE0B4); // accents

  // Report categories (also used in report_widgets.dart).
  static const serious = Color(0xFFFF7A6E); // text / icons
  static const seriousStrong = Color(0xFFD2443A); // filled red (banner, buttons)
  static const seriousSoft = Color(0xFF3A1E1C);
  static const rare = Color(0xFFF5A84A);
  static const rareSoft = Color(0xFF3A2A16);
  static const common = Color(0xFF4FC38A);
  static const commonSoft = Color(0xFF1B3528);
  static const unknown = Color(0xFFA9B4B8);
  static const unknownSoft = Color(0xFF262D2F);
}

/// Corner radii: big surfaces are rounder than small controls.
class AppRadius {
  AppRadius._();
  static const card = 22.0;
  static const control = 14.0;
  static const chip = 12.0;
}

ThemeData buildAppTheme() {
  const font = 'Lexend';
  final scheme =
      ColorScheme.fromSeed(seedColor: AppColors.teal, brightness: Brightness.dark).copyWith(
    primary: AppColors.teal,
    onPrimary: AppColors.onTeal,
    primaryContainer: AppColors.tealSoft,
    onPrimaryContainer: AppColors.pine,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    outline: const Color(0xFF9DB0AC),
    outlineVariant: AppColors.line,
    error: AppColors.serious,
  );

  // Type scale (about 1.25 steps): 30 / 24 / 20 / 17 / 15 / 13.
  const text = TextTheme(
    headlineMedium:
        TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.6),
    headlineSmall:
        TextStyle(fontSize: 24, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.4),
    titleLarge:
        TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -0.2),
    titleMedium: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w400),
    bodySmall: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w400),
    labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
  );

  final controlShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control));
  const buttonSize = Size(64, 54);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: font,
    colorScheme: scheme,
    textTheme: text.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    scaffoldBackgroundColor: AppColors.canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.canvas,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      toolbarHeight: 68,
      titleTextStyle: TextStyle(
          fontFamily: font,
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: AppColors.ink),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.raised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: AppColors.muted),
      hintStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: const BorderSide(color: AppColors.teal, width: 2)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: const BorderSide(color: AppColors.serious, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        shape: controlShape,
        textStyle: const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: controlShape,
        foregroundColor: AppColors.teal,
        side: const BorderSide(color: AppColors.line, width: 1.5),
        textStyle: const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.teal,
        shape: controlShape,
        textStyle: const TextStyle(fontFamily: font, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.teal,
      foregroundColor: AppColors.onTeal,
      elevation: 2,
      highlightElevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      extendedTextStyle:
          const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.raised,
      indicatorColor: const Color(0xFF343C3A),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 70,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontFamily: font,
            fontSize: 12.5,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? AppColors.teal : AppColors.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected) ? AppColors.teal : AppColors.muted,
          )),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.raised,
      selectedColor: AppColors.tealSoft,
      side: const BorderSide(color: AppColors.line, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.chip)),
      labelStyle: const TextStyle(
          fontFamily: font, fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.ink),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      showCheckmark: false,
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 8,
      activeTrackColor: AppColors.teal,
      inactiveTrackColor: AppColors.tealSoft,
      thumbColor: AppColors.teal,
      overlayColor: Color(0x220B7F73),
      showValueIndicator: ShowValueIndicator.never,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.raised,
        foregroundColor: AppColors.muted,
        selectedBackgroundColor: AppColors.teal,
        selectedForegroundColor: AppColors.onTeal,
        side: const BorderSide(color: AppColors.raised, width: 1.5),
        textStyle: const TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w500),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      titleTextStyle: const TextStyle(
          fontFamily: font, fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
      contentTextStyle: const TextStyle(fontFamily: font, fontSize: 15, color: AppColors.ink),
      actionTextColor: AppColors.teal,
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
      iconColor: AppColors.muted,
      collapsedIconColor: AppColors.muted,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.control)),
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.muted),
  );
}

/// A white section with the standard padding and radius.
class AppPanel extends StatelessWidget {
  const AppPanel(
      {super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: child,
      );
}

/// A rounded square with an icon, used as the leading mark of a row or card.
class IconTile extends StatelessWidget {
  const IconTile(this.icon,
      {super.key,
      this.size = 48,
      this.color = AppColors.teal,
      this.background = AppColors.tealSoft});

  final IconData icon;
  final double size;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration:
            BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.32)),
        child: Icon(icon, color: color, size: size * 0.52),
      );
}

/// Empty screen: an icon, one line that says what is missing, one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => AppPanel(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
        child: Column(
          children: [
            IconTile(icon, size: 64),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.muted)),
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon ?? Icons.add),
                  label: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      );
}

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class AppColors {
  // CarePulse Glacial Light Theme Palette (Default)
  static const Color lightBackground = Color(0xFFEEF5F8);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSubtle = Color(0xFFEBF6F9);
  static const Color lightBorder = Color(0xFFDCEBF0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // Brand & Semantic Accents (CarePulse Cerulean Teal + Coral Pink)
  static const Color primaryIndigo = Color(0xFF1D8FAD);
  static const Color primaryAccent = Color(0xFF29A8C8);
  static const Color coralPink = Color(0xFFE84D79);
  static const Color iceTint = Color(0xFFEAF6FA);
  static const Color optimal = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFE84D79);

  // Adaptive Dark Theme Palette (High-Contrast Slate-Teal)
  static const Color darkBackground = Color(0xFF0A141C);
  static const Color darkCard = Color(0xFF12202B);
  static const Color darkElevated = Color(0xFF182A38);
  static const Color darkSubtle = Color(0xFF152634);
  static const Color darkBorder = Color(0xFF253B4B);
  static const Color darkTextPrimary = Color(0xFFF1F7FA);
  static const Color darkTextSecondary = Color(0xFF9BB2C0);
  static const Color darkAccent = Color(0xFF38BDF8);
  static const Color darkSecondaryAccent = Color(0xFF2DD4BF);
  static const Color darkBadgeTint = Color(0xFF193242);
  static const Color darkOptimal = Color(0xFF34D399);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkDanger = Color(0xFFFB7185);
}

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color canvas;
  final Color card;
  final Color elevatedSurface;
  final Color subtleSurface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color pillInactiveBg;
  final Color badgeTint;
  final Color accent;
  final Color secondaryAccent;
  final Color optimal;
  final Color warning;
  final Color danger;
  final Color tableHeaderBg;
  final Color tableHoverBg;
  final Color gridLine;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color headerGradientStart;
  final Color headerGradientEnd;

  const AppSemanticColors({
    required this.canvas,
    required this.card,
    required this.elevatedSurface,
    required this.subtleSurface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.pillInactiveBg,
    required this.badgeTint,
    required this.accent,
    required this.secondaryAccent,
    required this.optimal,
    required this.warning,
    required this.danger,
    required this.tableHeaderBg,
    required this.tableHoverBg,
    required this.gridLine,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.headerGradientStart,
    required this.headerGradientEnd,
  });

  static const AppSemanticColors light = AppSemanticColors(
    canvas: AppColors.lightBackground,
    card: AppColors.lightCard,
    elevatedSurface: AppColors.lightCard,
    subtleSurface: AppColors.lightSubtle,
    border: AppColors.lightBorder,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    pillInactiveBg: AppColors.lightCard,
    badgeTint: AppColors.iceTint,
    accent: AppColors.primaryIndigo,
    secondaryAccent: AppColors.primaryAccent,
    optimal: AppColors.optimal,
    warning: AppColors.warning,
    danger: AppColors.danger,
    tableHeaderBg: AppColors.lightSubtle,
    tableHoverBg: AppColors.iceTint,
    gridLine: AppColors.lightBorder,
    heroGradientStart: Color(0xFF1D8FAD),
    heroGradientEnd: Color(0xFF39B7D6),
    headerGradientStart: Color(0xFFFFFFFF),
    headerGradientEnd: Color(0xFFF3FAFC),
  );

  static const AppSemanticColors dark = AppSemanticColors(
    canvas: AppColors.darkBackground,
    card: AppColors.darkCard,
    elevatedSurface: AppColors.darkElevated,
    subtleSurface: AppColors.darkSubtle,
    border: AppColors.darkBorder,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    pillInactiveBg: AppColors.darkElevated,
    badgeTint: AppColors.darkBadgeTint,
    accent: AppColors.darkAccent,
    secondaryAccent: AppColors.darkSecondaryAccent,
    optimal: AppColors.darkOptimal,
    warning: AppColors.darkWarning,
    danger: AppColors.darkDanger,
    tableHeaderBg: AppColors.darkElevated,
    tableHoverBg: Color(0xFF1E3446),
    gridLine: AppColors.darkBorder,
    heroGradientStart: Color(0xFF14586E),
    heroGradientEnd: Color(0xFF1D7E98),
    headerGradientStart: AppColors.darkCard,
    headerGradientEnd: Color(0xFF162736),
  );

  @override
  AppSemanticColors copyWith({
    Color? canvas,
    Color? card,
    Color? elevatedSurface,
    Color? subtleSurface,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? pillInactiveBg,
    Color? badgeTint,
    Color? accent,
    Color? secondaryAccent,
    Color? optimal,
    Color? warning,
    Color? danger,
    Color? tableHeaderBg,
    Color? tableHoverBg,
    Color? gridLine,
    Color? heroGradientStart,
    Color? heroGradientEnd,
    Color? headerGradientStart,
    Color? headerGradientEnd,
  }) {
    return AppSemanticColors(
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      subtleSurface: subtleSurface ?? this.subtleSurface,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      pillInactiveBg: pillInactiveBg ?? this.pillInactiveBg,
      badgeTint: badgeTint ?? this.badgeTint,
      accent: accent ?? this.accent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      optimal: optimal ?? this.optimal,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      tableHeaderBg: tableHeaderBg ?? this.tableHeaderBg,
      tableHoverBg: tableHoverBg ?? this.tableHoverBg,
      gridLine: gridLine ?? this.gridLine,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      headerGradientStart: headerGradientStart ?? this.headerGradientStart,
      headerGradientEnd: headerGradientEnd ?? this.headerGradientEnd,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      pillInactiveBg: Color.lerp(pillInactiveBg, other.pillInactiveBg, t)!,
      badgeTint: Color.lerp(badgeTint, other.badgeTint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      optimal: Color.lerp(optimal, other.optimal, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      tableHeaderBg: Color.lerp(tableHeaderBg, other.tableHeaderBg, t)!,
      tableHoverBg: Color.lerp(tableHoverBg, other.tableHoverBg, t)!,
      gridLine: Color.lerp(gridLine, other.gridLine, t)!,
      heroGradientStart: Color.lerp(heroGradientStart, other.heroGradientStart, t)!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      headerGradientStart: Color.lerp(headerGradientStart, other.headerGradientStart, t)!,
      headerGradientEnd: Color.lerp(headerGradientEnd, other.headerGradientEnd, t)!,
    );
  }
}

extension ThemeContextX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  AppSemanticColors get sem =>
      Theme.of(this).extension<AppSemanticColors>() ??
      (isDark ? AppSemanticColors.dark : AppSemanticColors.light);
}

class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.primaryIndigo,
      onPrimary: Colors.white,
      secondary: AppColors.primaryAccent,
      onSecondary: Colors.white,
      surface: AppColors.lightCard,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextSecondary,
      surfaceContainerLow: AppColors.lightSubtle,
      surfaceContainerHighest: AppColors.iceTint,
      error: AppColors.danger,
      onError: Colors.white,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.lightBackground,
      canvasColor: AppColors.lightCard,
      extensions: const [AppSemanticColors.light],
      cardTheme: CardThemeData(
        color: AppColors.lightCard,
        elevation: 1.5,
        shadowColor: const Color(0x141D8FAD),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.lightBorder, width: 0.9),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightCard,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.lightBorder,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryIndigo,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.lightTextPrimary,
          backgroundColor: AppColors.lightCard,
          side: const BorderSide(color: AppColors.lightBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.lightSubtle,
        side: const BorderSide(color: AppColors.lightBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.lightTextPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightCard,
        hintStyle: const TextStyle(color: AppColors.lightTextSecondary),
        labelStyle: const TextStyle(color: AppColors.lightTextSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primaryIndigo, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.lightBorder),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(AppColors.lightSubtle),
        headingTextStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.lightTextPrimary,
        ),
        dataTextStyle: const TextStyle(
          fontSize: 13,
          color: AppColors.lightTextPrimary,
        ),
        dividerThickness: 0.9,
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.darkAccent,
      onPrimary: AppColors.darkBackground,
      secondary: AppColors.darkSecondaryAccent,
      onSecondary: AppColors.darkBackground,
      surface: AppColors.darkCard,
      onSurface: AppColors.darkTextPrimary,
      onSurfaceVariant: AppColors.darkTextSecondary,
      surfaceContainerLow: AppColors.darkSubtle,
      surfaceContainerHighest: AppColors.darkElevated,
      error: AppColors.darkDanger,
      onError: AppColors.darkBackground,
      outline: AppColors.darkBorder,
      outlineVariant: AppColors.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkBackground,
      canvasColor: AppColors.darkElevated,
      extensions: const [AppSemanticColors.dark],
      textTheme: Typography.material2021().white.apply(
            bodyColor: AppColors.darkTextPrimary,
            displayColor: AppColors.darkTextPrimary,
          ).copyWith(
            bodySmall: const TextStyle(fontSize: 12, color: AppColors.darkTextSecondary),
          ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.darkBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkCard,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryIndigo,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkTextPrimary,
          backgroundColor: AppColors.darkElevated,
          side: const BorderSide(color: AppColors.darkBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.darkAccent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.darkElevated,
        side: const BorderSide(color: AppColors.darkBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.darkTextPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSubtle,
        hintStyle: const TextStyle(color: AppColors.darkTextSecondary),
        labelStyle: const TextStyle(color: AppColors.darkTextSecondary),
        prefixIconColor: AppColors.darkTextSecondary,
        suffixIconColor: AppColors.darkTextSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.darkAccent, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkElevated,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: AppColors.darkTextPrimary,
        ),
        contentTextStyle: const TextStyle(
          fontSize: 14,
          color: AppColors.darkTextPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.darkElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: const TextStyle(color: AppColors.darkTextPrimary, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: const TextStyle(color: AppColors.darkTextPrimary, fontSize: 13),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStateProperty.all(AppColors.darkElevated),
          surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
          side: WidgetStateProperty.all(const BorderSide(color: AppColors.darkBorder)),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.all(AppColors.darkElevated),
        headingTextStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.darkTextPrimary,
        ),
        dataTextStyle: const TextStyle(
          fontSize: 13,
          color: AppColors.darkTextPrimary,
        ),
        dividerThickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.darkBackground;
          return AppColors.darkTextSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.darkAccent;
          return AppColors.darkBorder;
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.darkElevated,
        contentTextStyle: TextStyle(color: AppColors.darkTextPrimary),
      ),
    );
  }
}

/// Clean Rounded CarePulse Pill Button.
class AppPill extends StatelessWidget {
  final String label;
  final int? count;
  final IconData? icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const AppPill({
    super.key,
    required this.label,
    this.count,
    this.icon,
    required this.selected,
    this.activeColor = AppColors.primaryIndigo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    final bg = selected ? activeColor : sem.pillInactiveBg;
    final fg = selected ? Colors.white : sem.textPrimary;
    final border = selected ? activeColor : sem.border;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: selected ? Colors.white : (context.isDark ? sem.accent : activeColor)),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white.withValues(alpha: 0.24) : sem.badgeTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : sem.accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact two-option segmented pill group (e.g. Male|Female, KG|LBS, Light|Dark).
class CompactSegmentedPair extends StatelessWidget {
  final String? prefix;
  final String leftLabel;
  final String rightLabel;
  final bool isLeftSelected;
  final ValueChanged<bool> onSelect;

  const CompactSegmentedPair({
    super.key,
    this.prefix,
    required this.leftLabel,
    required this.rightLabel,
    required this.isLeftSelected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: sem.subtleSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: sem.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (prefix != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Text(
                prefix!,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: sem.textSecondary),
              ),
            ),
          _SegBtn(label: leftLabel, active: isLeftSelected, onTap: () => onSelect(true)),
          _SegBtn(label: rightLabel, active: !isLeftSelected, onTap: () => onSelect(false)),
        ],
      ),
    );
  }
}

class _SegBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sem = context.sem;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryIndigo : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : sem.textSecondary,
          ),
        ),
      ),
    );
  }
}

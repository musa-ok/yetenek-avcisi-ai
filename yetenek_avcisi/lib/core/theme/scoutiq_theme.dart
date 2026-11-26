import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Scoutiq tasarım dili — tek kaynak.
///
/// Gece sahası: mürekkep siyahı zemin, marka nanesi tek vurgu, yoğun
/// (condensed) rakamlar. Renk yalnızca anlam taşıdığı yerde kullanılır.
class ScoutiqColors {
  ScoutiqColors._();

  // Zemin katmanları (koyudan açığa)
  static const background = Color(0xFF06090E);
  static const backgroundElevated = Color(0xFF0A0F16);
  static const surface = Color(0xFF10161F);
  static const surfaceLight = Color(0xFF182130);
  static const surfaceHigh = Color(0xFF212C3F);

  // İnce çizgiler
  static const border = Color(0x14FFFFFF);
  static const borderStrong = Color(0x29FFFFFF);

  // Marka
  static const primary = Color(0xFF00E88A);
  static const primaryBright = Color(0xFF4DFFB4);
  static const primaryMuted = Color(0xFF00B56C);
  static const primaryContainer = Color(0xFF0B2A1F);
  static const onPrimary = Color(0xFF03130C);

  // İkincil vurgular
  static const secondary = Color(0xFF8B9BFF);
  static const accent = Color(0xFF8B9BFF);
  static const gold = Color(0xFFF4C95D);
  static const sky = Color(0xFF5CC8FF);

  // Metin
  static const textPrimary = Color(0xFFF4F7FB);
  static const textSecondary = Color(0xFFA3AEC2);
  static const textMuted = Color(0xFF66728A);

  // Skor skalası
  static const statLow = Color(0xFFFF6B6B);
  static const statMidLow = Color(0xFFFF9F4A);
  static const statMid = Color(0xFFFFD166);
  static const statHigh = Color(0xFF7CE8A4);
  static const statElite = Color(0xFF00E88A);

  // Durum
  static const success = Color(0xFF00E88A);
  static const warning = Color(0xFFFFB84D);
  static const error = Color(0xFFFF6B6B);
  static const info = Color(0xFF5CC8FF);

  // Bildirim (SnackBar) ve yıkıcı eylem zeminleri — açık metinle okunur.
  static const successContainer = Color(0xFF0F3527);
  static const warningContainer = Color(0xFF3D2C0E);
  static const errorContainer = Color(0xFF451A1E);
}

class ScoutiqRadii {
  ScoutiqRadii._();
  static const card = 22.0;
  static const tile = 16.0;
  static const chip = 12.0;
  static const button = 16.0;
  static const gauge = 10.0;
  static const sheet = 28.0;
}

class ScoutiqSpace {
  ScoutiqSpace._();

  /// Ekran yatay boşluğu — tüm sayfalarda aynı.
  static const page = 20.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class ScoutiqGradients {
  ScoutiqGradients._();

  /// Birincil eylem dolgusu.
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4DFFB4), Color(0xFF00D17C)],
  );

  /// Öne çıkan (hero) kart zemini.
  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF12332A), Color(0xFF0E1620), Color(0xFF10161F)],
    stops: [0.0, 0.55, 1.0],
  );

  /// Standart kart zemini — üstten hafif ışık.
  static const card = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF141C28), Color(0xFF0F151E)],
  );

  static const gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFE29A), Color(0xFFE0A93B)],
  );
}

class ScoutiqShadows {
  ScoutiqShadows._();

  static List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.28),
      blurRadius: 24,
      offset: const Offset(0, 12),
    ),
  ];

  static List<BoxShadow> glow([Color color = ScoutiqColors.primary]) => [
        BoxShadow(
          color: color.withValues(alpha: 0.32),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
      ];
}

/// Tipografi: başlıklar Plus Jakarta Sans, gövde Inter, rakamlar Barlow Condensed.
class ScoutiqText {
  ScoutiqText._();

  static TextStyle display({
    double size = 30,
    Color color = ScoutiqColors.textPrimary,
    FontWeight weight = FontWeight.w800,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.12,
        letterSpacing: -0.6,
      );

  static TextStyle title({
    double size = 18,
    Color color = ScoutiqColors.textPrimary,
    FontWeight weight = FontWeight.w700,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.2,
        letterSpacing: -0.3,
      );

  static TextStyle body({
    double size = 14,
    Color color = ScoutiqColors.textSecondary,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle label({
    double size = 13,
    Color color = ScoutiqColors.textPrimary,
    FontWeight weight = FontWeight.w600,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.2,
      );

  /// Küçük büyük harfli üst etiket ("GENEL PUAN").
  static TextStyle overline({
    double size = 11,
    Color color = ScoutiqColors.textMuted,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 1.3,
        height: 1.2,
      );

  /// Skor ve istatistik rakamları.
  static TextStyle numeric({
    double size = 28,
    Color color = ScoutiqColors.textPrimary,
    FontWeight weight = FontWeight.w700,
  }) =>
      GoogleFonts.barlowCondensed(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.0,
        letterSpacing: 0.2,
      );
}

class ScoutiqTheme {
  ScoutiqTheme._();

  static const SystemUiOverlayStyle overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: ScoutiqColors.background,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static OutlineInputBorder _inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(ScoutiqRadii.button),
        borderSide: BorderSide(color: color, width: width),
      );

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);

    const scheme = ColorScheme.dark(
      primary: ScoutiqColors.primary,
      onPrimary: ScoutiqColors.onPrimary,
      primaryContainer: ScoutiqColors.primaryContainer,
      onPrimaryContainer: ScoutiqColors.primaryBright,
      secondary: ScoutiqColors.secondary,
      onSecondary: ScoutiqColors.background,
      tertiary: ScoutiqColors.gold,
      surface: ScoutiqColors.surface,
      onSurface: ScoutiqColors.textPrimary,
      onSurfaceVariant: ScoutiqColors.textSecondary,
      surfaceContainerLowest: ScoutiqColors.background,
      surfaceContainerLow: ScoutiqColors.backgroundElevated,
      surfaceContainer: ScoutiqColors.surface,
      surfaceContainerHigh: ScoutiqColors.surfaceLight,
      surfaceContainerHighest: ScoutiqColors.surfaceHigh,
      outline: ScoutiqColors.borderStrong,
      outlineVariant: ScoutiqColors.border,
      error: ScoutiqColors.error,
      onError: ScoutiqColors.background,
    );

    final inter = GoogleFonts.interTextTheme(base.textTheme).apply(
      bodyColor: ScoutiqColors.textPrimary,
      displayColor: ScoutiqColors.textPrimary,
    );
    final textTheme = inter.copyWith(
      displayLarge: ScoutiqText.display(size: 40),
      displayMedium: ScoutiqText.display(size: 34),
      displaySmall: ScoutiqText.display(size: 30),
      headlineLarge: ScoutiqText.display(size: 28),
      headlineMedium: ScoutiqText.display(size: 24),
      headlineSmall: ScoutiqText.title(size: 21, weight: FontWeight.w800),
      titleLarge: ScoutiqText.title(size: 19, weight: FontWeight.w800),
      titleMedium: ScoutiqText.title(size: 16),
      titleSmall: ScoutiqText.title(size: 14),
      bodyLarge: ScoutiqText.body(size: 16, color: ScoutiqColors.textPrimary),
      bodyMedium: ScoutiqText.body(size: 14, color: ScoutiqColors.textPrimary),
      bodySmall: ScoutiqText.body(size: 12.5),
      labelLarge: ScoutiqText.label(size: 14, weight: FontWeight.w700),
      labelMedium: ScoutiqText.label(size: 12.5),
      labelSmall: ScoutiqText.label(
        size: 11,
        color: ScoutiqColors.textSecondary,
      ),
    );

    final buttonText = GoogleFonts.plusJakartaSans(
      fontWeight: FontWeight.w700,
      fontSize: 15.5,
      letterSpacing: -0.1,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ScoutiqRadii.button),
    );
    const buttonPadding = EdgeInsets.symmetric(horizontal: 22, vertical: 15);

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: ScoutiqColors.background,
      canvasColor: ScoutiqColors.background,
      cardColor: ScoutiqColors.surface,
      dividerColor: ScoutiqColors.border,
      hintColor: ScoutiqColors.textMuted,
      disabledColor: ScoutiqColors.textMuted,
      primaryColor: ScoutiqColors.primary,
      splashFactory: InkSparkle.splashFactory,
      splashColor: ScoutiqColors.primary.withValues(alpha: 0.08),
      highlightColor: Colors.white.withValues(alpha: 0.04),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: const IconThemeData(color: ScoutiqColors.textPrimary, size: 22),
      cupertinoOverrideTheme: const CupertinoThemeData(
        brightness: Brightness.dark,
        primaryColor: ScoutiqColors.primary,
        scaffoldBackgroundColor: ScoutiqColors.background,
        barBackgroundColor: ScoutiqColors.background,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ScoutiqColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ScoutiqColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: ScoutiqSpace.page,
        systemOverlayStyle: overlayStyle,
        titleTextStyle: ScoutiqText.title(size: 19, weight: FontWeight.w800),
        iconTheme: const IconThemeData(
          color: ScoutiqColors.textPrimary,
          size: 22,
        ),
        actionsIconTheme: const IconThemeData(
          color: ScoutiqColors.textPrimary,
          size: 22,
        ),
      ),
      cardTheme: CardThemeData(
        color: ScoutiqColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.card),
          side: const BorderSide(color: ScoutiqColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ScoutiqColors.primary,
          foregroundColor: ScoutiqColors.onPrimary,
          disabledBackgroundColor: ScoutiqColors.surfaceLight,
          disabledForegroundColor: ScoutiqColors.textMuted,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: buttonPadding,
          minimumSize: const Size(0, 52),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ScoutiqColors.primary,
          foregroundColor: ScoutiqColors.onPrimary,
          disabledBackgroundColor: ScoutiqColors.surfaceLight,
          disabledForegroundColor: ScoutiqColors.textMuted,
          padding: buttonPadding,
          minimumSize: const Size(0, 52),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ScoutiqColors.textPrimary,
          backgroundColor: ScoutiqColors.surface,
          side: const BorderSide(color: ScoutiqColors.borderStrong),
          padding: buttonPadding,
          minimumSize: const Size(0, 52),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ScoutiqColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ScoutiqRadii.chip),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: ScoutiqColors.textPrimary,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: ScoutiqColors.primary,
        foregroundColor: ScoutiqColors.onPrimary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: StadiumBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ScoutiqColors.surface,
        hoverColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: ScoutiqText.body(size: 15, color: ScoutiqColors.textMuted),
        labelStyle: ScoutiqText.body(
          size: 15,
          color: ScoutiqColors.textSecondary,
        ),
        floatingLabelStyle: ScoutiqText.label(
          size: 14,
          color: ScoutiqColors.primary,
        ),
        helperStyle: ScoutiqText.body(size: 12, color: ScoutiqColors.textMuted),
        errorStyle: ScoutiqText.body(size: 12, color: ScoutiqColors.error),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? ScoutiqColors.primary
              : ScoutiqColors.textMuted,
        ),
        suffixIconColor: ScoutiqColors.textMuted,
        border: _inputBorder(ScoutiqColors.border),
        enabledBorder: _inputBorder(ScoutiqColors.border),
        disabledBorder: _inputBorder(ScoutiqColors.border),
        focusedBorder: _inputBorder(ScoutiqColors.primary, 1.4),
        errorBorder: _inputBorder(ScoutiqColors.error),
        focusedErrorBorder: _inputBorder(ScoutiqColors.error, 1.4),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ScoutiqColors.primary,
        selectionColor: ScoutiqColors.primary.withValues(alpha: 0.28),
        selectionHandleColor: ScoutiqColors.primary,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ScoutiqColors.surface,
        selectedColor: ScoutiqColors.primaryContainer,
        disabledColor: ScoutiqColors.surface,
        surfaceTintColor: Colors.transparent,
        checkmarkColor: ScoutiqColors.primary,
        deleteIconColor: ScoutiqColors.textSecondary,
        side: const BorderSide(color: ScoutiqColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        labelStyle: ScoutiqText.label(size: 13),
        secondaryLabelStyle: ScoutiqText.label(
          size: 13,
          color: ScoutiqColors.primary,
        ),
        shape: const StadiumBorder(),
        iconTheme: const IconThemeData(color: ScoutiqColors.primary, size: 18),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ScoutiqColors.backgroundElevated,
        modalBackgroundColor: ScoutiqColors.backgroundElevated,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Color(0xB3000000),
        showDragHandle: false,
        dragHandleColor: ScoutiqColors.borderStrong,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ScoutiqRadii.sheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ScoutiqColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.card),
          side: const BorderSide(color: ScoutiqColors.border),
        ),
        titleTextStyle: ScoutiqText.title(size: 19, weight: FontWeight.w800),
        contentTextStyle: ScoutiqText.body(size: 14.5),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ScoutiqColors.surfaceHigh,
        actionTextColor: ScoutiqColors.primary,
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        contentTextStyle: ScoutiqText.label(size: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.tile),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: ScoutiqColors.border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: ScoutiqColors.textSecondary,
        textColor: ScoutiqColors.textPrimary,
        titleTextStyle: ScoutiqText.label(size: 15),
        subtitleTextStyle: ScoutiqText.body(size: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.tile),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ScoutiqColors.onPrimary
              : ScoutiqColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ScoutiqColors.primary
              : ScoutiqColors.surfaceHigh,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ScoutiqColors.primary
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(ScoutiqColors.onPrimary),
        side: const BorderSide(color: ScoutiqColors.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? ScoutiqColors.primary
              : ScoutiqColors.textMuted,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: ScoutiqColors.primary,
        inactiveTrackColor: ScoutiqColors.surfaceHigh,
        thumbColor: ScoutiqColors.textPrimary,
        overlayColor: ScoutiqColors.primary.withValues(alpha: 0.12),
        valueIndicatorColor: ScoutiqColors.surfaceHigh,
        valueIndicatorTextStyle: ScoutiqText.label(size: 12),
        trackHeight: 4,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ScoutiqColors.primary,
        linearTrackColor: ScoutiqColors.surfaceLight,
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: ScoutiqColors.textPrimary,
        unselectedLabelColor: ScoutiqColors.textMuted,
        indicatorColor: ScoutiqColors.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: ScoutiqColors.border,
        labelStyle: ScoutiqText.label(size: 14, weight: FontWeight.w700),
        unselectedLabelStyle: ScoutiqText.label(size: 14),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: ScoutiqColors.background,
        selectedItemColor: ScoutiqColors.primary,
        unselectedItemColor: ScoutiqColors.textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: ScoutiqText.label(size: 11.5),
        unselectedLabelStyle: ScoutiqText.label(size: 11.5),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ScoutiqColors.surfaceLight,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        textStyle: ScoutiqText.label(size: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.tile),
          side: const BorderSide(color: ScoutiqColors.border),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: ScoutiqText.label(size: 14.5),
        menuStyle: MenuStyle(
          backgroundColor:
              const WidgetStatePropertyAll(ScoutiqColors.surfaceLight),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ScoutiqRadii.tile),
            ),
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ScoutiqColors.surfaceHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: ScoutiqText.label(size: 12),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: ScoutiqColors.primary,
        textColor: ScoutiqColors.onPrimary,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: ScoutiqColors.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: ScoutiqColors.surface,
        headerForegroundColor: ScoutiqColors.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ScoutiqRadii.card),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          Colors.white.withValues(alpha: 0.18),
        ),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(3),
      ),
    );
  }
}

/// Eski ekranların kullandığı takma adlar — yeni kodda [ScoutiqColors] kullanın.
const Color kScaffoldDark = ScoutiqColors.background;
const Color kElevatedCard = ScoutiqColors.surface;
const Color kPitchGreen = ScoutiqColors.primary;

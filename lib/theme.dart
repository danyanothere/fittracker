import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'domain/daily_planner.dart';

// Три состояния мышцы. Границы те же, что в алгоритме плана, а не свои:
// ниже minReadiness планировщик мышцу не нагружает.
enum MuscleState {
  tired('Устала'),
  recovering('Восстанавливается'),
  ready('Готова');

  const MuscleState(this.label);
  final String label;

  static MuscleState of(double readiness) => readiness < DailyPlanner.minReadiness
      ? tired
      : readiness < DailyPlanner.readyAt
          ? recovering
          : ready;
}

// Цвета брендбука. neon остаётся на главных кнопках в обеих темах, а для
// текста, графиков и мелких знаков есть accent с нужным контрастом.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.background,
    required this.card,
    required this.high,
    required this.text,
    required this.muted,
    required this.line,
    required this.border,
    required this.accent,
    required this.blue,
    required this.match,
    required this.tired,
    required this.error,
    required this.bodyIdle,
    required this.bodySkin,
    required this.bodyTone,
    required this.shadow,
  });

  static const neon = Color(0xFFB8FF36);
  static const onNeon = Color(0xFF0A0A0B);

  final Color background, card, high, text, muted, line, border;
  final Color accent, blue, match, tired, error;
  final Color bodyIdle, bodySkin, shadow;
  final Color bodyTone; // оттенок серого 3D-манекена

  static const dark = Palette(
    background: Color(0xFF0A0A0B),
    card: Color(0xFF141517),
    high: Color(0xFF1D1F22),
    text: Color(0xFFF4F5F2),
    muted: Color(0xFFA5ABA8),
    line: Color(0xFF303337),
    border: Color(0xFF777E7B),
    accent: neon,
    blue: Color(0xFF73BFFF),
    match: Color(0xFFFFC65C),
    tired: Color(0xFFFF9B66),
    error: Color(0xFFFF777D),
    bodyIdle: Color(0xFF4A4E53),
    bodySkin: Color(0xFF303337),
    bodyTone: Color(0xFF8A9096),
    shadow: Color(0x00000000),
  );

  static const light = Palette(
    background: Color(0xFFF5F6F3),
    card: Color(0xFFFFFFFF),
    high: Color(0xFFE9ECE7),
    text: Color(0xFF171A17),
    muted: Color(0xFF515951),
    line: Color(0xFFD8DDD7),
    border: Color(0xFF747C73),
    accent: Color(0xFF426900),
    blue: Color(0xFF155B9D),
    match: Color(0xFF865500),
    tired: Color(0xFFA64212),
    error: Color(0xFFB42332),
    bodyIdle: Color(0xFFC3C9C2),
    bodySkin: Color(0xFFD8DDD7),
    bodyTone: Color(0xFFF4F6F3),
    shadow: Color(0x0F171A17),
  );

  Color state(MuscleState s) => switch (s) {
        MuscleState.tired => tired,
        MuscleState.recovering => blue,
        MuscleState.ready => accent,
      };

  Color readiness(double v) => state(MuscleState.of(v));

  Color day(PlanType type) => switch (type) {
        PlanType.strength => accent,
        PlanType.recovery => blue,
        PlanType.match => match,
      };

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      background: mix(background, other.background),
      card: mix(card, other.card),
      high: mix(high, other.high),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      border: mix(border, other.border),
      accent: mix(accent, other.accent),
      blue: mix(blue, other.blue),
      match: mix(match, other.match),
      tired: mix(tired, other.tired),
      error: mix(error, other.error),
      bodyIdle: mix(bodyIdle, other.bodyIdle),
      bodySkin: mix(bodySkin, other.bodySkin),
      bodyTone: mix(bodyTone, other.bodyTone),
      shadow: mix(shadow, other.shadow),
    );
  }
}

extension PaletteContext on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

const displayFont = 'Sofia Sans Extra Condensed';
const bodyFont = 'Sofia Sans';

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? Palette.dark : Palette.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: dark ? Palette.onNeon : Colors.white,
    primaryContainer: Palette.neon,
    onPrimaryContainer: Palette.onNeon,
    secondary: c.blue,
    onSecondary: dark ? Palette.onNeon : Colors.white,
    secondaryContainer: c.high,
    onSecondaryContainer: c.text,
    surface: c.background,
    onSurface: c.text,
    onSurfaceVariant: c.muted,
    surfaceContainerLowest: c.card,
    surfaceContainerLow: c.card,
    surfaceContainer: c.card,
    surfaceContainerHigh: c.card,
    surfaceContainerHighest: c.high,
    outline: c.border,
    outlineVariant: c.line,
    error: c.error,
    onError: dark ? Palette.onNeon : Colors.white,
    errorContainer: Color.alphaBlend(c.error.withValues(alpha: 0.14), c.card),
    onErrorContainer: c.error,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: bodyFont);

  TextStyle display(double size, double line, FontWeight weight, [double spacing = 0]) =>
      TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: weight,
        height: line / size,
        letterSpacing: spacing,
        color: c.text,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
  TextStyle body(double size, double line, FontWeight weight) => TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: weight,
        height: line / size,
        letterSpacing: 0,
        color: c.text,
      );
  final button = body(17, 24, FontWeight.w600).copyWith(color: null);
  final buttonText = TextStyle(
      fontFamily: bodyFont, fontSize: button.fontSize, fontWeight: button.fontWeight);
  RoundedRectangleBorder round(double r, [BorderSide side = BorderSide.none]) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r), side: side);
  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: c.background,
    textTheme: base.textTheme.copyWith(
      displayLarge: display(112, 112, FontWeight.w800),
      displayMedium: display(76, 76, FontWeight.w800),
      displaySmall: display(56, 56, FontWeight.w800),
      headlineMedium: display(44, 44, FontWeight.w800),
      headlineSmall: display(32, 34, FontWeight.w800),
      titleLarge: display(26, 28, FontWeight.w800),
      titleMedium: body(17, 24, FontWeight.w600),
      titleSmall: body(15, 20, FontWeight.w600),
      bodyLarge: body(17, 24, FontWeight.w400),
      bodyMedium: body(17, 24, FontWeight.w400),
      bodySmall: body(15, 20, FontWeight.w400),
      labelLarge: body(17, 24, FontWeight.w600),
      labelMedium: body(13, 16, FontWeight.w500),
      labelSmall: body(13, 16, FontWeight.w500),
    ),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values) p: const _SlideFade(),
    }),
    iconTheme: IconThemeData(color: c.text, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 72,
      titleSpacing: 20,
      titleTextStyle: display(40, 40, FontWeight.w800),
      systemOverlayStyle: overlayFor(brightness),
    ),
    cardTheme: CardThemeData(
      color: c.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: round(20),
    ),
    chipTheme: ChipThemeData(
      shape: round(12),
      side: BorderSide.none,
      backgroundColor: c.card,
      selectedColor: Palette.neon,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      labelStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
              (s) => s.contains(WidgetState.selected) ? Palette.onNeon : c.text)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.card,
      prefixIconColor: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.error)
          ? c.error
          : s.contains(WidgetState.focused)
              ? c.accent
              : c.muted),
      suffixIconColor: c.muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: TextStyle(color: c.muted),
      floatingLabelStyle: TextStyle(color: c.muted),
      errorStyle: TextStyle(fontFamily: bodyFont, fontSize: 15, height: 20 / 14, color: c.error),
      errorMaxLines: 3,
      border: field(c.border, 1),
      enabledBorder: field(c.border, 1),
      disabledBorder: field(c.line, 1),
      focusedBorder: field(c.accent, 2),
      errorBorder: field(c.error, 1),
      focusedErrorBorder: field(c.error, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.neon,
        foregroundColor: Palette.onNeon,
        disabledBackgroundColor: c.line,
        disabledForegroundColor: c.muted,
        minimumSize: const Size.fromHeight(56),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        // на светлом фоне неону нужен контур, чтобы кнопка не терялась
        shape: round(16, dark ? BorderSide.none : BorderSide(color: c.accent)),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        minimumSize: const Size(48, 48),
        shape: round(16),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: c.high,
        foregroundColor: c.text,
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(color: c.border),
        shape: round(16),
        textStyle: buttonText,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: WidgetStatePropertyAll(BorderSide(color: c.line)),
        shape: WidgetStatePropertyAll(round(16)),
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Palette.neon : c.card),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Palette.onNeon : c.text),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.border),
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Palette.onNeon : c.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Palette.neon : c.high),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.accent,
      inactiveTrackColor: c.line,
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
      thumbColor: c.accent,
      trackHeight: 8,
    ),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: c.accent, linearTrackColor: c.line),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Palette.neon,
      foregroundColor: Palette.onNeon,
      elevation: 0,
      shape: round(16, dark ? BorderSide.none : BorderSide(color: c.accent)),
      extendedTextStyle: buttonText,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.background,
      dragHandleColor: c.border,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.high,
      titleTextStyle: body(22, 28, FontWeight.w700),
      contentTextStyle: body(17, 24, FontWeight.w400),
      shape: round(28),
    ),
    datePickerTheme: DatePickerThemeData(backgroundColor: c.card, shape: round(28)),
    timePickerTheme: TimePickerThemeData(backgroundColor: c.card, shape: round(28)),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? c.high : c.text,
      contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontWeight: FontWeight.w500,
          color: dark ? c.text : c.card,
          fontSize: 17),
      shape: round(16),
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1),
  );
}

// Короткий заголовок узкими заглавными. Диктору отдаётся обычный текст.
class Heading extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? align;
  const Heading(this.text, {super.key, this.style, this.align});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), semanticsLabel: text, style: style, textAlign: align);
}

SystemUiOverlayStyle overlayFor(Brightness b) =>
    (b == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor:
          (b == Brightness.dark ? Palette.dark : Palette.light).background,
    );

// переход между экранами: 12 px вверх и проявление
class _SlideFade extends PageTransitionsBuilder {
  const _SlideFade();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 240);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondary, Widget child) {
    final t = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    if (MediaQuery.disableAnimationsOf(context)) {
      return FadeTransition(opacity: t, child: child);
    }
    return FadeTransition(
      opacity: t,
      child: AnimatedBuilder(
        animation: t,
        builder: (_, child) =>
            Transform.translate(offset: Offset(0, 12 * (1 - t.value)), child: child),
        child: child,
      ),
    );
  }
}

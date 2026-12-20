// ZING v2 design tokens.
//
// Values come straight from the "ZING Customer v2" Figma file (collection
// "Color", modes Light and Dark; text styles; effect styles). The Store Owner
// v2 and Admin v2 files reuse the same tokens and add a few (status/info,
// chart/*), which are included here too.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Semantic colours for one theme mode. Read with `ZC.of(context)`.
@immutable
class ZC extends ThemeExtension<ZC> {
  const ZC({
    required this.canvas,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.inverse,
    required this.text,
    required this.text2,
    required this.text3,
    required this.textInverse,
    required this.textBrand,
    required this.borderSubtle,
    required this.borderStrong,
    required this.primarySoft,
    required this.heroBg,
    required this.glow1,
    required this.heroTextMuted,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.error,
    required this.errorSoft,
    required this.info,
    required this.infoSoft,
    required this.rating,
    required this.navBg,
    required this.navIcon,
    required this.scrim,
    required this.isDark,
  });

  // Brand colours are the same in both modes.
  static const primary = Color(0xFF5856D6);
  static const primaryLight = Color(0xFF7D7AFF);
  static const primaryDark = Color(0xFF3634A3);
  static const secondary = Color(0xFFFF2D55);
  static const accent = Color(0xFF32ADE6);
  static const onBrand = Colors.white;
  static const heroText = Colors.white;
  static const glow2 = Color(0xFFFF2D55);
  static const glow3 = Color(0xFF32ADE6);
  static const chart1 = Color(0xFF5856D6);
  static const chart2 = Color(0xFF32ADE6);
  static const chart3 = Color(0xFFFF2D55);

  final Color canvas, surface, surface2, surface3, inverse;
  final Color text, text2, text3, textInverse, textBrand;
  final Color borderSubtle, borderStrong, primarySoft;
  final Color heroBg, glow1, heroTextMuted;
  final Color success, successSoft, warning, warningSoft, error, errorSoft, info, infoSoft, rating;
  final Color navBg, navIcon, scrim;
  final bool isDark;

  static const light = ZC(
    canvas: Color(0xFFF4F4F9),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFECECF3),
    surface3: Color(0xFFDADAE5),
    inverse: Color(0xFF101018),
    text: Color(0xFF0D0D15),
    text2: Color(0xFF5C5C70),
    text3: Color(0xFF9696AA),
    textInverse: Color(0xFFFFFFFF),
    textBrand: Color(0xFF5856D6),
    borderSubtle: Color(0xFFE5E5EE),
    borderStrong: Color(0xFFC9C9D6),
    primarySoft: Color(0xFFECEBFF),
    heroBg: Color(0xFF3634A3),
    glow1: Color(0xFF7D7AFF),
    heroTextMuted: Color(0xFFDCDBFF),
    success: Color(0xFF16A34A),
    successSoft: Color(0xFFE2F7EA),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFFF3DA),
    error: Color(0xFFE5372C),
    errorSoft: Color(0xFFFFE7E5),
    info: Color(0xFF2563EB),
    infoSoft: Color(0xFFE3ECFF),
    rating: Color(0xFFFFB020),
    navBg: Color(0xFF111119),
    navIcon: Color(0xFF8C8CA4),
    scrim: Color(0xFF07061A),
    isDark: false,
  );

  static const dark = ZC(
    canvas: Color(0xFF08080E),
    surface: Color(0xFF14141D),
    surface2: Color(0xFF1E1E2A),
    surface3: Color(0xFF2E2E3D),
    inverse: Color(0xFFF4F4F9),
    text: Color(0xFFF5F5FA),
    text2: Color(0xFFA6A6BC),
    text3: Color(0xFF6C6C82),
    textInverse: Color(0xFF0D0D15),
    textBrand: Color(0xFF7D7AFF),
    borderSubtle: Color(0xFF24242F),
    borderStrong: Color(0xFF3A3A4A),
    primarySoft: Color(0xFF232150),
    heroBg: Color(0xFF121031),
    glow1: Color(0xFF5856D6),
    heroTextMuted: Color(0xFFB7B6E3),
    success: Color(0xFF34D399),
    successSoft: Color(0xFF10301F),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF33270C),
    error: Color(0xFFFF6B61),
    errorSoft: Color(0xFF3A1512),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF14233D),
    rating: Color(0xFFFFC14D),
    navBg: Color(0xFF23232F),
    navIcon: Color(0xFF8C8CA4),
    scrim: Color(0xFF000000),
    isDark: true,
  );

  static ZC of(BuildContext context) =>
      Theme.of(context).extension<ZC>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  ZC copyWith() => this;

  @override
  ZC lerp(ThemeExtension<ZC>? other, double t) => (other is ZC && t > 0.5) ? other : this;
}

/// Text styles from the Figma file (Plus Jakarta Sans).
class ZT {
  ZT._();
  static TextStyle _s(double size, FontWeight w, double lh, double lsPercent) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: w,
        height: lh / 100,
        letterSpacing: size * lsPercent / 100,
      );

  static final displayXL = _s(44, FontWeight.w800, 108, -3);
  static final displayL = _s(34, FontWeight.w800, 112, -2.5);
  static final titleL = _s(24, FontWeight.w700, 124, -1.5);
  static final titleM = _s(20, FontWeight.w700, 128, -1);
  static final titleS = _s(17, FontWeight.w700, 130, -0.5);
  static final bodyL = _s(16, FontWeight.w500, 140, 0);
  static final bodyM = _s(15, FontWeight.w400, 148, 0);
  static final bodyS = _s(13, FontWeight.w500, 140, 0);
  static final labelL = _s(16, FontWeight.w700, 124, -0.5);
  static final labelM = _s(14, FontWeight.w600, 124, 0);
  static final labelS = _s(12, FontWeight.w700, 120, 0);
  static final caption = _s(12, FontWeight.w600, 130, 0);
  static final overline = _s(12, FontWeight.w700, 120, 10);
  static final priceL = _s(30, FontWeight.w800, 110, -2);
  static final priceM = _s(20, FontWeight.w800, 120, -1);
  static final priceS = _s(17, FontWeight.w800, 120, -0.5);
  static final micro = _s(10, FontWeight.w700, 120, 0);
  static final metricXL = _s(36, FontWeight.w800, 110, -2.5);

  static TextTheme textTheme(Color color) => GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: color,
        displayColor: color,
      );
}

/// Effect styles from the Figma file.
class ZShadow {
  ZShadow._();
  static const _ink = Color(0xFF1A1840);
  static List<BoxShadow> card(BuildContext c) => ZC.of(c).isDark
      ? const []
      : [
          BoxShadow(color: _ink.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4)),
          BoxShadow(color: _ink.withValues(alpha: 0.04), blurRadius: 3, offset: const Offset(0, 1)),
        ];
  static List<BoxShadow> float(BuildContext c) => [
        BoxShadow(
            color: (ZC.of(c).isDark ? Colors.black : _ink).withValues(alpha: ZC.of(c).isDark ? 0.5 : 0.18),
            blurRadius: 44,
            offset: const Offset(0, 18)),
        BoxShadow(color: _ink.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4)),
      ];
  static List<BoxShadow> brand = [
    BoxShadow(color: ZC.primary.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, 12)),
  ];
}

/// Money, shown the way the designs show it: "Rs 24,500".
String rs(num? v) {
  final n = (v ?? 0).round();
  final s = n.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return '${n < 0 ? '-' : ''}Rs $s';
}

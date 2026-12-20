// ZING v2 component kit: the Flutter versions of the building blocks used in
// the v2 Figma files (hero, sheet, floating nav, pill buttons, chips, cards,
// rows, inputs, sheets, dialogs, toasts and empty states).
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'tokens.dart';

export 'package:lucide_icons_flutter/lucide_icons.dart';
export 'tokens.dart';

// ---------------------------------------------------------------- backgrounds

/// Deep indigo "aurora": hero background with soft colour glows and stars.
class ZAurora extends StatelessWidget {
  const ZAurora({super.key, this.child, this.stars = true, this.strong = true});
  final Widget? child;
  final bool stars;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return CustomPaint(
      painter: _AuroraPainter(c.heroBg, c.glow1, strong: strong, stars: stars),
      child: child,
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.bg, this.g1, {required this.strong, required this.stars});
  final Color bg, g1;
  final bool strong, stars;

  void _glow(Canvas canvas, Offset c, double r, Color color, double a) {
    final p = Paint()
      ..shader = ui.Gradient.radial(c, r, [color.withValues(alpha: a), color.withValues(alpha: 0)]);
    canvas.drawCircle(c, r, p);
  }

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = bg);
    final h = s.height;
    _glow(canvas, Offset(s.width * 0.78, h * 0.02), s.width * 0.75, g1, strong ? 0.95 : 0.7);
    _glow(canvas, Offset(-s.width * 0.05, h * 0.62), s.width * 0.6, ZC.glow2, strong ? 0.55 : 0.4);
    _glow(canvas, Offset(s.width * 0.95, h * 0.85), s.width * 0.5, ZC.glow3, strong ? 0.45 : 0.3);
    if (stars) {
      final p = Paint()..color = Colors.white.withValues(alpha: 0.7);
      for (final st in const [
        [46.0, 118.0, 1.5],
        [322.0, 92.0, 1.0],
        [288.0, 210.0, 1.5],
        [90.0, 250.0, 1.0],
        [360.0, 300.0, 1.0],
      ]) {
        if (st[1] < h - 30) canvas.drawCircle(Offset(st[0] / 393 * s.width, st[1]), st[2], p);
      }
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter o) => o.bg != bg || o.g1 != g1;
}

/// Soft tinted glows on the canvas, used behind plain (non-hero) screens.
class ZTint extends StatelessWidget {
  const ZTint({super.key});
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _TintPainter(c.glow1, c.isDark),
      ),
    );
  }
}

class _TintPainter extends CustomPainter {
  _TintPainter(this.g1, this.dark);
  final Color g1;
  final bool dark;
  @override
  void paint(Canvas canvas, Size s) {
    void g(Offset c, double r, Color col, double a) => canvas.drawCircle(
        c, r, Paint()..shader = ui.Gradient.radial(c, r, [col.withValues(alpha: a), col.withValues(alpha: 0)]));
    g(Offset(s.width * 0.9, 20), 260, g1, dark ? 0.18 : 0.22);
    g(Offset(-20, 60), 200, ZC.glow2, dark ? 0.08 : 0.10);
  }

  @override
  bool shouldRepaint(_TintPainter o) => o.dark != dark;
}

/// A scrolling screen with an aurora hero at the top and the content on a
/// rounded sheet that overlaps it (the main v2 layout).
class ZHeroScaffold extends StatelessWidget {
  const ZHeroScaffold({
    super.key,
    required this.hero,
    required this.body,
    this.overlap = 32,
    this.bottom,
    this.floating,
    this.onRefresh,
    this.controller,
    this.sheetPadding = const EdgeInsets.only(top: 8, bottom: 140),
  });

  final Widget hero;
  final List<Widget> body;
  final double overlap;
  final Widget? bottom;
  final Widget? floating;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;
  final EdgeInsets sheetPadding;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget list = CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: ZAurora(
            child: Padding(
              padding: EdgeInsets.only(bottom: overlap),
              child: SafeArea(bottom: false, child: hero),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Transform.translate(
            offset: Offset(0, -overlap),
            child: Container(
              decoration: BoxDecoration(
                color: c.canvas,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              padding: sheetPadding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
            ),
          ),
        ),
      ],
    );
    if (onRefresh != null) list = RefreshIndicator(onRefresh: onRefresh!, child: list);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.canvas,
        extendBody: true,
        body: Stack(children: [
          Positioned.fill(child: list),
          if (floating != null) floating!,
        ]),
        bottomNavigationBar: bottom,
      ),
    );
  }
}

/// Plain v2 screen: canvas colour with faint glows, a header and a body.
class ZPlainScaffold extends StatelessWidget {
  const ZPlainScaffold({super.key, required this.child, this.bottom, this.floating, this.tint = true});
  final Widget child;
  final Widget? bottom;
  final Widget? floating;
  final bool tint;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: c.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.canvas,
        extendBody: true,
        body: Stack(children: [
          if (tint) const Positioned.fill(child: ZTint()),
          Positioned.fill(child: SafeArea(bottom: false, child: child)),
          if (floating != null) floating!,
        ]),
        bottomNavigationBar: bottom,
      ),
    );
  }
}

// ------------------------------------------------------------------- buttons

enum ZBtnKind { primary, dark, soft, muted, danger, dangerSoft, glass, white, outline }

class ZButton extends StatelessWidget {
  const ZButton(
    this.label, {
    super.key,
    this.onPressed,
    this.kind = ZBtnKind.primary,
    this.icon,
    this.arrow = false,
    this.small = false,
    this.loading = false,
    this.expand = true,
    this.height,
  });

  final String label;
  final VoidCallback? onPressed;
  final ZBtnKind kind;
  final IconData? icon;
  final bool arrow, small, loading, expand;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final h = height ?? (small ? 40.0 : 56.0);
    Color? bg;
    Color fg;
    Border? border;
    switch (kind) {
      case ZBtnKind.primary:
        bg = ZC.primary;
        fg = ZC.onBrand;
      case ZBtnKind.dark:
        bg = c.inverse;
        fg = c.textInverse;
      case ZBtnKind.soft:
        bg = c.primarySoft;
        fg = c.textBrand;
      case ZBtnKind.muted:
        bg = c.surface2;
        fg = c.text;
      case ZBtnKind.danger:
        bg = c.error;
        fg = ZC.onBrand;
      case ZBtnKind.dangerSoft:
        bg = c.errorSoft;
        fg = c.error;
      case ZBtnKind.glass:
        bg = Colors.white.withValues(alpha: 0.16);
        fg = ZC.heroText;
        border = Border.all(color: Colors.white.withValues(alpha: 0.28));
      case ZBtnKind.white:
        bg = Colors.white;
        fg = ZC.primary;
      case ZBtnKind.outline:
        bg = null;
        fg = c.text;
        border = Border.all(color: c.borderStrong, width: 1.5);
    }
    final disabled = onPressed == null || loading;
    final text = Text(label,
        style: (small ? ZT.labelM : ZT.labelL).copyWith(color: fg), maxLines: 1, overflow: TextOverflow.ellipsis);
    Widget content;
    if (loading) {
      content = SizedBox(
          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg));
    } else if (arrow) {
      // A non-expanding button sits in a row with unbounded width, where an
      // Expanded child would fail to lay out and take the whole bar with it.
      content = Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
        if (expand) Expanded(child: text) else Flexible(child: Padding(padding: const EdgeInsets.only(right: 16), child: text)),
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: Icon(LucideIcons.arrowRight, size: 18, color: fg),
        ),
      ]);
    } else {
      content = Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        if (icon != null) ...[Icon(icon, size: small ? 16 : 20, color: fg), const SizedBox(width: 8)],
        Flexible(child: text),
      ]);
    }
    final btn = AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: disabled && !loading ? 0.5 : 1,
      child: Container(
        height: h,
        padding: EdgeInsets.only(left: small ? 16 : 24, right: arrow ? 10 : (small ? 16 : 24)),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(h / 2),
          border: border,
          boxShadow: kind == ZBtnKind.primary && !small && !disabled ? ZShadow.brand : null,
        ),
        child: content,
      ),
    );
    return Semantics(
      button: true,
      label: label,
      child: _Press(
        onTap: disabled ? null : onPressed,
        child: expand ? SizedBox(width: double.infinity, child: btn) : btn,
      ),
    );
  }
}

/// Text link in brand colour ("Forgot password?", "Sign in").
class ZLink extends StatelessWidget {
  const ZLink(this.label, {super.key, this.onTap, this.color});
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(label, style: ZT.labelL.copyWith(color: color ?? ZC.of(context).textBrand)),
        ),
      );
}

/// Small scale-down on press for anything tappable.
class _Press extends StatefulWidget {
  const _Press({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
        onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          child: widget.child,
        ),
      );
}

class ZTap extends StatelessWidget {
  const ZTap({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _Press(onTap: onTap, child: child);
}

/// Round icon button (back, close, actions).
class ZCircle extends StatelessWidget {
  const ZCircle(
    this.icon, {
    super.key,
    this.onTap,
    this.size = 44,
    this.iconSize,
    this.glass = false,
    this.shadow = true,
    this.bg,
    this.color,
    this.dot = false,
    this.badge,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double? iconSize;
  final bool glass, shadow, dot;
  final Color? bg, color;
  final String? badge;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fg = color ?? (glass ? ZC.heroText : c.text);
    return Semantics(
      button: true,
      label: tooltip,
      child: _Press(
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: glass ? Colors.white.withValues(alpha: 0.16) : (bg ?? c.surface),
              shape: BoxShape.circle,
              border: glass ? Border.all(color: Colors.white.withValues(alpha: 0.24)) : null,
              boxShadow: shadow && !glass ? ZShadow.card(context) : null,
            ),
            child: Icon(icon, size: iconSize ?? (size <= 36 ? 16 : 20), color: fg),
          ),
          if (dot)
            Positioned(
              right: 7,
              top: 8,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: ZC.secondary,
                  shape: BoxShape.circle,
                  border: Border.all(color: glass ? c.heroBg : c.surface, width: 2),
                ),
              ),
            ),
          if (badge != null)
            Positioned(right: -3, top: -3, child: ZBadge(badge!)),
        ]),
      ),
    );
  }
}

class ZBadge extends StatelessWidget {
  const ZBadge(this.text, {super.key, this.color = ZC.secondary});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18),
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
        child: Text(text, style: ZT.micro.copyWith(color: ZC.onBrand)),
      );
}

// --------------------------------------------------------------- chips, pills

class ZChip extends StatelessWidget {
  const ZChip(this.label,
      {super.key, this.on = false, this.onTap, this.icon, this.glass = false, this.trailing, this.height = 38});
  final String label;
  final bool on, glass;
  final VoidCallback? onTap;
  final IconData? icon, trailing;
  final double height;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fg = on ? c.textInverse : (glass ? ZC.heroText : c.text);
    return _Press(
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: on ? c.inverse : (glass ? Colors.white.withValues(alpha: 0.14) : c.surface),
          borderRadius: BorderRadius.circular(height / 2),
          border: on
              ? null
              : Border.all(color: glass ? Colors.white.withValues(alpha: 0.22) : c.borderSubtle),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
          Text(label, style: ZT.labelM.copyWith(color: fg)),
          if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 14, color: fg)],
        ]),
      ),
    );
  }
}

enum ZTone { success, warning, error, brand, neutral, info }

class ZPill extends StatelessWidget {
  const ZPill(this.label, {super.key, this.tone = ZTone.success, this.dot = true, this.solidBg = false});
  final String label;
  final ZTone tone;
  final bool dot, solidBg;

  static (Color, Color) colors(BuildContext context, ZTone t) {
    final c = ZC.of(context);
    return switch (t) {
      ZTone.success => (c.successSoft, c.success),
      ZTone.warning => (c.warningSoft, c.warning),
      ZTone.error => (c.errorSoft, c.error),
      ZTone.brand => (c.primarySoft, c.textBrand),
      ZTone.neutral => (c.surface2, c.text2),
      ZTone.info => (c.infoSoft, c.info),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(context, tone);
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: solidBg ? Colors.white.withValues(alpha: 0.92) : bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
          const SizedBox(width: 6),
        ],
        Text(label, style: ZT.labelS.copyWith(color: fg)),
      ]),
    );
  }
}

class ZRating extends StatelessWidget {
  const ZRating(this.rating, {super.key, this.count, this.size = 14, this.color, this.mutedColor});
  final double? rating;
  final int? count;
  final double size;
  final Color? color, mutedColor;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final r = rating ?? 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, size: size + 2, color: c.rating),
      const SizedBox(width: 3),
      Text(r == 0 ? 'New' : r.toStringAsFixed(1),
          style: (size < 14 ? ZT.caption : ZT.labelM).copyWith(color: color ?? c.text)),
      if (count != null && count! > 0) ...[
        const SizedBox(width: 4),
        Text('(${compactCount(count!)})', style: ZT.bodyS.copyWith(color: mutedColor ?? c.text3)),
      ],
    ]);
  }
}

String compactCount(int n) {
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k';
  return '$n';
}

// ------------------------------------------------------------------ sections

class ZSection extends StatelessWidget {
  const ZSection(this.title, {super.key, this.sub, this.action, this.onAction, this.top = 28, this.bottomPad = 14});
  final String title;
  final String? sub;
  final String? action;
  final VoidCallback? onAction;
  final double top, bottomPad;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top, 20, bottomPad),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ZT.titleM.copyWith(color: c.text)),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub!, style: ZT.bodyS.copyWith(color: c.text2)),
            ],
          ]),
        ),
        if (onAction != null)
          _Press(
            onTap: onAction,
            child: Container(
              height: 32,
              padding: const EdgeInsets.only(left: 12, right: 6),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(16)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(action ?? 'See all', style: ZT.labelS.copyWith(color: c.text)),
                const SizedBox(width: 4),
                Icon(LucideIcons.arrowRight, size: 14, color: c.text),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ZOverline extends StatelessWidget {
  const ZOverline(this.text, {super.key, this.color, this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 10)});
  final String text;
  final Color? color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Text(text.toUpperCase(), style: ZT.overline.copyWith(color: color ?? ZC.of(context).text2)),
      );
}

/// White/surface rounded card.
class ZCard extends StatelessWidget {
  const ZCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 28,
    this.color,
    this.onTap,
    this.border,
    this.margin,
  });
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final double radius;
  final Color? color;
  final VoidCallback? onTap;
  final Color? border;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: border != null ? Border.all(color: border!, width: 1.5) : null,
      ),
      child: child,
    );
    return onTap == null ? box : _Press(onTap: onTap, child: box);
  }
}

/// Settings-style row: tinted icon tile, title, subtitle and a trailing part.
class ZRow extends StatelessWidget {
  const ZRow(
    this.icon,
    this.title, {
    super.key,
    this.sub,
    this.value,
    this.onTap,
    this.danger = false,
    this.toggle,
    this.onToggle,
    this.chevron = true,
    this.tile,
    this.iconColor,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? sub, value;
  final VoidCallback? onTap;
  final bool danger, chevron;
  final bool? toggle;
  final ValueChanged<bool>? onToggle;
  final Color? tile, iconColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: danger ? c.errorSoft : (tile ?? c.primarySoft),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 20, color: danger ? c.error : (iconColor ?? c.textBrand)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ZT.labelL.copyWith(color: danger ? c.error : c.text)),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub!,
                  style: ZT.bodyS.copyWith(color: c.text2), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ]),
        ),
        if (value != null) ...[
          const SizedBox(width: 8),
          Text(value!, style: ZT.labelM.copyWith(color: c.text3)),
        ],
        if (trailing != null) trailing!,
        if (toggle != null)
          ZToggle(toggle!, onChanged: onToggle)
        else if (chevron && trailing == null) ...[
          const SizedBox(width: 6),
          Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
        ],
      ]),
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap ?? (toggle != null && onToggle != null ? () => onToggle!(!toggle!) : null),
        child: row,
      ),
    );
  }
}

/// Rounded group of rows with inset dividers.
class ZGroup extends StatelessWidget {
  const ZGroup(this.children, {super.key, this.margin = const EdgeInsets.symmetric(horizontal: 20)});
  final List<Widget> children;
  final EdgeInsets margin;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Padding(
          padding: const EdgeInsets.only(left: 70, right: 16),
          child: Divider(height: 1, thickness: 1, color: c.borderSubtle),
        ));
      }
    }
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }
}

class ZToggle extends StatelessWidget {
  const ZToggle(this.on, {super.key, this.onChanged});
  final bool on;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Semantics(
      toggled: on,
      child: GestureDetector(
        onTap: onChanged == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onChanged!(!on);
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 52,
          height: 32,
          padding: const EdgeInsets.all(3),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: on ? ZC.primary : c.surface3,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 4, offset: Offset(0, 2))],
            ),
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------- inputs

/// Filled input with a small label above the value (64 high, radius 20).
class ZField extends StatefulWidget {
  const ZField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.icon,
    this.error,
    this.help,
    this.obscure = false,
    this.keyboard,
    this.onChanged,
    this.maxLines = 1,
    this.enabled = true,
    this.trailing,
    this.prefixText,
    this.inputFormatters,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
  });
  final String label;
  final TextEditingController? controller;
  final String? hint, error, help, prefixText;
  final IconData? icon;
  final bool obscure, enabled;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final Widget? trailing;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  @override
  State<ZField> createState() => _ZFieldState();
}

class _ZFieldState extends State<ZField> {
  final _focus = FocusNode();
  bool _hide = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final focused = _focus.hasFocus;
    final err = widget.error != null;
    final border = err ? c.error : (focused ? ZC.primary : Colors.transparent);
    final field = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      constraints: BoxConstraints(minHeight: widget.maxLines > 1 ? 110 : 64),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1.5),
      ),
      child: Row(crossAxisAlignment: widget.maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
        if (widget.icon != null) ...[
          Padding(
            padding: EdgeInsets.only(top: widget.maxLines > 1 ? 10 : 0),
            child: Icon(widget.icon, size: 20, color: focused ? c.textBrand : c.text2),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(widget.label,
                style: ZT.caption.copyWith(color: err ? c.error : (focused ? c.textBrand : c.text2))),
            const SizedBox(height: 2),
            TextField(
              controller: widget.controller,
              focusNode: _focus,
              enabled: widget.enabled,
              obscureText: widget.obscure && _hide,
              keyboardType: widget.keyboard,
              onChanged: widget.onChanged,
              maxLines: widget.obscure ? 1 : widget.maxLines,
              minLines: 1,
              inputFormatters: widget.inputFormatters,
              textInputAction: widget.textInputAction,
              onSubmitted: widget.onSubmitted,
              autofillHints: widget.autofillHints,
              cursorColor: ZC.primary,
              style: ZT.bodyL.copyWith(color: c.text),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                prefixText: widget.prefixText,
                prefixStyle: ZT.bodyL.copyWith(color: c.text2),
                hintText: widget.hint,
                hintStyle: ZT.bodyL.copyWith(color: c.text3),
              ),
            ),
          ]),
        ),
        if (widget.obscure)
          GestureDetector(
            onTap: () => setState(() => _hide = !_hide),
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(_hide ? LucideIcons.eyeOff : LucideIcons.eye, size: 20, color: c.text2),
            ),
          ),
        if (widget.trailing != null) widget.trailing!,
      ]),
    );
    if (widget.error == null && widget.help == null) return field;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      field,
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (err) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(LucideIcons.circleAlert, size: 14, color: c.error),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(widget.error ?? widget.help!,
                style: ZT.bodyS.copyWith(color: err ? c.error : c.text3)),
          ),
        ]),
      ),
    ]);
  }
}

/// Search pill (white, with a round brand "go" button).
class ZSearchBar extends StatelessWidget {
  const ZSearchBar({
    super.key,
    this.hint = 'Search products, shops, categories',
    this.onTap,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.trailing,
    this.focusNode,
  });
  final String hint;
  final VoidCallback? onTap;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged, onSubmitted;
  final bool autofocus;
  final Widget? trailing;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final readOnly = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.only(left: 18, right: 6),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: ZShadow.card(context),
        ),
        child: Row(children: [
          Icon(LucideIcons.search, size: 20, color: c.text2),
          const SizedBox(width: 12),
          Expanded(
            child: readOnly
                ? Text(hint, style: ZT.bodyM.copyWith(color: c.text3), maxLines: 1, overflow: TextOverflow.ellipsis)
                : TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.search,
                    cursorColor: ZC.primary,
                    style: ZT.bodyL.copyWith(color: c.text),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: hint,
                      hintStyle: ZT.bodyM.copyWith(color: c.text3),
                    ),
                  ),
          ),
          trailing ??
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: ZC.primary, shape: BoxShape.circle),
                child: const Icon(LucideIcons.arrowRight, size: 20, color: Colors.white),
              ),
        ]),
      ),
    );
  }
}

/// Segmented control (pill track with a raised selected segment).
class ZSegmented extends StatelessWidget {
  const ZSegmented({super.key, required this.items, required this.index, required this.onChanged, this.glass = false});
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool glass;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: glass ? Colors.white.withValues(alpha: 0.14) : c.surface2,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (i != index) {
                  HapticFeedback.selectionClick();
                  onChanged(i);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index ? (glass ? Colors.white : c.surface) : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: i == index && !glass ? ZShadow.card(context) : null,
                ),
                child: Text(items[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ZT.labelM.copyWith(
                        color: i == index
                            ? (glass ? ZC.primary : c.text)
                            : (glass ? ZC.heroText : c.text2))),
              ),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------- headers

/// Back button row with optional actions, then a big title (used on plain screens).
class ZTopBar extends StatelessWidget {
  const ZTopBar({
    super.key,
    this.title,
    this.over,
    this.sub,
    this.actions = const [],
    this.close = false,
    this.glass = false,
    this.big = true,
    this.onBack,
    this.showBack = true,
    this.bottomPad = 12,
  });
  final String? title, over, sub;
  final List<Widget> actions;
  final bool close, glass, big, showBack;
  final VoidCallback? onBack;
  final double bottomPad;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fg = glass ? ZC.heroText : c.text;
    final muted = glass ? c.heroTextMuted : c.text2;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 6, 20, bottomPad),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (showBack)
            ZCircle(close ? LucideIcons.x : LucideIcons.chevronLeft,
                glass: glass,
                tooltip: close ? 'Close' : 'Back',
                onTap: onBack ?? () => Navigator.of(context).maybePop()),
          const Spacer(),
          for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 10), actions[i]],
        ]),
        if (title != null) ...[
          const SizedBox(height: 18),
          if (over != null) ...[
            Text(over!.toUpperCase(), style: ZT.overline.copyWith(color: glass ? c.heroTextMuted : c.textBrand)),
            const SizedBox(height: 6),
          ],
          Text(title!, style: (big ? ZT.displayL : ZT.titleL).copyWith(color: fg)),
          if (sub != null) ...[
            const SizedBox(height: 6),
            Text(sub!, style: ZT.bodyM.copyWith(color: muted)),
          ],
        ],
      ]),
    );
  }
}

/// Title row used at the top of tab screens ("Orders", "Bag" ...).
class ZTabHeader extends StatelessWidget {
  const ZTabHeader(this.title, {super.key, this.sub, this.actions = const [], this.over, this.glass = false});
  final String title;
  final String? sub, over;
  final List<Widget> actions;
  final bool glass;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (over != null) ...[
              Text(over!.toUpperCase(), style: ZT.overline.copyWith(color: glass ? c.heroTextMuted : c.textBrand)),
              const SizedBox(height: 6),
            ],
            Text(title, style: ZT.displayL.copyWith(color: glass ? ZC.heroText : c.text)),
            if (sub != null) ...[
              const SizedBox(height: 4),
              Text(sub!, style: ZT.bodyM.copyWith(color: glass ? c.heroTextMuted : c.text2)),
            ],
          ]),
        ),
        for (final a in actions) ...[const SizedBox(width: 10), a],
      ]),
    );
  }
}

// ------------------------------------------------------------- bars & sheets

/// Floating rounded action bar pinned above the home indicator.
class ZActionBar extends StatelessWidget {
  const ZActionBar({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Positioned(
      left: 16,
      right: 16,
      bottom: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(32),
            boxShadow: ZShadow.float(context),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Opens a v2 bottom sheet (radius 36 top, grabber, optional title).
Future<T?> showZSheet<T>(
  BuildContext context, {
  String? title,
  Widget? right,
  required Widget Function(BuildContext) builder,
  bool scroll = false,
}) {
  final c = ZC.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.surface,
    barrierColor: c.scrim.withValues(alpha: 0.55),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(36))),
    builder: (ctx) {
      final body = Padding(
        padding: EdgeInsets.fromLTRB(24, 10, 24, 28 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: ZC.of(ctx).borderStrong, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 16),
          if (title != null) ...[
            Row(children: [
              Expanded(child: Text(title, style: ZT.titleL.copyWith(color: ZC.of(ctx).text))),
              if (right != null) right,
            ]),
            const SizedBox(height: 16),
          ],
          builder(ctx),
        ]),
      );
      return SafeArea(top: false, child: scroll ? SingleChildScrollView(child: body) : body);
    },
  );
}

/// Centered v2 dialog with a round tinted icon, title, body and stacked buttons.
Future<T?> showZDialog<T>(
  BuildContext context, {
  required IconData icon,
  ZTone tone = ZTone.error,
  required String title,
  required String body,
  required List<Widget> Function(BuildContext) actions,
  Widget? extra,
}) {
  final c = ZC.of(context);
  return showDialog<T>(
    context: context,
    barrierColor: c.scrim.withValues(alpha: 0.55),
    builder: (ctx) {
      final (bg, fg) = ZPill.colors(ctx, tone);
      return Dialog(
        backgroundColor: ZC.of(ctx).surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(icon, size: 32, color: fg),
            ),
            const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center, style: ZT.titleL.copyWith(color: ZC.of(ctx).text)),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: ZT.bodyM.copyWith(color: ZC.of(ctx).text2)),
            if (extra != null) ...[const SizedBox(height: 16), extra],
            const SizedBox(height: 20),
            for (final (i, a) in actions(ctx).indexed) ...[if (i > 0) const SizedBox(height: 10), a],
          ]),
        ),
      );
    },
  );
}

/// Simple yes/no confirm built on [showZDialog].
Future<bool> zConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  IconData icon = LucideIcons.trash2,
  ZTone tone = ZTone.error,
  String cancel = 'Cancel',
  bool danger = true,
}) async {
  final r = await showZDialog<bool>(context,
      icon: icon,
      tone: tone,
      title: title,
      body: body,
      actions: (ctx) => [
            ZButton(confirm,
                kind: danger ? ZBtnKind.danger : ZBtnKind.primary, onPressed: () => Navigator.pop(ctx, true)),
            ZButton(cancel, kind: ZBtnKind.muted, onPressed: () => Navigator.pop(ctx, false)),
          ]);
  return r ?? false;
}

/// Dark pill toast with a green tick (or red for errors).
void zToast(BuildContext context, String message, {bool error = false, String? action, VoidCallback? onAction}) {
  final c = ZC.of(context);
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: Colors.transparent,
    elevation: 0,
    margin: const EdgeInsets.fromLTRB(24, 0, 24, 100),
    padding: EdgeInsets.zero,
    duration: const Duration(seconds: 3),
    content: Center(
      child: Container(
        height: 52,
        padding: const EdgeInsets.only(left: 8, right: 18),
        decoration: BoxDecoration(
          color: c.inverse,
          borderRadius: BorderRadius.circular(26),
          boxShadow: ZShadow.float(context),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: error ? c.error : c.success, shape: BoxShape.circle),
            child: Icon(error ? LucideIcons.x : LucideIcons.check, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(message,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: ZT.labelM.copyWith(color: c.textInverse)),
          ),
          if (action != null) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () {
                m.hideCurrentSnackBar();
                onAction?.call();
              },
              child: Text(action, style: ZT.labelM.copyWith(color: ZC.primaryLight)),
            ),
          ],
        ]),
      ),
    ),
  ));
}

/// Illustrated empty state: soft halo, tilted brand tile with an icon.
class ZEmpty extends StatelessWidget {
  const ZEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.button,
    this.buttonIcon,
    this.onButton,
    this.top = 40,
    this.tone,
  });
  final IconData icon;
  final String title, body;
  final String? button;
  final IconData? buttonIcon;
  final VoidCallback? onButton;
  final double top;
  final Color? tone;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(32, top, 32, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 160,
          height: 160,
          child: Stack(alignment: Alignment.center, children: [
            Container(decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle)),
            Positioned(
              left: 0,
              top: 10,
              child: _blob(ZC.glow2.withValues(alpha: 0.25), 100),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: _blob(ZC.glow3.withValues(alpha: 0.25), 100),
            ),
            Transform.rotate(
              angle: -0.14,
              child: Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: tone ?? ZC.primary,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: ZShadow.brand,
                ),
                child: Icon(icon, size: 42, color: Colors.white),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center, style: ZT.titleL.copyWith(color: c.text)),
        const SizedBox(height: 14),
        Text(body, textAlign: TextAlign.center, style: ZT.bodyM.copyWith(color: c.text2)),
        if (button != null) ...[
          const SizedBox(height: 22),
          ZButton(button!, icon: buttonIcon, expand: false, onPressed: onButton),
        ],
      ]),
    );
  }

  Widget _blob(Color color, double d) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      );
}

/// Key/value line used in summaries ("Subtotal ... Rs 1,950").
class ZKV extends StatelessWidget {
  const ZKV(this.k, this.v, {super.key, this.big = false, this.valueColor});
  final String k, v;
  final bool big;
  final Color? valueColor;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(k, style: (big ? ZT.titleS : ZT.bodyM).copyWith(color: big ? c.text : c.text2))),
        Text(v, style: (big ? ZT.priceM : ZT.labelM).copyWith(color: valueColor ?? c.text)),
      ]),
    );
  }
}

class ZDivider extends StatelessWidget {
  const ZDivider({super.key, this.indent = 0});
  final double indent;
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, indent: indent, color: ZC.of(context).borderSubtle);
}

// ------------------------------------------------------------ media & avatars

/// Network photo with a neutral placeholder.
class ZPhoto extends StatelessWidget {
  const ZPhoto(this.url, {super.key, this.radius = 0, this.width, this.height, this.icon = LucideIcons.image});
  final String? url;
  final double radius;
  final double? width, height;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final ph = Container(
      width: width,
      height: height,
      color: c.surface2,
      alignment: Alignment.center,
      child: Icon(icon, size: 28, color: c.text3),
    );
    final u = url ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: u.isEmpty || !u.startsWith('http')
          ? ph
          : CachedNetworkImage(
              imageUrl: u,
              width: width,
              height: height,
              fit: BoxFit.cover,
              placeholder: (_, __) => ph,
              errorWidget: (_, __, ___) => ph,
            ),
    );
  }
}

class ZAvatar extends StatelessWidget {
  const ZAvatar({super.key, required this.name, this.url, this.size = 56, this.ring = false, this.color});
  final String name;
  final String? url;
  final double size;
  final bool ring;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final has = (url ?? '').startsWith('http');
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? ZC.primary,
        shape: BoxShape.circle,
        border: ring ? Border.all(color: Colors.white.withValues(alpha: 0.6), width: 3) : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: has
          ? CachedNetworkImage(imageUrl: url!, width: size, height: size, fit: BoxFit.cover)
          : Text(initials(name), style: (size > 60 ? ZT.titleL : ZT.labelL).copyWith(color: Colors.white)),
    );
  }
}

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, parts.first.length.clamp(0, 2)).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// The ZING "Z" mark on a rounded tile.
class ZLogo extends StatelessWidget {
  const ZLogo({super.key, this.size = 40, this.color = ZC.primary, this.bg = Colors.white});
  final double size;
  final Color color, bg;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.3)),
        alignment: Alignment.center,
        child: CustomPaint(size: Size(size * 0.56, size * 0.56 * 26 / 32), painter: _ZMark(color)),
      );
}

class _ZMark extends CustomPainter {
  _ZMark(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final sx = s.width / 32, sy = s.height / 26;
    final p = Paint()..color = color;
    final a = Path()
      ..moveTo(0, 0)
      ..lineTo(28.42 * sx, 0)
      ..lineTo(19.02 * sx, 16.15 * sy)
      ..lineTo(13.7 * sx, 8.18 * sy)
      ..lineTo(4.6 * sx, 8.18 * sy)
      ..close();
    final b = Path()
      ..moveTo(12.88 * sx, 9.2 * sy)
      ..lineTo(17.99 * sx, 17.17 * sy)
      ..lineTo(27.19 * sx, 17.17 * sy)
      ..lineTo(32 * sx, 25.25 * sy)
      ..lineTo(3.58 * sx, 25.25 * sy)
      ..close();
    canvas.drawPath(a, p);
    canvas.drawPath(b, p);
  }

  @override
  bool shouldRepaint(_ZMark o) => o.color != color;
}

/// Tinted square icon tile (used in lists, metrics, rows).
class ZIconTile extends StatelessWidget {
  const ZIconTile(this.icon, {super.key, this.size = 40, this.bg, this.fg, this.radius = 14, this.iconSize});
  final IconData icon;
  final double size, radius;
  final double? iconSize;
  final Color? bg, fg;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg ?? c.primarySoft, borderRadius: BorderRadius.circular(radius)),
      child: Icon(icon, size: iconSize ?? size / 2, color: fg ?? c.textBrand),
    );
  }
}

/// Grey shimmer-ish skeleton block for loading states.
class ZSkeleton extends StatefulWidget {
  const ZSkeleton({super.key, this.width, this.height = 16, this.radius = 12});
  final double? width;
  final double height, radius;
  @override
  State<ZSkeleton> createState() => _ZSkeletonState();
}

class _ZSkeletonState extends State<ZSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_a),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Error panel with a retry button (network errors).
class ZErrorState extends StatelessWidget {
  const ZErrorState({super.key, this.title = 'Can\u2019t connect', this.body, this.onRetry});
  final String title;
  final String? body;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => ZEmpty(
        icon: LucideIcons.wifiOff,
        title: title,
        body: body ?? 'Check your internet connection and try again.',
        button: onRetry == null ? null : 'Try again',
        buttonIcon: LucideIcons.rotateCw,
        onButton: onRetry,
      );
}

/// Turns a Supabase / Postgres error into a short sentence for the user.
String friendlyError(Object e) {
  final s = e.toString();
  final m = RegExp(r'message: ([^,}]+)').firstMatch(s);
  var msg = m?.group(1) ?? s;
  msg = msg.replaceFirst(RegExp(r'^(Exception|PostgrestException|AuthException|AuthApiException)[:(]\s*'), '');
  if (msg.contains('SocketException') || msg.contains('Failed host lookup')) {
    return 'No internet connection. Try again.';
  }
  if (msg.length > 140) msg = '${msg.substring(0, 140)}…';
  return msg;
}

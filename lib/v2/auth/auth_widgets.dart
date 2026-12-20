import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/config/env.dart';

import '../kit/kit.dart';

/// Aurora header + rounded sheet layout shared by the sign-in, sign-up,
/// verify and reset screens ("Intro & Sign in" page of Customer v2).
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.children,
    this.over,
    this.sub,
    this.leading,
    this.rightLabel,
    this.onRight,
    this.bottom,
  });

  final String title;
  final String? over, sub, rightLabel;
  final Widget? leading;
  final VoidCallback? onRight;
  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.surface,
        resizeToAvoidBottomInset: true,
        body: Stack(children: [
          const Positioned(left: 0, right: 0, top: 0, height: 320, child: ZAurora()),
          SafeArea(
            bottom: false,
            child: CustomScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 34),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      leading ??
                          ZCircle(LucideIcons.chevronLeft,
                              glass: true, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()),
                      const Spacer(),
                      if (rightLabel != null)
                        ZButton(rightLabel!, kind: ZBtnKind.glass, small: true, expand: false, onPressed: onRight),
                    ]),
                    const SizedBox(height: 18),
                    if (over != null) ...[
                      Text(over!.toUpperCase(), style: ZT.overline.copyWith(color: c.heroTextMuted)),
                      const SizedBox(height: 6),
                    ],
                    Text(title, style: ZT.displayL.copyWith(color: ZC.heroText)),
                    if (sub != null) ...[
                      const SizedBox(height: 6),
                      Text(sub!, style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
                    ],
                  ]),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  padding: EdgeInsets.fromLTRB(20, 22, 20, 24 + MediaQuery.of(context).padding.bottom),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ...children,
                    if (bottom != null) ...[const Spacer(), bottom!],
                  ]),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// "New to ZING? Create an account" style line.
class AuthSwitchLine extends StatelessWidget {
  const AuthSwitchLine(this.text, this.link, {super.key, required this.onTap});
  final String text, link;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(text, style: ZT.bodyM.copyWith(color: c.text2)),
      const SizedBox(width: 6),
      ZLink(link, onTap: onTap),
    ]);
  }
}

/// "or continue with" + Google / Apple buttons.
class SocialSignIn extends StatelessWidget {
  const SocialSignIn({super.key});

  Future<void> _go(BuildContext context, OAuthProvider p, String name) async {
    if (Env.oauthRedirectUrl.isEmpty) {
      zToast(context, '$name sign-in is not set up yet. Use email or phone.', error: true);
      return;
    }
    try {
      await Supabase.instance.client.auth.signInWithOAuth(p, redirectTo: Env.oauthRedirectUrl);
    } catch (e) {
      if (context.mounted) zToast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget btn(String letter, String name, OAuthProvider p) => Expanded(
          child: ZTap(
            onTap: () => _go(context, p, name),
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: c.borderStrong, width: 1.5),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.inverse, shape: BoxShape.circle),
                  child: Text(letter, style: ZT.micro.copyWith(color: c.textInverse)),
                ),
                const SizedBox(width: 10),
                Text(name, style: ZT.labelL.copyWith(color: c.text)),
              ]),
            ),
          ),
        );
    return Column(children: [
      Row(children: [
        Expanded(child: Divider(color: c.borderSubtle)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('or continue with', style: ZT.bodyS.copyWith(color: c.text3)),
        ),
        Expanded(child: Divider(color: c.borderSubtle)),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        btn('G', 'Google', OAuthProvider.google),
        const SizedBox(width: 12),
        btn('A', 'Apple', OAuthProvider.apple),
      ]),
    ]);
  }
}

/// Sri Lanka code box shown beside the mobile number field.
class CountryCodeBox extends StatelessWidget {
  const CountryCodeBox({super.key});
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Text('🇱🇰', style: TextStyle(fontSize: 16)),
        const SizedBox(width: 8),
        Text('+94', style: ZT.labelL.copyWith(color: c.text)),
        const SizedBox(width: 6),
        Icon(LucideIcons.chevronDown, size: 16, color: c.text2),
      ]),
    );
  }
}

/// Six-box one-time code input.
class OtpBoxes extends StatefulWidget {
  const OtpBoxes({super.key, required this.onChanged, this.error = false, this.onCompleted});
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final bool error;
  @override
  State<OtpBoxes> createState() => OtpBoxesState();
}

class OtpBoxesState extends State<OtpBoxes> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  void clear() {
    _ctrl.clear();
    widget.onChanged('');
    _focus.requestFocus();
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final v = _ctrl.text;
    return GestureDetector(
      onTap: () => _focus.requestFocus(),
      child: Stack(children: [
        Opacity(
          opacity: 0,
          child: SizedBox(
            height: 64,
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (s) {
                setState(() {});
                widget.onChanged(s);
                if (s.length == 6) widget.onCompleted?.call(s);
              },
            ),
          ),
        ),
        Row(children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.82,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface2,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      width: 1.5,
                      color: widget.error
                          ? c.error
                          : (_focus.hasFocus && i == v.length.clamp(0, 5) ? ZC.primary : Colors.transparent),
                    ),
                  ),
                  child: Text(i < v.length ? v[i] : (_focus.hasFocus && i == v.length ? '|' : ''),
                      style: ZT.titleL.copyWith(
                          color: i < v.length ? c.text : ZC.primary, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

/// Inline error line (red icon + text).
class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 6, top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(LucideIcons.circleAlert, size: 14, color: c.error)),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: ZT.bodyS.copyWith(color: c.error))),
      ]),
    );
  }
}

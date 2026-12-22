import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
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

/// Official four-colour Google "G" mark.
const _googleLogoSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>
<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>
<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>
<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>
</svg>''';

/// "or continue with" + Google / Apple buttons.
class SocialSignIn extends StatelessWidget {
  const SocialSignIn({super.key});

  Future<void> _go(BuildContext context, OAuthProvider p, String name) async {
    if (Env.oauthRedirectUrl.isEmpty) {
      zToast(context, '$name sign-in is not set up yet. Use email or phone.', error: true);
      return;
    }
    try {
      await Supabase.instance.client.auth.signInWithOAuth(p, redirectTo: Env.authCallbackUrl);
    } catch (e) {
      if (context.mounted) zToast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget btn(Widget logo, String name, OAuthProvider p) => Expanded(
          child: ZTap(
            onTap: () => _go(context, p, name),
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: c.borderStrong, width: 1.5),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(width: 22, height: 22, child: Center(child: logo)),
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
        btn(SvgPicture.string(_googleLogoSvg, width: 20, height: 20), 'Google', OAuthProvider.google),
        const SizedBox(width: 12),
        btn(FaIcon(FontAwesomeIcons.apple, size: 22, color: c.text), 'Apple', OAuthProvider.apple),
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

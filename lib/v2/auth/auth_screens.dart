// Customer v2 · "Intro & Sign in": onboarding, sign in (email / phone),
// verify code, sign up (choose role, your details), forgot password.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Service/ApiClient.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/config/env.dart';
import 'package:zing/screen/StartingScreens/LoginScreen.dart' show authErrorMessage;

import '../kit/kit.dart';
import '../routes.dart';
import 'auth_widgets.dart';

GoTrueClient get _auth => Supabase.instance.client.auth;

final _emailRe = RegExp(r"^[\w.+'-]+@[\w-]+(\.[\w-]+)+$");

/// Normalises a Sri Lankan mobile number to +94XXXXXXXXX, or null if invalid.
String? lkPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('94')) d = d.substring(2);
  if (d.startsWith('0')) d = d.substring(1);
  if (d.length != 9 || !d.startsWith('7')) return null;
  return '+94$d';
}

String prettyPhone(String e164) {
  final d = e164.replaceFirst('+94', '');
  if (d.length != 9) return e164;
  return '+94 ${d.substring(0, 2)} ${d.substring(2, 5)} ${d.substring(5)}';
}

Future<void> _markOnboardingSeen() async {
  final p = await SharedPreferences.getInstance();
  await p.setBool('onboarding_seen', true);
}

// =================================================================== onboarding

class V2Onboarding extends StatefulWidget {
  const V2Onboarding({super.key});
  @override
  State<V2Onboarding> createState() => _V2OnboardingState();
}

class _ObPage {
  const _ObPage(this.img, this.title, this.body, this.cardA, this.cardB);
  final String img, title, body;
  final (IconData, Color, String, String) cardA, cardB;
}

class _V2OnboardingState extends State<V2Onboarding> {
  final _pc = PageController();
  int _i = 0;

  static const _pages = [
    _ObPage(
      'assets/images/v2/onboarding_1.jpg',
      'Shops near you, in one app',
      'Browse local stores around you, compare prices and see what\u2019s open right now.',
      (LucideIcons.star, Color(0xFFFFB020), '4.8 rating', '1.2k reviews'),
      (LucideIcons.store, ZC.primary, 'TechHub Electronics', 'Open now · 1.2 km'),
    ),
    _ObPage(
      'assets/images/v2/onboarding_2.jpg',
      'Order from many shops at once',
      'Fill one bag from different shops. Each shop gets its own order.',
      (LucideIcons.shoppingBag, ZC.primary, '1 bag · 3 shops', 'Rs 47,250 total'),
      (LucideIcons.package, ZC.accent, '3 separate orders', 'One per shop'),
    ),
    _ObPage(
      'assets/images/v2/onboarding_3.jpg',
      'Delivery or pickup, your choice',
      'Track every order live, from Pending to Delivered, and chat with the shop.',
      (LucideIcons.bike, ZC.secondary, 'Out for delivery', 'Arriving in ~25 min'),
      (LucideIcons.messageCircle, ZC.primary, 'Message the shop', 'Replies in 10 min'),
    ),
  ];

  Future<void> _finish(String route) async {
    await _markOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
  }

  void _next() {
    if (_i < 2) {
      _pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final last = _i == 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.surface,
        body: Stack(children: [
          const Positioned.fill(child: ZAurora()),
          SafeArea(
            bottom: false,
            child: Column(children: [
              // progress bars
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(children: [
                  for (var k = 0; k < 3; k++) ...[
                    if (k > 0) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: k <= _i ? 1 : 0.35),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(children: [
                  const ZLogo(size: 40),
                  const SizedBox(width: 10),
                  Text('ZING', style: ZT.titleM.copyWith(color: Colors.white, letterSpacing: 4)),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: last ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: ZButton('Skip',
                        kind: ZBtnKind.glass, small: true, expand: false, onPressed: last ? null : () => _pc.jumpToPage(2)),
                  ),
                ]),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  itemCount: 3,
                  onPageChanged: (v) => setState(() => _i = v),
                  itemBuilder: (_, k) => _ObArt(page: _pages[k]),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
                ),
                padding: EdgeInsets.fromLTRB(20, 28, 20, 12 + MediaQuery.of(context).padding.bottom),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Column(
                      key: ValueKey(_i),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_pages[_i].title, style: ZT.displayL.copyWith(color: c.text)),
                        const SizedBox(height: 10),
                        Text(_pages[_i].body, style: ZT.bodyM.copyWith(color: c.text2)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!last)
                    ZButton('Next', arrow: true, onPressed: _next)
                  else ...[
                    ZButton('Create an account', arrow: true, onPressed: () => _finish(V2Routes.signUp)),
                    const SizedBox(height: 10),
                    ZButton('I already have an account', kind: ZBtnKind.muted, onPressed: () => _finish(V2Routes.signIn)),
                  ],
                  const SizedBox(height: 6),
                  Center(
                    child: ZLink('Browse as a guest', color: c.text, onTap: () => _finish(V2Routes.home)),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ObArt extends StatelessWidget {
  const _ObArt({required this.page});
  final _ObPage page;

  Widget _card(BuildContext context, (IconData, Color, String, String) d) {
    final c = ZC.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: ZShadow.float(context),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: d.$2, borderRadius: BorderRadius.circular(10)),
          child: Icon(d.$1, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(d.$3, style: ZT.labelM.copyWith(color: c.text)),
          Text(d.$4, style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = (box.maxHeight * 0.86).clamp(180.0, box.maxWidth - 80);
      return Center(
        child: SizedBox(
          width: box.maxWidth,
          height: box.maxHeight,
          child: Stack(alignment: Alignment.center, children: [
            Transform.rotate(
              angle: -0.07,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(40),
                child: Image.asset(page.img, width: size, height: size, fit: BoxFit.cover),
              ),
            ),
            Positioned(top: box.maxHeight * 0.12, right: 24, child: _card(context, page.cardA)),
            Positioned(bottom: box.maxHeight * 0.16, left: 16, child: _card(context, page.cardB)),
          ]),
        ),
      );
    });
  }
}

// ====================================================================== sign in

class V2SignIn extends StatefulWidget {
  const V2SignIn({super.key, this.initialPhone = false});
  final bool initialPhone;
  @override
  State<V2SignIn> createState() => _V2SignInState();
}

class _V2SignInState extends State<V2SignIn> {
  late int _tab = widget.initialPhone ? 1 : 0;
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _phone = TextEditingController();
  String? _error, _emailErr, _phoneErr;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _leave() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
    }
  }

  Future<void> _signInEmail() async {
    final email = _email.text.trim();
    setState(() {
      _error = null;
      _emailErr = _emailRe.hasMatch(email) ? null : 'Enter a valid email address.';
    });
    if (_emailErr != null) return;
    if (_pass.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _auth.signInWithPassword(email: email, password: _pass.text);
      await _markOnboardingSeen();
      if (!mounted) return;
      context.read<CustomUserProvider>().refreshUserData();
      Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      setState(() => _error = (e.code == 'invalid_credentials' || e.message.toLowerCase().contains('invalid login'))
          ? 'Incorrect email or password. Try again.'
          : authErrorMessage(e));
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final p = lkPhone(_phone.text);
    setState(() => _phoneErr = p == null ? 'Enter a Sri Lankan mobile number, like 77 123 4567.' : null);
    if (p == null) return;
    setState(() => _busy = true);
    try {
      await _auth.signInWithOtp(phone: p, shouldCreateUser: false);
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2VerifyCode(phone: p)));
    } on AuthException catch (e) {
      setState(() => _phoneErr = e.code == 'otp_disabled' || e.message.contains('Signups not allowed')
          ? 'No account uses this number. Create an account first.'
          : authErrorMessage(e));
    } catch (e) {
      setState(() => _phoneErr = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final email = _tab == 0;
    return AuthLayout(
      leading: const ZLogo(size: 44),
      rightLabel: 'Not now',
      onRight: _leave,
      over: 'Welcome back',
      title: 'Sign in to ZING',
      sub: email
          ? 'Pick up where you left off: your bag, orders and favourite shops.'
          : 'We\u2019ll text you a 6-digit code to sign in.',
      children: [
        ZSegmented(items: const ['Email', 'Phone'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 14),
        if (email) ...[
          ZField(
            label: 'Email address',
            icon: LucideIcons.mail,
            controller: _email,
            keyboard: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            error: _emailErr,
          ),
          const SizedBox(height: 12),
          ZField(
            label: 'Password',
            icon: LucideIcons.lock,
            controller: _pass,
            obscure: true,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _signInEmail(),
            error: _error,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: ZLink('Forgot password?',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => V2ForgotPassword(email: _email.text.trim())))),
          ),
          const SizedBox(height: 6),
          ZButton('Sign in', arrow: true, loading: _busy, onPressed: _signInEmail),
        ] else ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const CountryCodeBox(),
            const SizedBox(width: 10),
            Expanded(
              child: ZField(
                label: 'Mobile number',
                controller: _phone,
                hint: '77 123 4567',
                keyboard: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                onSubmitted: (_) => _sendCode(),
              ),
            ),
          ]),
          if (_phoneErr != null)
            ErrorLine(_phoneErr!)
          else
            Padding(
              padding: const EdgeInsets.only(left: 6, top: 8),
              child: Text('Standard SMS rates may apply.', style: ZT.bodyS.copyWith(color: c.text3)),
            ),
          const SizedBox(height: 16),
          ZButton('Send code', arrow: true, loading: _busy, onPressed: _sendCode),
        ],
        const SizedBox(height: 18),
        const SocialSignIn(),
        const SizedBox(height: 18),
        AuthSwitchLine('New to ZING?', 'Create an account',
            onTap: () => Navigator.of(context).pushReplacementNamed(V2Routes.signUp)),
      ],
    );
  }
}

// ================================================================== verify code

/// Step 2 of phone sign-in / sign-up.
class V2VerifyCode extends StatefulWidget {
  const V2VerifyCode({super.key, required this.phone, this.signUpData, this.ownerSignUp = false, this.linking = false});
  final String phone;

  /// Right after email sign-up: verifies the number and attaches it to the
  /// signed-in account, so the user can use "Sign in with phone" later.
  final bool linking;

  /// When set, a failed resend uses sign-up (creates the account with this data).
  final Map<String, dynamic>? signUpData;
  final bool ownerSignUp;
  @override
  State<V2VerifyCode> createState() => _V2VerifyCodeState();
}

class _V2VerifyCodeState extends State<V2VerifyCode> {
  final _boxes = GlobalKey<OtpBoxesState>();
  String _code = '';
  String? _error;
  bool _expired = false, _busy = false;
  int _left = 60;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _t?.cancel();
    _left = 60;
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _verify([String? v]) async {
    final code = v ?? _code;
    if (code.length != 6) {
      setState(() => _error = 'Enter all 6 digits.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.verifyOTP(
          phone: widget.phone, token: code, type: widget.linking ? OtpType.phoneChange : OtpType.sms);
      await _markOnboardingSeen();
      if (!mounted) return;
      final users = context.read<CustomUserProvider>();
      if (widget.signUpData != null) {
        final uid = _auth.currentUser?.id;
        if (uid != null) {
          await Supabase.instance.client.from('profiles').update({
            'name': widget.signUpData!['name'] ?? '',
            'phone_number': widget.phone,
            if ((widget.signUpData!['email'] ?? '').toString().isNotEmpty) 'email': widget.signUpData!['email'],
            if (widget.ownerSignUp) 'owner_requested': true,
          }).eq('id', uid);
        }
      }
      users.refreshUserData();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          widget.ownerSignUp ? V2Routes.ownerStart : V2Routes.home, (_) => false);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      final expired = e.code == 'otp_expired' || e.message.toLowerCase().contains('expired');
      setState(() {
        _expired = expired;
        _error = expired ? 'This code has expired. Request a new one.' : 'That code is not right. Check it and try again.';
      });
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      if (widget.linking) {
        await _auth.updateUser(UserAttributes(phone: widget.phone));
      } else {
        await _auth.signInWithOtp(
          phone: widget.phone,
          shouldCreateUser: widget.signUpData != null,
          data: widget.signUpData,
        );
      }
      _boxes.currentState?.clear();
      setState(() {
        _expired = false;
        _error = null;
        _code = '';
      });
      _startTimer();
      if (mounted) zToast(context, 'New code sent');
    } on AuthException catch (e) {
      setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final mm = (_left ~/ 60).toString();
    final ss = (_left % 60).toString().padLeft(2, '0');
    return AuthLayout(
      over: 'Step 2 of 2',
      title: 'Enter the code',
      sub: 'We sent a 6-digit code to ${prettyPhone(widget.phone)}.',
      children: [
        OtpBoxes(
          key: _boxes,
          error: _error != null,
          onChanged: (s) => setState(() {
            _code = s;
            if (_error != null && !_expired) _error = null;
          }),
          onCompleted: _expired ? null : _verify,
        ),
        if (_error != null)
          ErrorLine(_error!)
        else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(LucideIcons.clock, size: 14, color: c.text2),
              const SizedBox(width: 6),
              _left > 0
                  ? Text('Resend code in $mm:$ss', style: ZT.labelM.copyWith(color: c.text2))
                  : ZLink('Resend code', onTap: _busy ? null : _resend),
            ]),
          ),
        const SizedBox(height: 18),
        _expired
            ? ZButton('Send a new code', icon: LucideIcons.rotateCcw, loading: _busy, onPressed: _resend)
            : ZButton('Verify', arrow: true, loading: _busy, onPressed: () => _verify()),
        const SizedBox(height: 10),
        AuthSwitchLine('Wrong number?', 'Change it', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}


/// Step 2 of email sign-up: the 6-digit code from the confirmation email.
class V2VerifyEmail extends StatefulWidget {
  const V2VerifyEmail({super.key, required this.email, this.phone, this.ownerSignUp = false});
  final String email;

  /// The number given at sign-up. When set, it is verified by SMS code next.
  final String? phone;
  final bool ownerSignUp;
  @override
  State<V2VerifyEmail> createState() => _V2VerifyEmailState();
}

class _V2VerifyEmailState extends State<V2VerifyEmail> {
  final _boxes = GlobalKey<OtpBoxesState>();
  String _code = '';
  String? _error;
  bool _expired = false, _busy = false;
  int _left = 60;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _t?.cancel();
    _left = 60;
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _verify([String? v]) async {
    final code = v ?? _code;
    if (code.length != 6) {
      setState(() => _error = 'Enter all 6 digits.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.verifyOTP(email: widget.email, token: code, type: OtpType.signup);
      await _markOnboardingSeen();
      if (!mounted) return;
      final users = context.read<CustomUserProvider>();
      users.refreshUserData();
      // Welcome email (name + account type). Best effort: never blocks sign-up.
      ApiClient.post('/welcome', {}).catchError((_) => null);
      if (!mounted) return;
      final phone = widget.phone;
      if (phone != null && phone.isNotEmpty) {
        // Attach the phone number: Supabase texts a code to confirm it.
        try {
          await _auth.updateUser(UserAttributes(phone: phone));
          if (!mounted) return;
          Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => V2VerifyCode(phone: phone, ownerSignUp: widget.ownerSignUp, linking: true)));
          return;
        } catch (_) {
          // SMS not available: carry on without it; they can sign in by email.
        }
      }
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          widget.ownerSignUp ? V2Routes.ownerStart : V2Routes.home, (_) => false);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      final expired = e.code == 'otp_expired' || e.message.toLowerCase().contains('expired');
      setState(() {
        _expired = expired;
        _error = expired ? 'This code has expired. Request a new one.' : 'That code is not right. Check it and try again.';
      });
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await _auth.resend(type: OtpType.signup, email: widget.email);
      _boxes.currentState?.clear();
      setState(() {
        _expired = false;
        _error = null;
        _code = '';
      });
      _startTimer();
      if (mounted) zToast(context, 'New code sent');
    } on AuthException catch (e) {
      setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final mm = (_left ~/ 60).toString();
    final ss = (_left % 60).toString().padLeft(2, '0');
    return AuthLayout(
      over: 'Confirm your email',
      title: 'Enter the code',
      sub: 'We sent a 6-digit code to ${widget.email}. Check your spam folder if it does not arrive.',
      children: [
        OtpBoxes(
          key: _boxes,
          error: _error != null,
          onChanged: (s) => setState(() {
            _code = s;
            if (_error != null && !_expired) _error = null;
          }),
          onCompleted: _expired ? null : _verify,
        ),
        if (_error != null)
          ErrorLine(_error!)
        else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(LucideIcons.clock, size: 14, color: c.text2),
              const SizedBox(width: 6),
              _left > 0
                  ? Text('Resend code in $mm:$ss', style: ZT.labelM.copyWith(color: c.text2))
                  : ZLink('Resend code', onTap: _busy ? null : _resend),
            ]),
          ),
        const SizedBox(height: 18),
        _expired
            ? ZButton('Send a new code', icon: LucideIcons.rotateCcw, loading: _busy, onPressed: _resend)
            : ZButton('Verify', arrow: true, loading: _busy, onPressed: () => _verify()),
        const SizedBox(height: 10),
        AuthSwitchLine('Wrong email?', 'Change it', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

// ======================================================================= sign up

class V2SignUpRole extends StatefulWidget {
  const V2SignUpRole({super.key});
  @override
  State<V2SignUpRole> createState() => _V2SignUpRoleState();
}

class _V2SignUpRoleState extends State<V2SignUpRole> {
  bool _owner = false;

  Widget _option(bool owner, IconData icon, String title, String body) {
    final c = ZC.of(context);
    final on = _owner == owner;
    return ZTap(
      onTap: () => setState(() => _owner = owner),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: on ? c.primarySoft : c.surface2,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: on ? ZC.primary : Colors.transparent, width: 1.5),
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: on ? ZC.primary : c.surface, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, size: 24, color: on ? Colors.white : c.textBrand),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZT.titleS.copyWith(color: c.text)),
              const SizedBox(height: 4),
              Text(body, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: on ? ZC.primary : Colors.transparent,
              shape: BoxShape.circle,
              border: on ? null : Border.all(color: c.borderStrong, width: 1.5),
            ),
            child: on ? const Icon(LucideIcons.check, size: 14, color: Colors.white) : null,
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      rightLabel: 'Sign in',
      onRight: () => Navigator.of(context).pushReplacementNamed(V2Routes.signIn),
      over: 'Step 1 of 2',
      title: 'How will you use ZING?',
      sub: 'Pick one to get started. You can add a store later.',
      bottom: Column(children: [
        ZButton('Continue',
            arrow: true,
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => V2SignUpDetails(owner: _owner)))),
        const SizedBox(height: 8),
        AuthSwitchLine('Already have an account?', 'Sign in',
            onTap: () => Navigator.of(context).pushReplacementNamed(V2Routes.signIn)),
      ]),
      children: [
        _option(false, LucideIcons.shoppingBag, 'I want to shop', 'Order from local shops, delivered or for pickup.'),
        const SizedBox(height: 12),
        _option(true, LucideIcons.store, 'I own a store', 'Sell your products and manage orders on ZING.'),
      ],
    );
  }
}

class V2SignUpDetails extends StatefulWidget {
  const V2SignUpDetails({super.key, required this.owner});
  final bool owner;
  @override
  State<V2SignUpDetails> createState() => _V2SignUpDetailsState();
}

class _V2SignUpDetailsState extends State<V2SignUpDetails> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  bool _agree = false, _busy = false;
  String? _nameErr, _emailErr, _phoneErr, _passErr, _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final email = _email.text.trim();
    final phone = _phone.text.trim().isEmpty ? '' : lkPhone(_phone.text);
    setState(() {
      _error = null;
      _nameErr = _name.text.trim().length < 2 ? 'Enter your full name.' : null;
      _emailErr = _emailRe.hasMatch(email) ? null : 'Enter a valid email address.';
      _phoneErr = phone == null ? 'Enter a Sri Lankan mobile number, like 77 123 4567.' : null;
      _passErr = _pass.text.length < 8 ? 'Use at least 8 characters.' : null;
    });
    if ([_nameErr, _emailErr, _phoneErr, _passErr].any((e) => e != null)) return;
    if (!_agree) {
      setState(() => _error = 'Please agree to the Terms of use and Privacy policy.');
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await _auth.signUp(
        email: email,
        password: _pass.text,
        data: {'name': _name.text.trim(), 'phone_number': phone ?? '', 'owner_request': widget.owner},
      );
      final user = res.user;
      if (user != null && (user.identities?.isEmpty ?? false)) {
        setState(() => _emailErr = 'This email already has an account. Sign in instead?');
        return;
      }
      await _markOnboardingSeen();
      if (!mounted) return;
      if (res.session == null) {
        // Email confirmation is on: no session until the emailed code is entered.
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => V2VerifyEmail(email: email, phone: phone, ownerSignUp: widget.owner)));
        return;
      }
      await Supabase.instance.client.from('profiles').update({
        'name': _name.text.trim(),
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone_number': phone,
        if (widget.owner) 'owner_requested': true,
      }).eq('id', user!.id);
      if (!mounted) return;
      context.read<CustomUserProvider>().refreshUserData();
      ApiClient.post('/welcome', {}).catchError((_) => null);
      Navigator.of(context)
          .pushNamedAndRemoveUntil(widget.owner ? V2Routes.ownerStart : V2Routes.home, (_) => false);
    } on AuthException catch (e) {
      HapticFeedback.heavyImpact();
      if (e.code == 'user_already_exists' || e.code == 'email_exists') {
        setState(() => _emailErr = 'This email already has an account. Sign in instead?');
      } else if (e.code == 'weak_password') {
        setState(() => _passErr = authErrorMessage(e));
      } else {
        setState(() => _error = authErrorMessage(e));
      }
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return AuthLayout(
      rightLabel: 'Sign in',
      onRight: () => Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.signIn, (_) => false),
      over: 'Step 2 of 2',
      title: 'Create your account',
      sub: widget.owner
          ? 'Next you\u2019ll set up your store. An admin approves new stores.'
          : 'Shop from local stores and get it delivered or ready for pickup.',
      children: [
        ZField(
            label: 'Full name',
            icon: LucideIcons.user,
            controller: _name,
            error: _nameErr,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        ZField(
            label: 'Email',
            icon: LucideIcons.mail,
            controller: _email,
            error: _emailErr,
            keyboard: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        ZField(
            label: 'Phone',
            icon: LucideIcons.phone,
            controller: _phone,
            error: _phoneErr,
            prefixText: '+94 ',
            hint: '77 123 4567',
            keyboard: TextInputType.phone,
            textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        ZField(
            label: 'Password',
            icon: LucideIcons.lock,
            controller: _pass,
            obscure: true,
            error: _passErr,
            help: 'At least 8 characters',
            autofillHints: const [AutofillHints.newPassword]),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => setState(() => _agree = !_agree),
          behavior: HitTestBehavior.opaque,
          child: Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _agree ? ZC.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: _agree ? null : Border.all(color: c.borderStrong, width: 1.5),
              ),
              child: _agree ? const Icon(LucideIcons.check, size: 16, color: Colors.white) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('I agree to the Terms of use and Privacy policy',
                  style: ZT.bodyS.copyWith(color: c.text2)),
            ),
          ]),
        ),
        if (_error != null) ErrorLine(_error!),
        const SizedBox(height: 16),
        ZButton('Create account', arrow: true, loading: _busy, onPressed: _create),
      ],
    );
  }
}

// =============================================================== forgot password

class V2ForgotPassword extends StatefulWidget {
  const V2ForgotPassword({super.key, this.email = ''});
  final String email;
  @override
  State<V2ForgotPassword> createState() => _V2ForgotPasswordState();
}

class _V2ForgotPasswordState extends State<V2ForgotPassword> {
  late final _email = TextEditingController(text: widget.email);
  String? _err;
  bool _busy = false, _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final e = _email.text.trim();
    if (!_emailRe.hasMatch(e)) {
      setState(() => _err = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await _auth.resetPasswordForEmail(e, redirectTo: Env.authCallbackUrl);
      setState(() => _sent = true);
    } on AuthException catch (x) {
      setState(() => _err = authErrorMessage(x));
    } catch (x) {
      setState(() => _err = friendlyError(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthLayout(
        over: 'Account help',
        title: 'Check your inbox',
        sub: 'We sent a reset link to ${_email.text.trim()}.',
        bottom: Column(children: [
          ZButton('Open email app',
              icon: LucideIcons.mail,
              onPressed: () => launchUrl(Uri.parse('mailto:'), mode: LaunchMode.externalApplication)),
          const SizedBox(height: 10),
          ZButton('Back to sign in', kind: ZBtnKind.muted, onPressed: () => Navigator.of(context).pop()),
        ]),
        children: [
          const SizedBox(height: 8),
          ZEmpty(
            icon: LucideIcons.mail,
            title: 'Link sent',
            body: 'Open the email on this device and tap the link to choose a new password. It expires in 30 minutes.',
            top: 0,
          ),
        ],
      );
    }
    return AuthLayout(
      over: 'Account help',
      title: 'Reset your password',
      sub: 'Enter the email you signed up with and we\u2019ll send you a reset link.',
      children: [
        ZField(
          label: 'Email address',
          icon: LucideIcons.mail,
          controller: _email,
          keyboard: TextInputType.emailAddress,
          error: _err,
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: 16),
        ZButton('Send reset link', arrow: true, loading: _busy, onPressed: _send),
        const SizedBox(height: 10),
        AuthSwitchLine('Remembered it?', 'Sign in', onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Opened when the user taps the reset link in the email. Supabase signs
/// them in with a recovery session, so we only need the new password.
class V2ResetPassword extends StatefulWidget {
  const V2ResetPassword({super.key});
  @override
  State<V2ResetPassword> createState() => _V2ResetPasswordState();
}

class _V2ResetPasswordState extends State<V2ResetPassword> {
  final _pass = TextEditingController();
  final _again = TextEditingController();
  String? _passErr, _againErr, _err;
  bool _busy = false;

  @override
  void dispose() {
    _pass.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = _pass.text;
    setState(() {
      _passErr = p.length < 8 ? 'Use at least 8 characters.' : null;
      _againErr = _again.text != p ? 'The passwords don\u2019t match.' : null;
      _err = null;
    });
    if (_passErr != null || _againErr != null) return;
    if (_auth.currentSession == null) {
      setState(() => _err = 'This link has expired. Ask for a new reset link.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _auth.updateUser(UserAttributes(password: p));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password changed. You\u2019re signed in.')));
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
    } on AuthException catch (x) {
      setState(() => _err = authErrorMessage(x));
    } catch (x) {
      setState(() => _err = friendlyError(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      over: 'Account help',
      title: 'Choose a new password',
      sub: 'Pick a password you haven\u2019t used here before.',
      children: [
        ZField(
            label: 'New password',
            icon: LucideIcons.lock,
            controller: _pass,
            obscure: true,
            error: _passErr,
            help: 'At least 8 characters',
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next),
        const SizedBox(height: 12),
        ZField(
            label: 'Type it again',
            icon: LucideIcons.lock,
            controller: _again,
            obscure: true,
            error: _againErr,
            onSubmitted: (_) => _save()),
        if (_err != null) ErrorLine(_err!),
        const SizedBox(height: 16),
        ZButton('Save password', arrow: true, loading: _busy, onPressed: _save),
      ],
    );
  }
}

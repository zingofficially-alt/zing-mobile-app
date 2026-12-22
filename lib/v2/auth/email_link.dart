import 'package:flutter/material.dart';

import '../kit/kit.dart';
import '../routes.dart';
import 'auth_widgets.dart';

/// How the site was opened from a Supabase email link.
///
/// Supabase confirms the address first and then redirects here with `code`, or
/// with `error` when the link was used or has expired.
enum EmailLink {
  confirmed,
  failed;

  static EmailLink? parse(Uri uri) {
    final params = {...uri.queryParameters};
    // Route fragments such as "#/home" are not parameters.
    if (!uri.fragment.startsWith('/')) {
      try {
        params.addAll(Uri.splitQueryString(uri.fragment));
      } on ArgumentError {
        // A malformed fragment is not an email link.
      }
    }
    if (['error', 'error_code', 'error_description'].any(params.containsKey)) return failed;
    if (['code', 'access_token'].any(params.containsKey)) return confirmed;
    return null;
  }
}

/// Where a confirmation link lands when this browser did not start the sign-up,
/// for example when the account was made in the phone app.
class EmailLinkScreen extends StatelessWidget {
  const EmailLinkScreen(this.link, {super.key});
  final EmailLink link;

  @override
  Widget build(BuildContext context) {
    final ok = link == EmailLink.confirmed;
    void go(String route) => Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
    return AuthLayout(
      leading: const SizedBox(height: 44),
      over: 'Your account',
      title: ok ? 'Email confirmed' : 'This link didn\u2019t work',
      sub: ok
          ? 'Open the Zing app on your phone and sign in.'
          : 'It may have expired or been used already.',
      children: [
        ZEmpty(
          icon: ok ? LucideIcons.mailCheck : LucideIcons.mailX,
          title: ok ? 'You\u2019re all set' : 'Try signing in first',
          body: ok
              ? 'You can also carry on here in your browser.'
              : 'If your email is already confirmed, signing in will work. If not, sign up again to get a new link.',
        ),
        ZButton(ok ? 'Sign in on the web' : 'Sign in', arrow: true, onPressed: () => go(V2Routes.signIn)),
        const SizedBox(height: 10),
        ZButton('Browse as a guest', kind: ZBtnKind.soft, onPressed: () => go(V2Routes.home)),
      ],
    );
  }
}

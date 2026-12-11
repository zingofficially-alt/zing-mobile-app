import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/screen/StartingScreens/LoginScreen.dart' show authErrorMessage;

void main() {
  test('sign-up email delivery errors get a clear message', () {
    final msg = authErrorMessage(const AuthException('Email address "a@b.com" cannot be used as it is not authorized',
        statusCode: '400', code: 'email_address_not_authorized'));
    expect(msg, contains('confirmation email'));
    expect(authErrorMessage(const AuthException('Error sending confirmation email', statusCode: '500')),
        contains('confirmation email'));
  });

  test('email format accepts longer domains and plus aliases', () {
    final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
    expect(re.hasMatch('jane+zing@gmail.com'), isTrue);
    expect(re.hasMatch('owner@shop.online'), isTrue);
    expect(re.hasMatch('no-at-sign.com'), isFalse);
    expect(re.hasMatch('a@b'), isFalse);
  });
}

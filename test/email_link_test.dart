import 'package:flutter_test/flutter_test.dart';
import 'package:zing/v2/auth/email_link.dart';

void main() {
  EmailLink? parse(String s) => EmailLink.parse(Uri.parse('https://zing.xyz.lk/$s'));

  test('confirmation codes', () {
    expect(parse('?code=abc'), EmailLink.confirmed);
    expect(parse('#access_token=a&type=signup'), EmailLink.confirmed);
  });

  test('expired links, in the query or the fragment', () {
    expect(parse('?error=access_denied&error_code=otp_expired#error=access_denied'), EmailLink.failed);
    expect(parse('#error=access_denied&error_code=otp_expired'), EmailLink.failed);
  });

  test('ordinary addresses', () {
    expect(parse(''), isNull);
    expect(parse('#/home'), isNull);
    expect(parse('?utm_source=x'), isNull);
    expect(parse('#%zz'), isNull);
  });
}

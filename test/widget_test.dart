import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email('jhon@example.com'), isNull);
    });

    test('phone must be 11 digits starting with 09', () {
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone('0917 123 4567'), isNull);
    });

    test('password needs 8 characters', () {
      expect(Validators.password('short'), isNotNull);
      expect(Validators.password('longenough'), isNull);
    });
  });

  // AuthService now talks to Firebase, so it is tested by signing in
  // in the running app (see Step 15B), not here.
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shop_mobile/tracking_retry_policy.dart';

void main() {
  const policy = TrackingRetryPolicy();

  group('tracking retry delays', () {
    test('uses 10, 20, 40, 80 and 120 second backoff', () {
      expect(policy.delayForAttempt(0), const Duration(seconds: 10));
      expect(policy.delayForAttempt(1), const Duration(seconds: 10));
      expect(policy.delayForAttempt(2), const Duration(seconds: 20));
      expect(policy.delayForAttempt(3), const Duration(seconds: 40));
      expect(policy.delayForAttempt(4), const Duration(seconds: 80));
      expect(policy.delayForAttempt(5), const Duration(seconds: 120));
      expect(policy.delayForAttempt(99), const Duration(seconds: 120));
    });

    test('resets to base interval after success', () {
      expect(policy.delayForAttempt(0), const Duration(seconds: 10));
    });

    test('caps retry attempt counter', () {
      expect(policy.nextAttempt(0), 1);
      expect(policy.nextAttempt(4), 5);
      expect(policy.nextAttempt(5), 5);
    });
  });

  group('Retry-After parsing', () {
    test('parses delta seconds case-insensitively', () {
      expect(
        policy.retryAfterDelay({'rEtRy-AfTeR': '45'}),
        const Duration(seconds: 45),
      );
    });

    test('caps server delay at two minutes and floors past dates', () {
      expect(
        policy.retryAfterDelay({'Retry-After': '900'}),
        const Duration(seconds: 120),
      );
      expect(
        policy.retryAfterDelay({'Retry-After': '0'}),
        const Duration(seconds: 1),
      );
    });

    test('parses HTTP-date and ignores invalid values', () {
      final now = DateTime.utc(2026, 1, 1, 12);
      expect(
        policy.retryAfterDelay(
          {'Retry-After': 'Thu, 01 Jan 2026 12:00:30 GMT'},
          now: now,
        ),
        const Duration(seconds: 30),
      );
      expect(policy.retryAfterDelay({'Retry-After': 'not-a-date'}), isNull);
      expect(policy.retryAfterDelay({'X-Other': '20'}), isNull);
    });
  });

  group('HTTP retry classification', () {
    test('retries timeout, rate limit and server failures', () {
      for (final code in [408, 429, 500, 502, 503, 599]) {
        expect(policy.shouldRetryHttpStatus(code), isTrue, reason: '$code');
      }
    });

    test('does not retry client errors or redirects', () {
      for (final code in [301, 400, 401, 403, 404, 409, 422]) {
        expect(policy.shouldRetryHttpStatus(code), isFalse, reason: '$code');
      }
    });
  });
}

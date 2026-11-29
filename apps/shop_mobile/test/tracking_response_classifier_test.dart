import 'package:flutter_test/flutter_test.dart';
import 'package:shop_mobile/tracking_response_classifier.dart';

void main() {
  const classifier = TrackingResponseClassifier();

  test('classifies successful HTTP responses', () {
    for (final code in [200, 201, 204]) {
      expect(classifier.classify(code), TrackingResponseKind.success);
    }
  });

  test('requires authentication only for HTTP 401', () {
    expect(classifier.classify(401), TrackingResponseKind.authenticationRequired);
    expect(classifier.classify(403), TrackingResponseKind.accessDenied);
  });

  test('classifies forbidden responses separately without retrying', () {
    expect(classifier.classify(403), TrackingResponseKind.accessDenied);
  });

  test('marks transient failures as retryable', () {
    for (final code in [408, 429, 500, 502, 503, 599]) {
      expect(classifier.classify(code), TrackingResponseKind.retryableFailure, reason: '$code');
    }
  });

  test('does not retry permanent client failures or redirects', () {
    for (final code in [300, 301, 400, 404, 409, 422]) {
      expect(classifier.classify(code), TrackingResponseKind.permanentFailure, reason: '$code');
    }
  });
}

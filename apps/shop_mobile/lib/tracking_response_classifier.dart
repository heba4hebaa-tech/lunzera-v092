/// Pure classification of tracking HTTP responses.
/// Keeps retry and authentication decisions consistent across initial and
/// background tracking requests.
enum TrackingResponseKind {
  success,
  authenticationRequired,
  accessDenied,
  retryableFailure,
  permanentFailure,
}

class TrackingResponseClassifier {
  const TrackingResponseClassifier();

  TrackingResponseKind classify(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return TrackingResponseKind.success;
    }
    if (statusCode == 401) {
      return TrackingResponseKind.authenticationRequired;
    }
    if (statusCode == 403) {
      return TrackingResponseKind.accessDenied;
    }
    if (statusCode == 408 || statusCode == 429 ||
        (statusCode >= 500 && statusCode <= 599)) {
      return TrackingResponseKind.retryableFailure;
    }
    return TrackingResponseKind.permanentFailure;
  }
}

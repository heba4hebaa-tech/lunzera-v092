import 'dart:io';

/// Pure policy for order-tracking retry timing and HTTP retry decisions.
/// Kept independent of Flutter so it can be unit-tested without widgets.
class TrackingRetryPolicy {
  const TrackingRetryPolicy();

  static const int maxAttempts = 5;
  static const Duration baseDelay = Duration(seconds: 10);
  static const Duration maxDelay = Duration(minutes: 2);

  Duration delayForAttempt(int attempt) {
    if (attempt <= 0) return baseDelay;
    final exponent = (attempt - 1).clamp(0, 4);
    final seconds = (baseDelay.inSeconds * (1 << exponent))
        .clamp(baseDelay.inSeconds, maxDelay.inSeconds);
    return Duration(seconds: seconds);
  }


  /// Parses Retry-After (delta-seconds or HTTP-date). The server hint is
  /// bounded to 1..120 seconds so it cannot bypass the app's retry ceiling.
  Duration? retryAfterDelay(
    Map<String, String> headers, {
    DateTime? now,
  }) {
    String? value;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'retry-after') {
        value = entry.value.trim();
        break;
      }
    }
    if (value == null || value.isEmpty) return null;

    final seconds = int.tryParse(value);
    if (seconds != null) {
      return Duration(seconds: seconds.clamp(1, maxDelay.inSeconds) as int);
    }

    try {
      final retryAt = HttpDate.parse(value).toUtc();
      final current = (now ?? DateTime.now()).toUtc();
      final remaining = retryAt.difference(current).inSeconds;
      return Duration(seconds: remaining.clamp(1, maxDelay.inSeconds) as int);
    } on FormatException {
      return null;
    } on HttpException {
      // HttpDate.parse throws HttpException (not FormatException) on bad input.
      return null;
    }
  }

  /// Whether retrying the same request can reasonably recover on its own.
  bool shouldRetryHttpStatus(int statusCode) {
    if (statusCode == 408 || statusCode == 429) return true;
    if (statusCode >= 500 && statusCode <= 599) return true;
    return false;
  }

  int nextAttempt(int currentAttempt) =>
      (currentAttempt + 1).clamp(1, maxAttempts) as int;
}

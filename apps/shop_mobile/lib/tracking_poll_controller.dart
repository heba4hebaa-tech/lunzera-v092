import 'dart:async';

/// Owns the one-shot timer lifecycle for order tracking.
/// Scheduling is deliberately separate from the HTTP request itself.
class TrackingPollController {
  TrackingPollController({
    required this.onPoll,
    required this.isActive,
    required this.delayForAttempt,
    required this.nextAttempt,
  });

  final Future<void> Function() onPoll;
  final bool Function() isActive;
  final Duration Function(int attempt) delayForAttempt;
  final int Function(int currentAttempt) nextAttempt;

  Timer? _timer;
  int _attempt = 0;
  bool _disposed = false;

  int get attempt => _attempt;
  bool get isScheduled => _timer?.isActive ?? false;

  void schedule({bool retry = false, Duration? delayOverride}) {
    if (_disposed || !isActive()) return;
    _attempt = retry ? nextAttempt(_attempt) : 0;
    _timer?.cancel();
    _timer = Timer(delayOverride ?? delayForAttempt(_attempt), () {
      _timer = null;
      if (_disposed || !isActive()) return;
      onPoll();
    });
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    cancel();
    _disposed = true;
  }
}

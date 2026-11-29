
import 'package:flutter_test/flutter_test.dart';
import 'package:shop_mobile/tracking_poll_controller.dart';

void main() {
  group('TrackingPollController lifecycle', () {
    test('fires a one-shot poll and clears its scheduled state', () async {
      var calls = 0;
      final controller = TrackingPollController(
        onPoll: () async { calls++; },
        isActive: () => true,
        delayForAttempt: (_) => const Duration(milliseconds: 5),
        nextAttempt: (attempt) => attempt + 1,
      );

      controller.schedule();
      expect(controller.isScheduled, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 1);
      expect(controller.isScheduled, isFalse);
      controller.dispose();
    });

    test('cancel prevents a pending poll', () async {
      var calls = 0;
      final controller = TrackingPollController(
        onPoll: () async { calls++; },
        isActive: () => true,
        delayForAttempt: (_) => const Duration(milliseconds: 20),
        nextAttempt: (attempt) => attempt + 1,
      );

      controller.schedule();
      controller.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(calls, 0);
      expect(controller.isScheduled, isFalse);
      controller.dispose();
    });

    test('does not poll after the owner becomes inactive', () async {
      var active = true;
      var calls = 0;
      final controller = TrackingPollController(
        onPoll: () async { calls++; },
        isActive: () => active,
        delayForAttempt: (_) => const Duration(milliseconds: 10),
        nextAttempt: (attempt) => attempt + 1,
      );

      controller.schedule();
      active = false;
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(calls, 0);
      controller.dispose();
    });

    test('dispose permanently prevents later scheduling', () async {
      var calls = 0;
      final controller = TrackingPollController(
        onPoll: () async { calls++; },
        isActive: () => true,
        delayForAttempt: (_) => const Duration(milliseconds: 5),
        nextAttempt: (attempt) => attempt + 1,
      );

      controller.schedule();
      controller.dispose();
      controller.schedule();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 0);
      expect(controller.isScheduled, isFalse);
    });

    test('retry advances the attempt and success schedule resets it', () {
      final controller = TrackingPollController(
        onPoll: () async {},
        isActive: () => true,
        delayForAttempt: (attempt) => Duration(seconds: attempt),
        nextAttempt: (attempt) => (attempt + 1).clamp(1, 5).toInt(),
      );

      controller.schedule(retry: true);
      expect(controller.attempt, 1);
      controller.schedule(retry: true);
      expect(controller.attempt, 2);
      controller.schedule();
      expect(controller.attempt, 0);
      controller.dispose();
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shop_mobile/network_recovery_gate.dart';

void main() {
  group('NetworkRecoveryGate', () {
    test('does not trigger for initial online state', () {
      final gate = NetworkRecoveryGate();
      expect(gate.update(hasNetwork: true), isFalse);
      expect(gate.isUnavailable, isFalse);
    });

    test('triggers exactly once when network returns', () {
      final gate = NetworkRecoveryGate();
      expect(gate.update(hasNetwork: false), isFalse);
      expect(gate.isUnavailable, isTrue);
      expect(gate.update(hasNetwork: true), isTrue);
      expect(gate.update(hasNetwork: true), isFalse);
    });

    test('supports repeated offline and online cycles', () {
      final gate = NetworkRecoveryGate();
      gate.markUnavailable();
      expect(gate.update(hasNetwork: true), isTrue);
      expect(gate.update(hasNetwork: false), isFalse);
      expect(gate.update(hasNetwork: true), isTrue);
    });

    test('does not treat switching between online transports as recovery', () {
      final gate = NetworkRecoveryGate();
      expect(gate.update(hasNetwork: true), isFalse);
      expect(gate.update(hasNetwork: true), isFalse);
    });
  });
}

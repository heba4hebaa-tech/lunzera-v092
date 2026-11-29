/// Tracks offline-to-online transitions without treating Wi-Fi/mobile switches
/// as a recovery event when the device was already online.
class NetworkRecoveryGate {
  bool _unavailable = false;

  bool get isUnavailable => _unavailable;

  /// Returns true only when connectivity has recovered after being unavailable.
  bool update({required bool hasNetwork}) {
    if (!hasNetwork) {
      _unavailable = true;
      return false;
    }
    if (!_unavailable) return false;
    _unavailable = false;
    return true;
  }

  /// Marks the network unavailable after a failed tracking request.
  void markUnavailable() => _unavailable = true;
}

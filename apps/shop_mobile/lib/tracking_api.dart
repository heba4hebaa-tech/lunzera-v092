import 'package:http/http.dart' as http;

/// Small injectable HTTP boundary for order tracking.
/// Keeps request construction and timeout behavior independently testable.
class TrackingApi {
  TrackingApi({http.Client? client, this.timeout = const Duration(seconds: 12)})
      : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  Future<http.Response> fetch(
    Uri uri, {
    required Map<String, String> headers,
  }) {
    return _client.get(uri, headers: headers).timeout(timeout);
  }

  void close() => _client.close();
}

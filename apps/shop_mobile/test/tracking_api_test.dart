import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shop_mobile/tracking_api.dart';

void main() {
  const uri = 'https://example.test/api/orders/42/tracking';
  const headers = {'Authorization': 'Bearer test-token'};

  test('sends GET with the supplied URI and authorization headers', () async {
    var requested = false;
    final client = MockClient((request) async {
      requested = true;
      expect(request.method, 'GET');
      expect(request.url.toString(), uri);
      expect(request.headers['Authorization'], headers['Authorization']);
      return http.Response('{"tracking":{}}', 200);
    });
    final api = TrackingApi(client: client);
    final response = await api.fetch(Uri.parse(uri), headers: headers);
    expect(requested, isTrue);
    expect(response.statusCode, 200);
    api.close();
  });

  test('returns HTTP error responses without hiding their status', () async {
    final api = TrackingApi(
      client: MockClient((_) async => http.Response('unauthorized', 401)),
    );
    final response = await api.fetch(Uri.parse(uri), headers: headers);
    expect(response.statusCode, 401);
    expect(response.body, 'unauthorized');
    api.close();
  });

  test('applies the configured request timeout', () async {
    final api = TrackingApi(
      client: MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      api.fetch(Uri.parse(uri), headers: headers),
      throwsA(isA<TimeoutException>()),
    );
    api.close();
  });
}

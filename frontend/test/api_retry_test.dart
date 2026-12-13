import 'package:edutrack/core/errors/app_exception.dart';
import 'package:edutrack/core/network/api_config.dart';
import 'package:edutrack/services/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

ApiClient clientFor(List<int> codes, {List<int>? calls}) {
  var i = 0;
  final mock = MockClient((req) async {
    calls?.add(1);
    final code = codes[i < codes.length ? i++ : codes.length - 1];
    return http.Response(code == 200 ? '{"success":true}' : '{"success":false,"message":"x"}', code,
        headers: {'content-type': 'application/json'});
  });
  return ApiClient(
    config: ApiConfig('http://test/api'),
    tokenProvider: () async => null,
    client: mock,
    retryDelays: const [Duration(milliseconds: 1), Duration(milliseconds: 1)],
  );
}

void main() {
  test('retries a 503 (server restarting) and then succeeds', () async {
    final calls = <int>[];
    final api = clientFor([503, 503, 200], calls: calls);
    final r = await api.post('/auth/login', {'email': 'a', 'password': 'b'}, auth: false);
    expect(r['success'], true);
    expect(calls.length, 3);
  });

  test('gives up after the retries and reports a server error', () async {
    final calls = <int>[];
    final api = clientFor([503], calls: calls);
    await expectLater(api.get('/courses'), throwsA(isA<ServerException>()));
    expect(calls.length, 3); // first try + 2 retries
  });

  test('does not retry a normal client error (401 / 400)', () async {
    final calls = <int>[];
    final api = clientFor([401], calls: calls);
    await expectLater(api.get('/courses'), throwsA(isA<UnauthorizedException>()));
    expect(calls.length, 1);
  });
}

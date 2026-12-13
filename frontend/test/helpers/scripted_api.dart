import 'package:edutrack/core/errors/app_exception.dart';
import 'package:edutrack/core/network/api_config.dart';
import 'package:edutrack/services/api/api_client.dart';

typedef ApiHandler = Future<Map<String, dynamic>> Function(
    String path, Map<String, dynamic>? body);

/// ApiClient whose answers are scripted per call, for testing auth and the role repositories.
class ScriptedApi extends ApiClient {
  ScriptedApi()
      : super(
            config: ApiConfig('http://stub/api'),
            tokenProvider: () async => 'token');

  bool online = true;
  final List<String> calls = [];
  final Map<String, ApiHandler> routes = {}; // key: "METHOD /path"

  Future<Map<String, dynamic>> _handle(
      String method, String path, Map<String, dynamic>? body) async {
    calls.add('$method $path');
    if (!online) throw const NetworkException();
    final h = routes['$method $path'];
    if (h == null) throw NotFoundException('no stub for $method $path');
    return h(path, body);
  }

  int count(String call) => calls.where((c) => c == call).length;

  @override
  Future<bool> ping() async => online;

  @override
  Future<Map<String, dynamic>> get(String path,
          {bool auth = true, Map<String, String>? query}) =>
      _handle('GET', path, null);

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body,
          {bool auth = true}) =>
      _handle('POST', path, body);

  @override
  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) =>
      _handle('PUT', path, body);

  @override
  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) =>
      _handle('PATCH', path, body);

  @override
  Future<Map<String, dynamic>> delete(String path) =>
      _handle('DELETE', path, null);
}

Map<String, dynamic> userJson(
        {String role = 'student',
        String id = 'u1',
        String name = 'Test User',
        String email = 'test@example.com'}) =>
    {
      'id': id,
      'name': name,
      'email': email,
      'studentId': '',
      'program': '',
      'role': role
    };

Map<String, dynamic> authResponse({String role = 'student'}) => {
      'success': true,
      'data': {'token': 'jwt-token', 'user': userJson(role: role)},
    };

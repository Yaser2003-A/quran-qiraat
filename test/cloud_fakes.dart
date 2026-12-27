import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_qiraat/data/cloud_auth.dart';
import 'package:quran_qiraat/data/drive_file.dart';

class FakeAuth implements CloudAuth {
  CloudAccount? next = const CloudAccount('reader@example.com', 'قارئ');
  bool granted = true;
  var _serial = 1;
  String get current => 'token$_serial';

  @override
  Future<CloudAccount> signIn() async => next ?? (throw SignInCanceled());
  @override
  Future<String?> token(String email) async => granted ? current : null;
  @override
  Future<void> discardToken(String token) async => _serial++;
  @override
  Future<void> signOut() async {}
}

/// خادم Drive مصغّر: ملف واحد في مساحة التطبيق.
class FakeDrive {
  String? content;
  int writes = 0;
  bool offline = false;

  /// رمز انتهت صلاحيته.
  String? expired;

  late final file = DriveFile(client: MockClient(_handle));

  Map<String, dynamic> get data =>
      (jsonDecode(content!) as Map<String, dynamic>)['data']
          as Map<String, dynamic>;

  Future<http.Response> _handle(http.Request r) async {
    if (offline) throw http.ClientException('offline');
    final auth = r.headers['Authorization']!;
    if (expired != null && auth == 'Bearer $expired') {
      return http.Response('', 401);
    }
    http.Response ok(String body) =>
        http.Response.bytes(utf8.encode(body), 200);
    if (r.method == 'GET' && r.url.path == '/drive/v3/files') {
      assert(r.url.queryParameters['spaces'] == 'appDataFolder');
      return ok(content == null ? '{"files":[]}' : '{"files":[{"id":"f1"}]}');
    }
    if (r.method == 'GET') return ok(content!);
    writes++;
    final body = utf8.decode(r.bodyBytes);
    if (r.method == 'PATCH') {
      assert(r.url.path == '/upload/drive/v3/files/f1');
      content = body;
    } else {
      assert(body.contains('"parents":["appDataFolder"]'));
      content = body.split('\r\n\r\n')[2].split('\r\n').first;
    }
    return ok('{"id":"f1"}');
  }
}

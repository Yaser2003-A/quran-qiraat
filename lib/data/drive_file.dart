import 'dart:convert';

import 'package:http/http.dart' as http;

/// رفض غوغل رمز الوصول (انتهت صلاحيته أو أُلغي).
class DriveUnauthorized implements Exception {}

/// لم يأذن القارئ بمساحة التطبيق في Drive، أو سحب الإذن.
class DrivePermissionDenied implements Exception {}

class DriveException implements Exception {
  DriveException(this.status, this.body);
  final int status;
  final String body;
  @override
  String toString() => 'Drive $status: $body';
}

/// ملف بيانات القارئ في مساحة التطبيق المخفية (appDataFolder) على حسابه.
class DriveFile {
  DriveFile({http.Client? client}) : _client = client ?? http.Client();

  static const _name = 'qiraat-data.json';
  static const _timeout = Duration(seconds: 25);
  static const _host = 'www.googleapis.com';

  final http.Client _client;

  /// معرّف الملف ومحتواه، أو null إن لم يُحفظ شيء في الحساب بعد.
  Future<({String id, String content})?> read(String token) async {
    final list = await _send(
      token,
      'GET',
      Uri.https(_host, '/drive/v3/files', {
        'spaces': 'appDataFolder',
        'q': "name = '$_name'",
        // الأقدم دائمًا، فتتفق الأجهزة على ملف واحد إن أُنشئ ملفان معًا.
        'orderBy': 'createdTime',
        'pageSize': '1',
        'fields': 'files(id)',
      }),
    );
    final files = (jsonDecode(list) as Map<String, dynamic>)['files'] as List;
    if (files.isEmpty) return null;
    final id = (files.first as Map<String, dynamic>)['id'] as String;
    final content = await _send(
      token,
      'GET',
      Uri.https(_host, '/drive/v3/files/$id', {'alt': 'media'}),
    );
    return (id: id, content: content);
  }

  /// يكتب المحتوى في الملف [id]، أو ينشئ الملف إن كان null.
  Future<void> write(String token, String? id, String content) async {
    if (id != null) {
      await _send(
        token,
        'PATCH',
        Uri.https(_host, '/upload/drive/v3/files/$id', {
          'uploadType': 'media',
          'fields': 'id',
        }),
        contentType: 'application/json; charset=UTF-8',
        body: content,
      );
      return;
    }
    // jsonEncode لا يُخرج سطرًا جديدًا، فلا يمكن أن يرد الفاصل في المحتوى.
    const boundary = 'qiraat-data-boundary';
    final metadata = jsonEncode({
      'name': _name,
      'parents': ['appDataFolder'],
    });
    await _send(
      token,
      'POST',
      Uri.https(_host, '/upload/drive/v3/files', {
        'uploadType': 'multipart',
        'fields': 'id',
      }),
      contentType: 'multipart/related; boundary=$boundary',
      body:
          '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metadata\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$content\r\n'
          '--$boundary--\r\n',
    );
  }

  Future<String> _send(
    String token,
    String method,
    Uri uri, {
    String? contentType,
    String? body,
  }) async {
    final request = http.Request(method, uri)
      ..headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.bodyBytes = utf8.encode(body);
      request.headers['Content-Type'] = contentType!;
    }
    final res = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_timeout);
    final text = utf8.decode(res.bodyBytes, allowMalformed: true);
    if (res.statusCode == 401) throw DriveUnauthorized();
    if (res.statusCode == 403 &&
        (text.contains('insufficientPermissions') ||
            text.contains('ACCESS_TOKEN_SCOPE_INSUFFICIENT'))) {
      throw DrivePermissionDenied();
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DriveException(res.statusCode, text);
    }
    return text;
  }
}

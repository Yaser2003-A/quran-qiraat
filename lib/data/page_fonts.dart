import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// خطوط صفحات مصحف المدينة (QCF V2) من مجمع الملك فهد: خط مستقل لكل صفحة.
///
/// الخطوط كبيرة (قرابة ٣٦٠ م.ب لكل الصفحات)، فلا تُضمَّن في التطبيق.
/// تُنزَّل عند فتح الصفحة أول مرة وتُحفظ على الجهاز، فتعمل بعدها بلا إنترنت.
class PageFonts {
  PageFonts({http.Client? client, this.baseUrl = defaultBaseUrl})
      : _client = client ?? http.Client();

  /// مصدر مؤقت للخطوط: نسخة quran.com المفتوحة. يُستبدل لاحقًا بمصدرنا الخاص.
  static const defaultBaseUrl =
      'https://raw.githubusercontent.com/quran/quran.com-frontend-next/production/public/fonts/quran/hafs/v2/ttf';

  final http.Client _client;
  final String baseUrl;
  final Map<int, Future<void>> _loading = {};

  static String familyFor(int page) => 'QCF_P${page.toString().padLeft(3, '0')}';

  /// يضمن تحميل خط الصفحة، ويعيد نفس العملية إن طُلبت أكثر من مرة.
  Future<void> ensureLoaded(int page) =>
      _loading.putIfAbsent(page, () => _load(page).catchError((Object e) {
            _loading.remove(page); // يسمح بإعادة المحاولة
            throw e;
          }));

  Future<void> _load(int page) async {
    final bytes = await _readCached(page) ?? await _download(page);
    final loader = FontLoader(familyFor(page))
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }

  Future<Uint8List> _download(int page) async {
    final res = await _client.get(Uri.parse('$baseUrl/p$page.ttf'));
    if (res.statusCode != 200) {
      throw HttpException('تعذّر تنزيل خط الصفحة $page (${res.statusCode})');
    }
    await _writeCache(page, res.bodyBytes);
    return res.bodyBytes;
  }

  Future<File?> _cacheFile(int page) async {
    if (kIsWeb) return null;
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/qcf_v2/p$page.ttf');
  }

  Future<Uint8List?> _readCached(int page) async {
    final f = await _cacheFile(page);
    if (f == null || !await f.exists()) return null;
    return f.readAsBytes();
  }

  Future<void> _writeCache(int page, Uint8List bytes) async {
    final f = await _cacheFile(page);
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }
}

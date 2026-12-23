import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// خطوط صفحات مصحف المدينة (QCF V2) من مجمع الملك فهد: خط مستقل لكل صفحة.
///
/// الخطوط كبيرة فلا تُضمَّن في ملف التطبيق. تُنزَّل كلها مرة واحدة في أول
/// تشغيل ([downloadAll]) وتُحفظ على الجهاز، فيعمل المصحف بعدها دون إنترنت.
class PageFonts {
  PageFonts({http.Client? client, this.baseUrl = defaultBaseUrl})
    : _client = client ?? http.Client();

  /// مصدر مؤقت للخطوط: نسخة quran.com المفتوحة. يُستبدل لاحقًا بمصدرنا الخاص.
  static const defaultBaseUrl =
      'https://raw.githubusercontent.com/quran/quran.com-frontend-next/production/public/fonts/quran/hafs/v2/ttf';

  final http.Client _client;
  final String baseUrl;
  final Map<int, Future<void>> _loading = {};
  final Set<int> _loaded = {};

  /// خط الصفحة جاهز، فتُرسم مباشرة دون انتظار.
  bool isLoaded(int page) => _loaded.contains(page);

  static String familyFor(int page) =>
      'QCF_P${page.toString().padLeft(3, '0')}';

  /// يضمن تحميل خط الصفحة، ويعيد نفس العملية إن طُلبت أكثر من مرة.
  Future<void> ensureLoaded(int page) => _loading.putIfAbsent(
    page,
    () => _load(page).catchError((Object e) {
      _loading.remove(page); // يسمح بإعادة المحاولة
      throw e;
    }),
  );

  Future<void> _load(int page) async {
    final bytes = await _readCached(page) ?? await _download(page);
    final loader = FontLoader(familyFor(page))
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    _loaded.add(page);
  }

  Future<Uint8List> _download(int page) async {
    final res = await _client.get(Uri.parse('$baseUrl/p$page.ttf'));
    final bytes = res.bodyBytes;
    if (res.statusCode != 200 || !_looksLikeFont(bytes)) {
      throw HttpException('تعذّر تنزيل خط الصفحة $page (${res.statusCode})');
    }
    await _writeCache(page, bytes);
    return bytes;
  }

  /// ملف TTF يبدأ بالرقم 0x00010000 أو 'true' أو 'OTTO'.
  static bool _looksLikeFont(Uint8List b) {
    if (b.length < 1024) return false;
    final tag = (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
    return tag == 0x00010000 || tag == 0x74727565 || tag == 0x4F54544F;
  }

  /// أرقام الصفحات التي لم يُحفظ خطها على الجهاز بعد.
  /// على الويب لا يوجد تخزين للملفات، فتُعدّ كل الصفحات متاحة.
  Future<List<int>> missingPages() async {
    if (kIsWeb) return const [];
    final missing = <int>[];
    for (var p = 1; p <= pageCount; p++) {
      final f = await _cacheFile(p);
      if (f == null || !await f.exists()) missing.add(p);
    }
    return missing;
  }

  /// ينزّل خطوط [pages] بعدة اتصالات متوازية، ويبلّغ عن التقدم بعد كل صفحة.
  /// يُكمل من حيث توقف إن أُعيد استدعاؤه، لأن الصفحات المحفوظة لا تُطلب ثانية.
  /// يرمي أول خطأ يصادفه بعد أن تنتهي الاتصالات الجارية.
  Future<void> downloadAll(
    List<int> pages, {
    required void Function(int done, int bytes) onProgress,
    int concurrency = 6,
  }) async {
    var next = 0, done = 0, bytes = 0;
    Object? failure;
    Future<void> worker() async {
      while (failure == null && next < pages.length) {
        final page = pages[next++];
        try {
          final data = await _download(page);
          done++;
          bytes += data.length;
          onProgress(done, bytes);
        } catch (e) {
          failure ??= e;
        }
      }
    }

    await Future.wait(List.generate(concurrency, (_) => worker()));
    if (failure != null) throw failure!;
  }

  static const pageCount = 604;

  /// يحذف خطوط الصفحات المحفوظة كلها.
  Future<void> deleteAll() async {
    final f = await _cacheFile(1);
    if (f == null) return;
    if (await f.parent.exists()) await f.parent.delete(recursive: true);
    _loading.clear();
  }

  /// حجم خطوط الصفحات المحفوظة بالبايت.
  Future<int> sizeOnDisk() async {
    final f = await _cacheFile(1);
    if (f == null || !await f.parent.exists()) return 0;
    var total = 0;
    await for (final e in f.parent.list()) {
      if (e is File) total += await e.length();
    }
    return total;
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
    // الكتابة في ملف مؤقت ثم إعادة التسمية، حتى لا يبقى ملف ناقص إن انقطع التنزيل.
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }
}

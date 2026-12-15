import 'dart:convert';

import 'mushaf_data.dart' show LineType;

/// آية من بيانات المجمع مع موضعها في مصحف روايتها.
class RiwayaAyah {
  RiwayaAyah({
    required this.surah,
    required this.ayah,
    required this.juz,
    required this.startLine,
    required this.endLine,
    required this.words,
  });

  /// يقرأ سجلًا من ملف JSON للمجمع. حقل الصفحة قد يكون رقمًا، أو نصًا مثل
  /// "85-86" إن امتدت الآية على صفحتين.
  factory RiwayaAyah.fromKfgqpc(Map<String, dynamic> j) {
    final pages = j['page'].toString().split('-').map(int.parse).toList();
    final text = (j['aya_text'] as String).trim();
    return RiwayaAyah(
      surah: j['sura_no'] as int,
      ayah: j['aya_no'] as int,
      juz: j['jozz'] as int,
      startLine: globalLine(pages.first, j['line_start'] as int),
      endLine: globalLine(pages.last, j['line_end'] as int),
      // المسافة العادية تفصل الكلمات، والمسافة غير المنقسمة تربط رقم الآية
      // وعلامة الحزب بما يجاورهما.
      words: text.split(' ').where((w) => w.isNotEmpty).toList(),
    );
  }

  final int surah;
  final int ayah;
  final int juz;

  /// رقم السطر في المصحف كله: (الصفحة - ١) × ١٥ + (السطر - ١).
  final int startLine;
  final int endLine;
  final List<String> words;

  bool get startsWithBasmala =>
      words.isNotEmpty && words.first.startsWith('بِس');
}

const linesPerPage = 15;
int globalLine(int page, int line) => (page - 1) * linesPerPage + line - 1;

class TextLine {
  const TextLine.absent()
    : type = null,
      surah = null,
      words = const [],
      width = 0;
  const TextLine.header(this.surah)
    : type = LineType.surahHeader,
      words = const [],
      width = 0;
  const TextLine.basmala()
    : type = LineType.basmala,
      surah = null,
      words = const [],
      width = 0;
  const TextLine.text(this.words, this.width, this.surah)
    : type = LineType.text;

  /// null لسطر غير موجود (كأسطر الصفحتين الأولى والثانية بعد الثامن).
  final LineType? type;

  /// سورة الترويسة، أو سورة أول كلمة في سطر النص.
  final int? surah;
  final List<String> words;

  /// عرض السطر الطبيعي بحجم خط ١٠٠.
  final double width;

  Map<String, dynamic> toJson() => switch (type) {
    null => {'t': 'x'},
    LineType.surahHeader => {'t': 'h', 's': surah},
    LineType.basmala => {'t': 'b'},
    LineType.text => {'t': 'l', 's': surah, 'w': words, 'n': width},
  };

  factory TextLine.fromJson(Map<String, dynamic> j) => switch (j['t']) {
    'h' => TextLine.header(j['s'] as int),
    'b' => const TextLine.basmala(),
    'l' => TextLine.text(
      (j['w'] as List).cast<String>(),
      (j['n'] as num).toDouble(),
      j['s'] as int,
    ),
    _ => const TextLine.absent(),
  };
}

/// صفحات رواية مرتبة على ١٥ سطرًا كما في مصحفها المطبوع.
class TextLayout {
  TextLayout(this.lines, this.juzOfPage);

  /// كل أسطر المصحف بالترتيب، ١٥ سطرًا لكل صفحة.
  final List<TextLine> lines;
  final List<int> juzOfPage;

  int get pageCount => lines.length ~/ linesPerPage;

  List<TextLine> page(int number) =>
      lines.sublist((number - 1) * linesPerPage, number * linesPerPage);

  static const _version = 1;

  String encode() => jsonEncode({
    'v': _version,
    'juz': juzOfPage,
    'lines': [for (final l in lines) l.toJson()],
  });

  static TextLayout? decode(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    if (j['v'] != _version) return null;
    return TextLayout([
      for (final l in (j['lines'] as List).cast<Map<String, dynamic>>())
        TextLine.fromJson(l),
    ], (j['juz'] as List).cast<int>());
  }

  /// يوزّع كلمات المصحف على الأسطر.
  ///
  /// بيانات المجمع تحدد سطر بداية كل آية وسطر نهايتها فقط. أما مواضع انتقال
  /// الآية الطويلة من سطر إلى آخر فتُستنتج: أسطر المصحف المطبوع ممتدة
  /// بعرض واحد، فنختار التقسيم الذي يجعل أعراض الأسطر أقرب ما تكون إلى
  /// التساوي (أقل مجموع لمربعات الأعراض)، مع التزام بداية كل آية ونهايتها.
  ///
  /// [measure] يعيد عرض الكلمة بحجم خط ١٠٠، و[spaceWidth] عرض المسافة.
  static TextLayout build(
    List<RiwayaAyah> ayahs, {
    required double Function(String word) measure,
    required double spaceWidth,
    int pageCount = 604,
  }) {
    final total = pageCount * linesPerPage;
    final lines = List<TextLine>.filled(total, const TextLine.absent());

    // تقسيم الآيات إلى مقاطع متصلة الأسطر. ما بين المقطعين أسطر فارغة،
    // تُوضع فيها ترويسة السورة والبسملة إن كان المقطع التالي أول سورة.
    var prevEnd = -1;
    var runStart = 0;
    void layoutRun(int from, int to) {
      _layoutRun(ayahs.sublist(from, to), lines, measure, spaceWidth);
    }

    for (var i = 0; i <= ayahs.length; i++) {
      final a = i < ayahs.length ? ayahs[i] : null;
      if (a == null || a.startLine > prevEnd + 1) {
        if (i > runStart) layoutRun(runStart, i);
        runStart = i;
        if (a != null && a.ayah == 1) {
          var g = a.startLine - 1;
          if (a.surah != 9 && !a.startsWithBasmala && g > prevEnd) {
            lines[g--] = const TextLine.basmala();
          }
          if (g > prevEnd) lines[g] = TextLine.header(a.surah);
        }
      }
      if (a != null) prevEnd = a.endLine;
    }

    // جزء الصفحة: جزء أول آية تبدأ فيها، وإلا جزء الصفحة السابقة.
    final juz = List<int>.filled(pageCount, 1);
    var k = 0;
    var current = ayahs.first.juz;
    for (var p = 1; p <= pageCount; p++) {
      while (k < ayahs.length && ayahs[k].startLine < globalLine(p, 1)) {
        k++;
      }
      if (k < ayahs.length &&
          ayahs[k].startLine <= globalLine(p, linesPerPage)) {
        current = ayahs[k].juz;
      }
      juz[p - 1] = current;
    }
    return TextLayout(lines, juz);
  }

  static void _layoutRun(
    List<RiwayaAyah> run,
    List<TextLine> out,
    double Function(String) measure,
    double space,
  ) {
    final words = <String>[];
    final width = <double>[];
    final surah = <int>[];
    final lo = <int>[];
    final hi = <int>[];
    final first = <bool>[];
    final last = <bool>[];
    for (final a in run) {
      for (var k = 0; k < a.words.length; k++) {
        words.add(a.words[k]);
        width.add(measure(a.words[k]));
        surah.add(a.surah);
        lo.add(a.startLine);
        hi.add(a.endLine);
        first.add(k == 0);
        last.add(k == a.words.length - 1);
      }
    }
    final n = words.length;
    final g0 = run.first.startLine;
    final g1 = run.last.endLine;
    // best[(j, L)]: أقل كلفة لوضع الكلمات 0..j-1 في الأسطر g0..L، والسطر L
    // ينتهي بالكلمة j-1. back يحفظ أول كلمة في السطر L.
    final best = <int, double>{_key(0, g0 - 1): 0};
    final back = <int, int>{};
    const maxWordsPerLine = 40;
    for (var j = 1; j <= n; j++) {
      for (var line = lo[j - 1]; line <= hi[j - 1]; line++) {
        if (last[j - 1] && line != hi[j - 1]) continue;
        var bestCost = double.infinity;
        var bestStart = -1;
        var w = 0.0;
        for (var i = j - 1; i >= 0 && i > j - 1 - maxWordsPerLine; i--) {
          w += width[i] + (i < j - 1 ? space : 0);
          if (line < lo[i] || line > hi[i]) break;
          if (first[i] && line != lo[i]) continue;
          final prev = best[_key(i, line - 1)];
          if (prev == null) continue;
          final cost = prev + w * w;
          if (cost < bestCost) {
            bestCost = cost;
            bestStart = i;
          }
        }
        if (bestStart >= 0) {
          best[_key(j, line)] = bestCost;
          back[_key(j, line)] = bestStart;
        }
      }
    }
    if (!best.containsKey(_key(n, g1))) {
      throw StateError('تعذّر ترتيب أسطر السورة ${run.first.surah}');
    }
    var j = n;
    for (var line = g1; line >= g0; line--) {
      final i = back[_key(j, line)]!;
      var w = 0.0;
      for (var k = i; k < j; k++) {
        w += width[k] + (k > i ? space : 0);
      }
      out[line] = TextLine.text(words.sublist(i, j), w, surah[i]);
      j = i;
    }
  }

  static int _key(int words, int line) => words * 100000 + line + 1;
}

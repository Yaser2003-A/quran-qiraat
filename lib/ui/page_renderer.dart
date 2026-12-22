import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/mushaf_book.dart';
import '../data/mushaf_data.dart';
import '../data/page_fonts.dart';
import '../theme.dart';

/// ما تتوقف عليه صورة الصفحة: إن تغيّر شيء منه أُعيد رسمها.
@immutable
class PageRenderSpec {
  const PageRenderSpec({
    required this.size,
    required this.ink,
    required this.khilaf,
    required this.usul,
    required this.showUsul,
    required this.riwayat,
  });

  factory PageRenderSpec.of(
    BuildContext context,
    Size size,
    bool showUsul,
    int riwayat,
  ) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return PageRenderSpec(
      size: size,
      ink: c.ink,
      khilaf: c.khilaf,
      usul: c.usul,
      showUsul: showUsul,
      riwayat: riwayat,
    );
  }

  final Size size;
  final Color ink;
  final Color khilaf;
  final Color usul;
  final bool showUsul;

  /// الروايات المختارة (بت لكل رواية): يتغير بها تلوين صفحات حفص.
  final int riwayat;

  @override
  bool operator ==(Object other) =>
      other is PageRenderSpec &&
      other.size == size &&
      other.ink == ink &&
      other.khilaf == khilaf &&
      other.usul == usul &&
      other.showUsul == showUsul &&
      other.riwayat == riwayat;

  @override
  int get hashCode => Object.hash(size, ink, khilaf, usul, showUsul, riwayat);
}

/// هندسة أسطر الصفحة: ارتفاع السطر، وحجم الخط، وموضع أول سطر.
class PageGeometry {
  PageGeometry(MushafPage page, Size size)
    : slot = size.height / 15,
      fontSize = (size.width / 16.2).clamp(10.0, size.height / 15 * 0.62),
      top = page.number <= 2
          ? (size.height - page.lines.length * size.height / 15) / 2
          : 0;

  final double slot;
  final double fontSize;

  /// الصفحتان الأوليان أسطرهما متوسطة عموديًا.
  final double top;

  double lineTop(int i) => top + i * slot;
}

/// كلمة مرسومة: موضعها على الصفحة لالتقاط اللمس ولرسم التعليم خلفها.
class WordHit {
  const WordHit(this.rect, this.location, this.glyph, {required this.isKhilaf});
  final Rect rect;
  final String location;
  final String glyph;

  /// الكلمة ملوّنة موضعَ خلاف، فلمسها يفتح بطاقة الخلاف.
  final bool isKhilaf;
}

/// صفحة مرسومة مسبقًا: كل كلماتها مسجّلة في [picture] تُعاد كما هي عند
/// التقليب دون أي قياس أو بناء جديد.
class RenderedPage {
  RenderedPage(this.picture, this.words);
  final ui.Picture picture;

  /// كلمات الصفحة كلها، دون أرقام الآيات.
  final List<WordHit> words;

  WordHit? wordAt(Offset p) {
    for (final w in words) {
      if (w.rect.contains(p)) return w;
    }
    return null;
  }
}

/// يرسم أسطر صفحات المصحف ويحتفظ بآخر الصفحات المرسومة.
///
/// سبب البطء السابق: كانت كل كلمة عنصر Text مستقلًا (قرابة ٢٠٠ في الصفحة)،
/// فيُبنى ويُقاس كل ذلك عند ظهور الصفحة، ثم يُعاد قياس كل نص ظاهر كلما حُمّل
/// خط صفحة جديد. الآن تُرسم الصفحة مرة واحدة في صورة (Picture) والقارئ واقف،
/// ويكون التقليب مجرد عرض لصور جاهزة.
class PageRenderer {
  PageRenderer._();

  static const _capacity = 13;
  static final _cache = <(Object, int, PageRenderSpec), RenderedPage>{};

  /// مواصفات آخر صفحة عُرضت، لرسم الصفحات المجاورة بنفس المقاس مسبقًا.
  static PageRenderSpec? lastSpec;

  static RenderedPage? cached(MushafBook book, int page, PageRenderSpec spec) {
    final key = (book.info.id, page, spec);
    final hit = _cache.remove(key);
    if (hit != null) _cache[key] = hit; // الأحدث استعمالًا في آخر القائمة
    return hit;
  }

  /// يعيد صورة الصفحة، ويرسمها إن لم تكن محفوظة. يتطلب أن يكون خطها محمّلًا.
  static RenderedPage render(MushafBook book, int page, PageRenderSpec spec) {
    final found = cached(book, page, spec);
    if (found != null) return found;
    final rendered = _draw(book, book.repo.page(page), spec);
    _cache[(book.info.id, page, spec)] = rendered;
    while (_cache.length > _capacity) {
      final oldest = _cache.keys.first;
      _cache.remove(oldest)!.picture.dispose();
    }
    return rendered;
  }

  /// يرسم الصفحات [pages] في أوقات فراغ الواجهة، لا أثناء حركة التقليب،
  /// بعد تحميل خطوطها. الأقرب أولًا.
  static void prerender(MushafBook book, Iterable<int> pages) {
    for (final n in pages) {
      if (n < 1 || n > book.pageCount) continue;
      book.fonts.ensureLoaded(n).then((_) {
        final spec = lastSpec;
        if (spec == null || cached(book, n, spec) != null) return;
        SchedulerBinding.instance.scheduleTask(() {
          if (lastSpec == spec) render(book, n, spec);
        }, Priority.idle);
      }, onError: (_) {});
    }
  }

  static RenderedPage _draw(
    MushafBook book,
    MushafPage page,
    PageRenderSpec spec,
  ) {
    final g = PageGeometry(page, spec.size);
    final opening = page.number <= 2;
    final fontSize = opening ? g.fontSize * 1.1 : g.fontSize;
    final family = PageFonts.familyFor(page.number);
    final width = spec.size.width;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final hits = <WordHit>[];
    String? previous;

    ui.Paragraph word(String glyph, Color color) {
      final b =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                textDirection: TextDirection.rtl,
                fontFamily: family,
                fontSize: fontSize,
                maxLines: 1,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: color,
                fontFamily: family,
                fontSize: fontSize,
                height: 1,
                // كما في نصوص التطبيق (Material 3): يوزَّع الفراغ بالتساوي
                // أعلى السطر وأسفله.
                leadingDistribution: TextLeadingDistribution.even,
              ),
            )
            ..addText(glyph);
      final p = b.build()
        ..layout(const ui.ParagraphConstraints(width: double.infinity));
      // بعرض لا نهائي يُحاذى النص العربي إلى أقصى اليمين، فيُعاد قياسه بعرضه.
      return p..layout(
        ui.ParagraphConstraints(width: p.maxIntrinsicWidth.ceilToDouble()),
      );
    }

    for (var li = 0; li < page.lines.length; li++) {
      final line = page.lines[li];
      if (line.type != LineType.text) continue;
      final top = g.lineTop(li);
      final words = line.words;
      final paras = <ui.Paragraph>[];
      final isWord = <bool>[];
      final isKhilaf = <bool>[];
      for (var i = 0; i < words.length; i++) {
        final w = words[i];
        // رقم الآية يشارك آخر كلمة في موضعها، فلا يُلوَّن إلا الكلمة نفسها.
        // وقد يقع الرقم أول السطر وكلمته آخر السطر السابق.
        isWord.add(previous != w.location);
        previous = w.location;
        final reading = isWord[i]
            ? book.readingAt(w.location, spec.riwayat)
            : null;
        final shown = reading != null && (reading.isFarsh || spec.showUsul);
        final color = !shown
            ? spec.ink
            : reading.isFarsh
            ? spec.khilaf
            : spec.usul;
        paras.add(word(w.glyph, color));
        isKhilaf.add(shown);
      }
      final total = paras.fold<double>(0, (s, p) => s + p.width);

      // من اليمين إلى اليسار: السطر الممتد يوزّع الفراغ بين الكلمات بالتساوي،
      // والسطر المتوسط يجمع كلماته في الوسط مع هامش صغير لكل كلمة.
      final pad = line.centered ? g.fontSize * 0.12 : 0.0;
      double gap;
      double x;
      if (line.centered) {
        gap = 0;
        x = (width + total + pad * 2 * paras.length) / 2;
      } else {
        gap = paras.length > 1 ? (width - total) / (paras.length - 1) : 0;
        x = width;
      }
      for (var i = 0; i < paras.length; i++) {
        final p = paras[i];
        x -= pad + p.width;
        final y = top + (g.slot - p.height) / 2;
        canvas.drawParagraph(p, Offset(x, y));
        if (isWord[i]) {
          hits.add(
            WordHit(
              Rect.fromLTWH(x, top, p.width, g.slot),
              words[i].location,
              words[i].glyph,
              isKhilaf: isKhilaf[i],
            ),
          );
        }
        x -= pad + gap;
        p.dispose();
      }
    }
    return RenderedPage(recorder.endRecording(), hits);
  }
}

/// يعرض صورة صفحة جاهزة، وخلفها تعليم الكلمات. التعليم خارج الصورة المحفوظة
/// فلا يُعاد رسم الصفحة عند تغييره.
class RenderedPagePainter extends CustomPainter {
  RenderedPagePainter(this.page, this.marks);
  final RenderedPage page;

  /// موضع كل كلمة معلّمة ولون خلفيتها.
  final List<(Rect, Color)> marks;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (rect, color) in marks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            rect.left - 1,
            rect.top + rect.height * 0.06,
            rect.right + 1,
            rect.bottom - rect.height * 0.06,
          ),
          const Radius.circular(6),
        ),
        Paint()..color = color,
      );
    }
    canvas.drawPicture(page.picture);
  }

  @override
  bool shouldRepaint(RenderedPagePainter old) =>
      old.page != page || !listEquals(old.marks, marks);
}

import 'package:material_ui/material_ui.dart';

import '../data/mushaf_data.dart';
import '../data/mushaf_book.dart';
import '../data/riwaya.dart';
import '../data/settings.dart';
import '../data/word_marks.dart';
import '../theme.dart';
import 'bookmark_sheet.dart';
import 'page_renderer.dart';
import 'riwaya_sheet.dart';
import 'word_mark_sheet.dart';
import 'word_focus.dart';

// البسملة بخط الصفحة الأولى من مصحف المدينة (QCF V2)، مقتطعًا في Bismillah.ttf.
const _basmala = '\uFC41 \uFC42 \uFC43 \uFC44';
const _juzNames = [
  'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', //
  'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر',
  'الرابع عشر', 'الخامس عشر', 'السادس عشر', 'السابع عشر', 'الثامن عشر',
  'التاسع عشر', 'العشرون', 'الحادي والعشرون', 'الثاني والعشرون',
  'الثالث والعشرون', 'الرابع والعشرون', 'الخامس والعشرون',
  'السادس والعشرون', 'السابع والعشرون', 'الثامن والعشرون',
  'التاسع والعشرون', 'الثلاثون',
];

String arabicDigits(int n) => n
    .toString()
    .split('')
    .map((d) => String.fromCharCode(0x0660 + int.parse(d)))
    .join();

/// صفحة واحدة من المصحف: ترويسة الجزء والسورة، ثم الأسطر، ثم رقم الصفحة.
class MushafPageView extends StatelessWidget {
  const MushafPageView({
    super.key,
    required this.book,
    required this.number,
    this.onTap,
  });

  final MushafBook book;
  final int number;

  /// لمسة على الصفحة خارج مواضع الخلاف.
  final VoidCallback? onTap;

  /// هامش ذيل الصفحة فوق رقمها وتحته، ضمن ارتفاع ٤٨.
  static const _footerPadding = EdgeInsets.only(top: 6, bottom: 10);

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final b = book;
    return ColoredBox(
      color: c.page,
      child: SafeArea(
        // لوحة المفاتيح (عند تسمية علامة) لا تغيّر أبعاد الصفحة.
        maintainBottomViewPadding: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Column(
            children: [
              _PageHeader(
                juz: _juzNames[b.juzOf(number) - 1],
                surah: b.surah(b.headerSurahOf(number)).name,
              ),
              const SizedBox(height: 6),
              Expanded(
                child: _HafsPageBody(book: b, number: number, onTap: onTap),
              ),
              SizedBox(
                height: 48,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BookmarkButton(
                      book: b,
                      page: number,
                      iconPadding: _footerPadding,
                    ),
                    const Spacer(),
                    Padding(
                      padding: _footerPadding,
                      child: _PageNumber(number: number),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// صفحة حفص: تنتظر خط الصفحة ثم ترسم أسطرها.
class _HafsPageBody extends StatefulWidget {
  const _HafsPageBody({required this.book, required this.number, this.onTap});

  final MushafBook book;
  final int number;
  final VoidCallback? onTap;

  @override
  State<_HafsPageBody> createState() => _HafsPageBodyState();
}

class _HafsPageBodyState extends State<_HafsPageBody> {
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    // الخط محمّل مسبقًا في الغالب: تُرسم الصفحة مباشرة دون إطار انتظار.
    if (widget.book.fonts.isLoaded(widget.number)) {
      return _PageLines(
        page: widget.book.repo.page(widget.number),
        book: widget.book,
        onTap: widget.onTap,
      );
    }
    return FutureBuilder<void>(
      future: widget.book.fonts.ensureLoaded(widget.number),
      builder: (context, snap) {
        if (snap.hasError) {
          return _FontError(onRetry: () => setState(() {}));
        }
        if (snap.connectionState != ConnectionState.done) {
          return Center(child: CircularProgressIndicator(color: c.gold));
        }
        return _PageLines(
          page: widget.book.repo.page(widget.number),
          book: widget.book,
          onTap: widget.onTap,
        );
      },
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.juz, required this.surah});

  final String juz;
  final String surah;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final style = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: c.gold,
    );
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          // أسماء الأجزاء الطويلة («السادس والعشرون») تُصغَّر لتبقى في سطر.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text('الجزء $juz', style: style, maxLines: 1),
            ),
          ),
          const SizedBox(width: 8),
          const RiwayaChip(),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(surah, style: style, maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// أسطر الصفحة: الكلمات مرسومة مسبقًا في صورة واحدة ([PageRenderer])،
/// وفوقها شريط اسم السورة والبسملة في مواضع أسطرها.
class _PageLines extends StatelessWidget {
  const _PageLines({required this.page, required this.book, this.onTap});

  final MushafPage page;
  final MushafBook book;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final showUsul = SettingsScope.of(context).showUsul;
    final chosen = RiwayaScope.of(context).chosenMask;
    final marks = WordMarksScope.of(context);
    final brightness = Theme.of(context).brightness;
    final focused = WordFocusScope.of(context, page.number);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final spec = PageRenderSpec.of(context, size, showUsul, chosen);
        PageRenderer.lastSpec = spec;
        final rendered = PageRenderer.render(book, page.number, spec);
        final g = PageGeometry(page, size);

        final overlays = <Widget>[];
        for (var i = 0; i < page.lines.length; i++) {
          final l = page.lines[i];
          if (l.type == LineType.text) continue;
          overlays.add(
            Positioned(
              top: g.lineTop(i),
              left: 0,
              right: 0,
              height: g.slot,
              child: l.type == LineType.surahHeader
                  ? SurahHeader(surah: l.surah!, height: g.slot)
                  : Center(
                      child: Text(
                        _basmala,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Bismillah',
                          fontSize: g.fontSize,
                          color: c.ink,
                        ),
                      ),
                    ),
            ),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final word = rendered.wordAt(d.localPosition);
            if (word == null || !word.isKhilaf) {
              onTap?.call();
            } else {
              final loc = word.location;
              showKhilafSheet(context, book, loc, book.khilaf[loc]!);
            }
          },
          // الضغط المطوّل على أي كلمة، ولو كانت موضع خلاف، يفتح تعليمها.
          onLongPressStart: (d) {
            final word = rendered.wordAt(d.localPosition);
            if (word == null) return;
            Feedback.forLongPress(context);
            showWordMarkSheet(
              context,
              book: book,
              page: page.number,
              word: word,
            );
          },
          child: Stack(
            children: [
              if (focused.isNotEmpty)
                Positioned.fill(
                  child: CustomPaint(
                    painter: WordFocusPainter([
                      for (final w in rendered.words)
                        if (focused.contains(w.location)) w.rect,
                    ], c.gold),
                  ),
                ),
              Positioned.fill(
                child: CustomPaint(
                  painter: RenderedPagePainter(rendered, [
                    for (final w in rendered.words)
                      if (marks[w.location] case final mark?)
                        (w.rect, mark.background(brightness)),
                  ]),
                ),
              ),
              ...overlays,
            ],
          ),
        );
      },
    );
  }
}

/// بطاقة موضع الخلاف: وجه الرواية المعروضة، ثم الكلمة في كل رواية من
/// الروايات التي اختارها المستخدم.
Future<void> showKhilafSheet(
  BuildContext context,
  MushafBook book,
  String location,
  Khilaf khilaf,
) {
  final parts = location.split(':').map(int.parse).toList();
  final surah = book.surah(parts[0]);
  final current = khilaf.readings[book.info.id];
  final shown = RiwayaScope.of(context).chosenList;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // يتسع لمحتواه كاملًا، ويُمرَّر على الشاشات الصغيرة.
    isScrollControlled: true,
    builder: (context) {
      final c = Theme.of(context).extension<MushafColors>()!;

      Widget row(RiwayaInfo r) {
        final reading = khilaf.readings[r.id];
        final differs = reading != null;
        final color = !differs
            ? c.ink
            : reading.isFarsh
            ? c.khilaf
            : c.usul;
        final selected = r.id == book.info.id;
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(
              color: selected ? AppColors.primary : c.border,
              width: selected ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  r.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: c.muted,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reading?.text ?? khilaf.hafs,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: differs ? r.fontFamily : 'KFGQPCHafs',
                        fontSize: 26,
                        height: 1.6,
                        color: color,
                      ),
                    ),
                    // حفص هي النص نفسه، فلا يُكتب تحتها شيء.
                    if (r.id != RiwayaId.hafs)
                      Text(
                        !differs
                            ? 'كحفص'
                            : reading.reason.isEmpty
                            ? (reading.isFarsh ? 'فرش' : 'أصول')
                            : reading.reason,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'موضع خلاف',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'سورة ${surah.name} · الآية ${arabicDigits(parts[1])}',
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
                if (current != null && current.reason.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.khilaf.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'قرأ ${book.info.name} ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.khilaf,
                            ),
                          ),
                          TextSpan(text: current.reason),
                        ],
                      ),
                      style: TextStyle(fontSize: 15, height: 1.6, color: c.ink),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                for (final r in shown) ...[row(r), const SizedBox(height: 8)],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// شريط اسم السورة: اسمها بخط أسماء السور في مصحف المدينة، داخل إطار
/// مزخرف بألوان التطبيق.
class SurahHeader extends StatelessWidget {
  const SurahHeader({super.key, required this.surah, required this.height});

  final int surah;
  final double height;

  /// خط أسماء السور: «سورة» في U+E000، واسم السورة رقم n في U+E000 + n
  /// مكتوبًا بأرقام عشرية (الطور ٥٢ ← U+E052).
  static String glyphFor(int surah) => String.fromCharCode(
    int.parse('E${surah.toString().padLeft(3, '0')}', radix: 16),
  );

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final style = TextStyle(
      fontFamily: 'SurahNames',
      fontSize: height * 0.9,
      height: 1.0,
      color: c.ink,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: height * 0.04),
      child: CustomPaint(
        painter: _HeaderOrnament(
          c.gold,
          c.frameFill,
          c.page,
          AppColors.primary,
        ),
        // الاسم يُصغَّر ليبقى داخل الخرطوشة مهما طال، مع هامش عن حاشيتها.
        child: LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: height * 0.92,
            child: Center(
              child: SizedBox(
                width: box.maxWidth * 0.36,
                height: height * 0.66,
                child: FittedBox(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    textDirection: TextDirection.rtl,
                    children: [
                      Text(String.fromCharCode(0xE000), style: style),
                      SizedBox(width: height * 0.12),
                      Text(glyphFor(surah), style: style),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الإطار: حاشية ذهبية رفيعة، وفي الطرفين معيّن، وفي الوسط خرطوشة
/// مدببة الطرفين يُكتب فيها الاسم.
class _HeaderOrnament extends CustomPainter {
  _HeaderOrnament(this.gold, this.fill, this.page, this.accent);

  final Color gold;
  final Color fill;
  final Color page;
  final Color accent;

  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height;
    final band = RRect.fromRectAndRadius(
      Offset.zero & s,
      Radius.circular(h * 0.12),
    );
    canvas.drawRRect(band, Paint()..color = fill);
    final line = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final thin = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    canvas.drawRRect(band, line);

    // الخرطوشة الوسطى: مستطيل بطرفين مدببين.
    final cw = s.width * 0.5;
    final ch = h * 0.8;
    final cx = s.width / 2;
    final cy = h / 2;
    Path cartouche(double inset) {
      final w = cw / 2 - inset;
      final hh = ch / 2 - inset;
      final tip = hh * 0.9;
      return Path()
        ..moveTo(cx - w - tip, cy)
        ..quadraticBezierTo(
          cx - w - tip * 0.2,
          cy - hh,
          cx - w + tip * 0.4,
          cy - hh,
        )
        ..lineTo(cx + w - tip * 0.4, cy - hh)
        ..quadraticBezierTo(cx + w + tip * 0.2, cy - hh, cx + w + tip, cy)
        ..quadraticBezierTo(
          cx + w + tip * 0.2,
          cy + hh,
          cx + w - tip * 0.4,
          cy + hh,
        )
        ..lineTo(cx - w + tip * 0.4, cy + hh)
        ..quadraticBezierTo(cx - w - tip * 0.2, cy + hh, cx - w - tip, cy)
        ..close();
    }

    canvas.drawPath(cartouche(0), Paint()..color = page);
    canvas.drawPath(cartouche(0), line);

    // معيّن في كل طرف، بلون التطبيق وحاشية ذهبية.
    final r = h * 0.27;
    for (final x in [h * 0.85, s.width - h * 0.85]) {
      final lozenge = Path()
        ..moveTo(x, cy - r)
        ..lineTo(x + r, cy)
        ..lineTo(x, cy + r)
        ..lineTo(x - r, cy)
        ..close();
      canvas.drawPath(lozenge, Paint()..color = accent.withValues(alpha: 0.85));
      canvas.drawPath(lozenge, thin..strokeWidth = 0.9);
      canvas.drawCircle(Offset(x, cy), r * 0.22, Paint()..color = gold);
      thin.strokeWidth = 0.7;

      // معينات صغيرة بين المعيّن والخرطوشة.
      final from = x < cx ? x + r * 1.6 : cx + cw / 2 + ch * 0.55;
      final to = x < cx ? cx - cw / 2 - ch * 0.55 : x - r * 1.6;
      const n = 3;
      for (var k = 0; k < n; k++) {
        final dx = from + (to - from) * (k + 0.5) / n;
        final d = h * 0.055;
        canvas.drawPath(
          Path()
            ..moveTo(dx, cy - d)
            ..lineTo(dx + d, cy)
            ..lineTo(dx, cy + d)
            ..lineTo(dx - d, cy)
            ..close(),
          Paint()..color = gold,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeaderOrnament old) =>
      old.gold != gold ||
      old.fill != fill ||
      old.page != page ||
      old.accent != accent;
}

class _PageNumber extends StatelessWidget {
  const _PageNumber({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.frameFill,
        border: Border.all(color: c.gold, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        arabicDigits(number),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: c.gold,
        ),
      ),
    );
  }
}

class _FontError extends StatelessWidget {
  const _FontError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'تعذّر تنزيل خط هذه الصفحة.\nتأكد من الاتصال ثم أعد المحاولة.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}

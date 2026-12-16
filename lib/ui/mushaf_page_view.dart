import 'package:material_ui/material_ui.dart';

import '../data/mushaf_data.dart';
import '../data/mushaf_book.dart';
import '../data/page_fonts.dart';
import '../data/riwaya.dart';
import '../data/settings.dart';
import '../theme.dart';
import 'riwaya_sheet.dart';

const _basmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';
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
  const MushafPageView({super.key, required this.book, required this.number});

  final MushafBook book;
  final int number;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final b = book;
    return ColoredBox(
      color: c.page,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: [
              _PageHeader(
                juz: _juzNames[b.juzOf(number) - 1],
                surah: b.surah(b.headerSurahOf(number)).name,
              ),
              const SizedBox(height: 6),
              Expanded(
                child: _HafsPageBody(book: b, number: number),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Spacer(),
                  _PageNumber(number: number),
                ],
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
  const _HafsPageBody({required this.book, required this.number});

  final MushafBook book;
  final int number;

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

class _PageLines extends StatelessWidget {
  const _PageLines({required this.page, required this.book});

  final MushafPage page;
  final MushafBook book;

  MushafRepository get repo => book.repo;

  /// الصفحتان الأولى والثانية مزخرفتان وأسطرهما متوسطة غير ممتدة.
  bool get _isOpeningPage => page.number <= 2;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return LayoutBuilder(
      builder: (context, box) {
        // أطول سطر في المصحف قرابة ١٥٫٨ ضعف حجم الخط.
        final byWidth = box.maxWidth / 16.2;
        final slot = box.maxHeight / 15;
        final fontSize = byWidth.clamp(10.0, slot * 0.62);
        final family = PageFonts.familyFor(page.number);

        Widget line(MushafLine l) {
          switch (l.type) {
            case LineType.surahHeader:
              return SurahHeader(name: repo.surah(l.surah!).name, height: slot);
            case LineType.basmala:
              return Center(
                child: Text(
                  _basmala,
                  style: TextStyle(
                    fontFamily: 'KFGQPCHafs',
                    fontSize: fontSize * 1.05,
                    color: c.ink,
                  ),
                ),
              );
            case LineType.text:
              return Row(
                mainAxisAlignment: l.centered
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < l.words.length; i++)
                    _word(context, l.words, i, family, fontSize, l.centered),
                ],
              );
          }
        }

        final lines = [
          for (final l in page.lines) SizedBox(height: slot, child: line(l)),
        ];
        return Column(
          mainAxisAlignment: _isOpeningPage
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: lines,
        );
      },
    );
  }
}

extension on _PageLines {
  /// كلمة من خط الصفحة. موضع الخلاف يُلوَّن ويفتح بطاقة الخلاف عند لمسه.
  /// رقم الآية يشارك آخر كلمة في موضعها، فلا يُلوَّن إلا الكلمة نفسها.
  Widget _word(
    BuildContext context,
    List<MushafWord> words,
    int i,
    String family,
    double fontSize,
    bool centered,
  ) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final w = words[i];
    final isWord = i == 0 || words[i - 1].location != w.location;
    final reading = isWord ? book.readingAt(w.location) : null;
    final shown =
        reading != null &&
        (reading.isFarsh || SettingsScope.of(context).showUsul);
    Widget text = Text(
      w.glyph,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: family,
        fontSize: _isOpeningPage ? fontSize * 1.1 : fontSize,
        color: !shown
            ? c.ink
            : reading.isFarsh
            ? c.khilaf
            : c.usul,
        height: 1,
      ),
    );
    if (shown) {
      text = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showKhilafSheet(
          context,
          book,
          w.location,
          book.khilaf[w.location]!,
        ),
        child: text,
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: centered ? fontSize * 0.12 : 0),
      child: text,
    );
  }
}

/// بطاقة موضع الخلاف: وجه الرواية المعروضة، ثم الكلمة في كل رواية.
Future<void> showKhilafSheet(
  BuildContext context,
  MushafBook book,
  String location,
  Khilaf khilaf,
) {
  final parts = location.split(':').map(int.parse).toList();
  final surah = book.surah(parts[0]);
  final current = khilaf.readings[book.info.id];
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
                for (final r in riwayat) ...[row(r), const SizedBox(height: 8)],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// شريط اسم السورة بإطار مزخرف بسيط.
class SurahHeader extends StatelessWidget {
  const SurahHeader({super.key, required this.name, required this.height});

  final String name;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: height * 0.08),
      child: CustomPaint(
        painter: _HeaderOrnament(c.gold, c.frameFill),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: c.page,
              border: Border.all(color: c.gold, width: 1.2),
              borderRadius: BorderRadius.circular(height),
            ),
            // بخط الترويسة نفسه (المراعي)، لأن خط المصحف لا يناسب الاسم غير المشكول.
            child: Text(
              'سورة $name',
              style: TextStyle(
                fontFamily: 'Almarai',
                fontWeight: FontWeight.w700,
                fontSize: height * 0.34,
                height: 1.6,
                color: c.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderOrnament extends CustomPainter {
  _HeaderOrnament(this.gold, this.fill);

  final Color gold;
  final Color fill;

  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & s,
      const Radius.circular(5),
    );
    canvas.drawRRect(r, Paint()..color = fill);
    final stroke = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(r, stroke);
    canvas.drawRRect(r.deflate(3.5), stroke..strokeWidth = 0.8);
    final cy = s.height / 2;
    final rad = s.height * 0.26;
    for (final cx in [s.height * 0.75, s.width - s.height * 0.75]) {
      canvas.drawCircle(Offset(cx, cy), rad, stroke);
      canvas.drawCircle(Offset(cx, cy), rad * 0.45, stroke);
    }
  }

  @override
  bool shouldRepaint(_HeaderOrnament old) =>
      old.gold != gold || old.fill != fill;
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

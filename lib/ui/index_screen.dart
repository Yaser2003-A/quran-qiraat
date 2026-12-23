import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/bookmarks.dart';
import '../data/mushaf_book.dart';
import '../data/mushaf_data.dart';
import '../data/quran_search.dart';
import '../data/reading_progress.dart';
import '../theme.dart';
import 'bookmark_sheet.dart';
import 'mushaf_page_view.dart' show arabicDigits;
import 'riwaya_sheet.dart';
import 'settings_screen.dart' show AppToggleButton;

/// فهرس السور مع بطاقة «متابعة القراءة» وموضع القراءة في كل سورة برقم الصفحة،
/// والبحث عن سورة أو عن كلمة في القرآن كله.
class IndexScreen extends StatefulWidget {
  const IndexScreen({
    super.key,
    required this.book,
    required this.progress,
    required this.onOpenPage,
    required this.onOpenWord,
  });

  final MushafBook book;
  final ReadingProgress progress;
  final ValueChanged<int> onOpenPage;

  /// يفتح صفحة نتيجة بحث ويظلل كلماتها (مواضعها سورة:آية:كلمة).
  final void Function(int page, Set<String> locations) onOpenWord;

  @override
  State<IndexScreen> createState() => _IndexScreenState();
}

class _IndexScreenState extends State<IndexScreen> {
  final _field = TextEditingController();
  String _query = '';
  bool _wholeWord = false;
  bool _showBookmarks = false;

  QuranSearch? _search;
  bool _searchFailed = false;
  List<SearchHit> _hits = const [];

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  bool get _searching => QuranSearch.isSearchable(_query);

  void _setQuery(String q) {
    setState(() => _query = q);
    _runSearch();
  }

  Future<void> _runSearch() async {
    if (_searching && _search == null) {
      setState(() => _searchFailed = false);
      try {
        _search = await QuranSearch.load();
      } catch (_) {
        if (mounted) setState(() => _searchFailed = true);
        return;
      }
      if (!mounted) return;
    }
    // ما كتبه القارئ أثناء تحميل النص يُبحث عنه هنا بآخر صورة له.
    setState(() {
      _hits = _searching
          ? _search!.search(_query, wholeWord: _wholeWord)
          : const [];
    });
  }

  void _clear() {
    _field.clear();
    _setQuery('');
  }

  void _openHit(SearchHit hit) {
    FocusScope.of(context).unfocus();
    widget.onOpenWord(widget.book.repo.pageOf(hit.location), hit.locations);
  }

  bool _matches(Surah s) {
    final q = _query.trim();
    if (q.isEmpty) return true;
    final name = normalizeArabic(q);
    return (name.isNotEmpty && normalizeArabic(s.name).contains(name)) ||
        s.number.toString() == q ||
        arabicDigits(s.number) == q;
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final bookmarks = RiwayaScope.of(context).bookmarksFor(widget.book.info.id);
    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([widget.progress, bookmarks]),
        builder: (context, _) {
          final surahs = widget.book.surahs.where(_matches).toList();
          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'الفهرس',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              // أثناء البحث تفسح البطاقة مكانها للنتائج.
              SliverToBoxAdapter(
                child:
                    widget.progress.lastPage == null ||
                        (_query.isNotEmpty && !_showBookmarks)
                    ? null
                    : _ContinueCard(
                        book: widget.book,
                        progress: widget.progress,
                        onTap: () =>
                            widget.onOpenPage(widget.progress.lastPage!),
                      ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: AppToggleButton(
                          label: 'السور',
                          selected: !_showBookmarks,
                          onTap: () => setState(() => _showBookmarks = false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppToggleButton(
                          label: bookmarks.count == 0
                              ? 'العلامات'
                              : 'العلامات (${arabicDigits(bookmarks.count)})',
                          selected: _showBookmarks,
                          onTap: () => setState(() => _showBookmarks = true),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showBookmarks)
                _BookmarkList(
                  book: widget.book,
                  bookmarks: bookmarks,
                  onOpenPage: widget.onOpenPage,
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      controller: _field,
                      onChanged: _setQuery,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'ابحث عن سورة أو كلمة في القرآن',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'مسح البحث',
                                icon: const Icon(Icons.close),
                                onPressed: _clear,
                              ),
                        filled: true,
                        fillColor: c.surface,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: c.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: c.border),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_searching && surahs.isNotEmpty)
                  const SliverToBoxAdapter(child: _SectionTitle('السور')),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, _searching ? 4 : 16),
                  sliver: SliverList.separated(
                    itemCount: surahs.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: c.border.withValues(alpha: .5),
                    ),
                    itemBuilder: (context, i) {
                      final s = surahs[i];
                      final last = widget.progress.lastPageInSurah(s.number);
                      return _SurahTile(
                        surah: s,
                        lastPage: last,
                        onTap: () => widget.onOpenPage(last ?? s.startPage),
                      );
                    },
                  ),
                ),
                if (_searching) ..._ayahResults(c),
              ],
            ],
          );
        },
      ),
    );
  }

  List<Widget> _ayahResults(MushafColors c) {
    if (_searchFailed) {
      return [
        SliverToBoxAdapter(
          child: Center(
            child: TextButton(
              onPressed: _runSearch,
              child: const Text('تعذّر البحث في الآيات. أعد المحاولة'),
            ),
          ),
        ),
      ];
    }
    if (_search == null) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator(color: c.gold)),
          ),
        ),
      ];
    }
    final times = _hits.fold(0, (n, h) => n + h.occurrences);
    return [
      SliverToBoxAdapter(
        child: _SectionTitle(
          'الآيات',
          trailing: _hits.isEmpty
              ? null
              : 'المواضع: ${arabicDigits(times)} · '
                    'الآيات: ${arabicDigits(_hits.length)}',
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              for (final (label, whole) in const [
                ('جزء من الكلمة', false),
                ('الكلمة كاملة', true),
              ]) ...[
                Expanded(
                  child: _ModeButton(
                    label: label,
                    selected: _wholeWord == whole,
                    onTap: () {
                      _wholeWord = whole;
                      _runSearch();
                    },
                  ),
                ),
                if (!whole) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ),
      if (_hits.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'لا توجد آية فيها «${_query.trim()}»',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: c.muted),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          sliver: SliverList.separated(
            itemCount: _hits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _AyahTile(
              hit: _hits[i],
              surah: widget.book.surah(_hits[i].ayah.surah).name,
              page: widget.book.repo.pageOf(_hits[i].location),
              onTap: () => _openHit(_hits[i]),
            ),
          ),
        ),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: TextStyle(fontSize: 12, color: c.muted)),
        ],
      ),
    );
  }
}

/// زر اختيار بقاعدة التطبيق: المختار بلون التطبيق ونص أبيض، وغيره بإطار.
class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? AppColors.primary : c.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نتيجة بحث: اسم السورة ورقم الآية، ثم الآية كاملة والكلمة ملوّنة فيها.
class _AyahTile extends StatelessWidget {
  const _AyahTile({
    required this.hit,
    required this.surah,
    required this.page,
    required this.onTap,
  });

  final SearchHit hit;
  final String surah;
  final int page;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final accent = Theme.of(context).colorScheme.primary;
    final words = hit.ayah.words;
    final radius = BorderRadius.circular(12);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'سورة $surah · الآية ${arabicDigits(hit.ayah.number)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    'ص ${arabicDigits(page)}',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    for (var i = 0; i < words.length; i++) ...[
                      TextSpan(
                        text: words[i],
                        style: hit.matched.contains(i)
                            ? TextStyle(
                                color: accent,
                                backgroundColor: c.gold.withValues(alpha: 0.22),
                              )
                            : null,
                      ),
                      const TextSpan(text: ' '),
                    ],
                  ],
                ),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'KFGQPCHafs',
                  fontSize: 22,
                  height: 1.8,
                  color: c.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// العلامات المرجعية: لمس العلامة يفتح صفحتها، وزر القلم يعدّل اسمها أو يحذفها.
class _BookmarkList extends StatelessWidget {
  const _BookmarkList({
    required this.book,
    required this.bookmarks,
    required this.onOpenPage,
  });

  final MushafBook book;
  final Bookmarks bookmarks;
  final ValueChanged<int> onOpenPage;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final marks = bookmarks.all;
    if (marks.isEmpty) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 16),
        sliver: SliverToBoxAdapter(
          child: Column(
            children: [
              Icon(Icons.bookmark_border, size: 36, color: c.muted),
              const SizedBox(height: 12),
              Text(
                'لا توجد علامات بعد.\n'
                'المس أيقونة العلامة أسفل أي صفحة في المصحف لتضيفها هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.7, color: c.muted),
              ),
            ],
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      sliver: SliverList.separated(
        itemCount: marks.length,
        separatorBuilder: (_, _) =>
            Divider(height: 1, color: c.border.withValues(alpha: .5)),
        itemBuilder: (context, i) {
          final mark = marks[i];
          final place = pagePlace(book, mark.page);
          return InkWell(
            onTap: () => onOpenPage(mark.page),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  Icon(
                    Icons.bookmark,
                    size: 26,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // العلامة بلا اسم تُعرف بموضعها وحده.
                        Text(
                          mark.name.isEmpty ? place : mark.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (mark.name.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            place,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'تعديل العلامة',
                    icon: Icon(Icons.edit_outlined, size: 20, color: c.muted),
                    onPressed: () =>
                        showBookmarkSheet(context, book, bookmarks, mark.page),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({
    required this.book,
    required this.progress,
    required this.onTap,
  });

  final MushafBook book;
  final ReadingProgress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pageNumber = progress.lastPage!.clamp(1, book.pageCount);
    final surah = book.surah(book.headerSurahOf(pageNumber));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Material(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'متابعة القراءة',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFCFE6E3),
                        ),
                      ),
                      Text(
                        '${surah.name} · الصفحة ${arabicDigits(pageNumber)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'الجزء ${arabicDigits(book.juzOf(pageNumber))}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFCFE6E3),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left, color: Colors.white, size: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  const _SurahTile({
    required this.surah,
    required this.lastPage,
    required this.onTap,
  });

  final Surah surah;
  final int? lastPage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final started = lastPage != null;
    final done = started && lastPage! >= surah.endPage;
    final fraction = started
        ? ((lastPage! - surah.startPage + 1) / surah.pageCount).clamp(0.0, 1.0)
        : 0.0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Row(
          children: [
            _NumberDiamond(number: surah.number),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          surah.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'ص ${arabicDigits(surah.startPage)}',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                  Text(
                    '${surah.isMadani ? 'مدنية' : 'مكية'} · ${arabicDigits(surah.ayahCount)} آية',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                  if (started) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: fraction,
                              minHeight: 4,
                              color: AppColors.primary,
                              backgroundColor: c.border.withValues(alpha: .5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          done
                              ? 'أتممتها'
                              : 'وصلت إلى الصفحة ${arabicDigits(lastPage!)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberDiamond extends StatelessWidget {
  const _NumberDiamond({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return SizedBox(
      width: 40,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                border: Border.all(color: c.gold, width: 1.5),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          Text(
            arabicDigits(number),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.gold,
            ),
          ),
        ],
      ),
    );
  }
}

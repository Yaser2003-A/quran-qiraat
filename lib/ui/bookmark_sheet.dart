import 'package:material_ui/material_ui.dart';

import '../data/bookmarks.dart';
import '../data/mushaf_book.dart';
import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;
import 'riwaya_sheet.dart';

/// زر العلامة أسفل صفحة المصحف: ممتلئ إن كانت على الصفحة علامة.
/// يملأ ارتفاع ذيل الصفحة كله ليسهل لمسه.
class BookmarkButton extends StatelessWidget {
  const BookmarkButton({
    super.key,
    required this.book,
    required this.page,
    required this.iconPadding,
  });

  final MushafBook book;
  final int page;

  /// يضبط الأيقونة على محاذاة رقم الصفحة.
  final EdgeInsets iconPadding;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final bookmarks = RiwayaScope.of(context).bookmarksFor(book.info.id);
    return ListenableBuilder(
      listenable: bookmarks,
      builder: (context, _) {
        final marked = bookmarks.on(page) != null;
        return Semantics(
          button: true,
          label: marked ? 'تعديل علامة الصفحة' : 'وضع علامة على الصفحة',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showBookmarkSheet(context, book, bookmarks, page),
            child: Container(
              width: 48,
              padding: iconPadding,
              alignment: AlignmentDirectional.centerStart,
              child: Icon(
                marked ? Icons.bookmark : Icons.bookmark_border,
                size: 26,
                color: marked ? Theme.of(context).colorScheme.primary : c.muted,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// وصف موضع الصفحة: السورة والجزء ورقم الصفحة.
String pagePlace(MushafBook book, int page) =>
    'سورة ${book.surah(book.headerSurahOf(page)).name}'
    ' · الجزء ${arabicDigits(book.juzOf(page))}'
    ' · الصفحة ${arabicDigits(page)}';

/// لوحة العلامة: اسم اختياري ثم حفظ، ومعها الحذف إن كانت العلامة موجودة.
Future<void> showBookmarkSheet(
  BuildContext context,
  MushafBook book,
  Bookmarks bookmarks,
  int page,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  // ترتفع اللوحة فوق لوحة المفاتيح.
  isScrollControlled: true,
  builder: (_) => _BookmarkSheet(
    bookmarks: bookmarks,
    page: page,
    place: pagePlace(book, page),
  ),
);

class _BookmarkSheet extends StatefulWidget {
  const _BookmarkSheet({
    required this.bookmarks,
    required this.page,
    required this.place,
  });

  final Bookmarks bookmarks;
  final int page;
  final String place;

  @override
  State<_BookmarkSheet> createState() => _BookmarkSheetState();
}

class _BookmarkSheetState extends State<_BookmarkSheet> {
  late final Bookmark? _existing = widget.bookmarks.on(widget.page);
  late final _name = TextEditingController(text: _existing?.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    widget.bookmarks.put(widget.page, _name.text);
    Navigator.pop(context);
  }

  void _remove() {
    widget.bookmarks.remove(widget.page);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const size = Size.fromHeight(44);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c.border),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _existing == null ? 'علامة على هذه الصفحة' : 'علامة الصفحة',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(widget.place, style: TextStyle(fontSize: 13, color: c.muted)),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              maxLength: 60,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                hintText: 'اسم العلامة (اختياري)',
                counterText: '',
                filled: true,
                fillColor: c.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                border: border,
                enabledBorder: border,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: size,
                      shape: shape,
                    ),
                    child: const Text('حفظ'),
                  ),
                ),
                if (_existing != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _remove,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: c.surface,
                        foregroundColor: c.ink,
                        side: BorderSide(color: c.border),
                        minimumSize: size,
                        shape: shape,
                      ),
                      child: const Text('حذف العلامة'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

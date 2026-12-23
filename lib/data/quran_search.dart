import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// يوحّد الكلمة للبحث: بلا تشكيل ولا علامات وقف، والهمزات على الألف ألفًا،
/// والتاء المربوطة هاءً، والألف المقصورة ياءً. فيجد القارئ الكلمة كيفما كتبها.
String normalizeArabic(String text) => text
    .replaceAll(_marks, '')
    .replaceAll(_alefs, 'ا')
    // «مسؤول» و«مسئول» و«رءوف» و«رؤوف»: كتابتان لكلمة واحدة.
    .replaceAll(_hamzaWaw, 'و')
    .replaceAll('ؤ', 'و')
    .replaceAll(_yehs, 'ي')
    .replaceAll('ک', 'ك')
    .replaceAll('ة', 'ه')
    .replaceAll('ء', '')
    .replaceAll(_notLetters, ' ')
    .trim();

final _marks = RegExp('[\u0610-\u061A\u0640\u064B-\u065F\u0670\u06D6-\u06ED]');
final _alefs = RegExp('[أإآٱ]');
final _hamzaWaw = RegExp('[ئؤ]و');
final _lillah = RegExp(r'^([وف]?)لله$');
final _lamAl = RegExp('^([وف]?)لل');
final _yehs = RegExp('[ىئی]');
final _notLetters = RegExp('[^\u0621-\u064A]+');

/// الألف والواو والياء الصغيرة في الرسم العثماني حروفًا كاملة، ليُعثر على
/// «السماوات» و«داوود» وإن كُتبت في المصحف بألف خنجرية أو واو صغيرة. الواو
/// والياء في آخر الكلمة صلة للهاء تُنطق ولا تُكتب، فلا تُعدّ.
String _spellSmallLetters(String uthmani) => uthmani
    .replaceAll(RegExp('(?<!ى[\u064B-\u065F]*)\u0670'), 'ا')
    .replaceAll(RegExp('\u06E5(?=.*[\u0621-\u064A])'), 'و')
    .replaceAll(RegExp('[\u06E6\u06E7](?=.*[\u0621-\u064A])'), 'ي')
    .replaceAll('\u06E8', 'ن');

class _Word {
  _Word(String uthmani, String plain)
    : forms = {
        for (final f in [
          normalizeArabic(plain),
          normalizeArabic(plain).replaceAll(' ', ''),
          normalizeArabic(uthmani),
          normalizeArabic(_spellSmallLetters(uthmani)),
        ]) ...[f, _restoreAl(f)],
      }.toList(growable: false);

  /// لام الجر تُسقط ألف «ال»، فتُعاد ليُعثر على «الله» في «لله»، وعلى
  /// «الناس» في «للناس».
  static String _restoreAl(String word) => word
      .replaceFirstMapped(_lillah, (m) => '${m[1]}لالله')
      .replaceFirstMapped(_lamAl, (m) => '${m[1]}لال');

  /// ما قد يكتبه القارئ لهذه الكلمة. قد تكون في الإملائي كلمتين («يا أيها»).
  final List<String> forms;
}

class SearchAyah {
  SearchAyah._(this.surah, this.number, this.words, this._search, this._onPage);

  final int surah;
  final int number;

  /// كلمات الآية بالرسم العثماني.
  final List<String> words;
  final List<_Word> _search;

  /// رقم كل كلمة في صفحة المصحف إن خالف ترتيبها في النص.
  final List<int>? _onPage;

  /// مواضع الكلمة [i] في صفحات المصحف (سورة:آية:كلمة). أكثر من موضع إن
  /// كُتبت في الصفحة كلمتين.
  List<String> locationsOf(int i) {
    final first = _onPage?[i] ?? i + 1;
    final next = i + 1 < words.length ? (_onPage?[i + 1] ?? i + 2) : first + 1;
    return [for (var w = first; w < next; w++) '$surah:$number:$w'];
  }
}

/// آية وردت فيها كلمة البحث، ومواضع الكلمات المطابقة فيها.
class SearchHit {
  const SearchHit(this.ayah, this.matched, this.occurrences);

  final SearchAyah ayah;

  /// ترتيب الكلمات المطابقة في [SearchAyah.words].
  final Set<int> matched;

  /// كم مرة وردت الكلمة (أو العبارة) في الآية.
  final int occurrences;

  /// موضع أول كلمة مطابقة، لفتح صفحتها.
  String get location => ayah.locationsOf(matched.first).first;

  Set<String> get locations => {
    for (final i in matched) ...ayah.locationsOf(i),
  };
}

/// البحث في نص القرآن كله.
class QuranSearch {
  QuranSearch._(this.ayat);

  /// أقل عدد من الحروف يبدأ به البحث.
  static const minLetters = 2;

  static const asset = 'assets/data/ayat.json';

  final List<SearchAyah> ayat;

  static Future<QuranSearch>? _shared;

  /// يُقرأ النص مرة واحدة عند أول بحث، خارج خيط الواجهة.
  static Future<QuranSearch> load() => _shared ??= rootBundle
      .loadString(asset, cache: false)
      .then((s) => compute(QuranSearch.parse, s))
      .catchError((Object e) {
        _shared = null;
        throw e;
      });

  static QuranSearch parse(String json) {
    final surahs = (jsonDecode(json) as List).cast<List>();
    return QuranSearch._([
      for (var s = 0; s < surahs.length; s++)
        for (var a = 0; a < surahs[s].length; a++)
          _parseAyah(s + 1, a + 1, surahs[s][a] as List),
    ]);
  }

  static SearchAyah _parseAyah(int surah, int number, List json) {
    final words = (json[0] as String).split(' ');
    final plain = (json[1] as String).split(' ');
    return SearchAyah._(surah, number, words, [
      for (var i = 0; i < words.length; i++)
        _Word(words[i], plain[i].replaceAll('_', ' ')),
    ], json.length > 2 ? (json[2] as List).cast<int>() : null);
  }

  static bool isSearchable(String query) =>
      normalizeArabic(query).length >= minLetters;

  /// الآيات التي وردت فيها [query] بترتيب المصحف. تُطابق جزءًا من الكلمة
  /// («رحم» في «الرحمن»)، أو الكلمة كما هي فقط إن كان [wholeWord].
  List<SearchHit> search(String query, {bool wholeWord = false}) {
    final q = normalizeArabic(query);
    if (q.length < minLetters) return const [];
    final hits = <SearchHit>[];
    for (final ayah in ayat) {
      final words = ayah._search;
      Set<int>? matched;
      var occurrences = 0;
      for (var i = 0; i < words.length; i++) {
        final n = _matchFrom(words, i, q, wholeWord);
        if (n == 0) continue;
        occurrences++;
        (matched ??= {}).addAll([for (var k = 0; k < n; k++) i + k]);
      }
      if (matched != null) hits.add(SearchHit(ayah, matched, occurrences));
    }
    return hits;
  }

  /// عدد الكلمات التي تغطيها العبارة [q] بدءًا من الكلمة [i]، أو صفر.
  static int _matchFrom(List<_Word> words, int i, String q, bool whole) {
    for (final f in words[i].forms) {
      if (whole ? ' $f '.contains(' $q ') : f.contains(q)) return 1;
      for (var p = q.indexOf(' '); p > 0; p = q.indexOf(' ', p + 1)) {
        final head = q.substring(0, p);
        if (!(whole ? ' $f'.endsWith(' $head') : f.endsWith(head))) continue;
        final rest = _matchRest(words, i + 1, q.substring(p + 1), whole);
        if (rest > 0) return rest + 1;
      }
    }
    return 0;
  }

  /// بقية العبارة: كلماتها الوسطى كاملة، وآخرها قد يكون أول كلمة لم تكتمل.
  static int _matchRest(List<_Word> words, int i, String q, bool whole) {
    if (i >= words.length) return 0;
    for (final f in words[i].forms) {
      if (whole ? '$f '.startsWith('$q ') : f.startsWith(q)) return 1;
      if (q.startsWith('$f ')) {
        final rest = _matchRest(words, i + 1, q.substring(f.length + 1), whole);
        if (rest > 0) return rest + 1;
      }
    }
    return 0;
  }
}

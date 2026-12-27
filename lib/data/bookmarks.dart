import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// علامة مرجعية على صفحة، باسم يكتبه المستخدم أو فارغ.
class Bookmark {
  const Bookmark(this.page, [this.name = '']);

  final int page;
  final String name;
}

/// العلامات المرجعية المحفوظة على الجهاز: علامة واحدة لكل صفحة على الأكثر.
class Bookmarks extends ChangeNotifier {
  Bookmarks(this._prefs, {this.prefix = ''}) {
    _read();
  }

  /// يعيد قراءة العلامات بعد استعادتها من حساب القارئ.
  void reload() {
    _names.clear();
    _read();
    notifyListeners();
  }

  void _read() {
    final saved = _prefs.getString(_key);
    if (saved == null) return;
    for (final e in (jsonDecode(saved) as Map<String, dynamic>).entries) {
      _names[int.parse(e.key)] = e.value as String;
    }
  }

  /// يميّز علامات كل رواية عن غيرها، كما في موضع القراءة.
  final String prefix;
  final SharedPreferences _prefs;

  String get _key => '${prefix}bookmarks';

  /// اسم العلامة لكل صفحة عليها علامة.
  final Map<int, String> _names = {};

  int get count => _names.length;

  /// العلامات بترتيب صفحات المصحف.
  List<Bookmark> get all => [
    for (final page in _names.keys.toList()..sort())
      Bookmark(page, _names[page]!),
  ];

  /// علامة الصفحة، أو null إن لم تكن عليها علامة.
  Bookmark? on(int page) {
    final name = _names[page];
    return name == null ? null : Bookmark(page, name);
  }

  /// يضع علامة على الصفحة، أو يغيّر اسمها إن كانت موجودة.
  Future<void> put(int page, String name) {
    _names[page] = name.trim();
    return _save();
  }

  Future<void> remove(int page) {
    _names.remove(page);
    return _save();
  }

  Future<void> _save() {
    notifyListeners();
    return _prefs.setString(
      _key,
      jsonEncode({for (final e in _names.entries) '${e.key}': e.value}),
    );
  }
}

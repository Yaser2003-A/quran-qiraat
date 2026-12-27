import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ألوان تعليم الكلمات. ليس فيها أحمر ولا أزرق، فهما لمواضع الخلاف.
/// الاسم البرمجي هو المحفوظ على الجهاز، فلا يُغيَّر.
enum MarkColor {
  yellow('أصفر', Color(0xFFF7DE7A), Color(0xFF5C4E12)),
  green('أخضر', Color(0xFFBFE3B4), Color(0xFF28502F)),
  orange('برتقالي', Color(0xFFFBCB98), Color(0xFF6B3F14)),
  purple('بنفسجي', Color(0xFFDACBF2), Color(0xFF4A3A6B));

  const MarkColor(this.label, this._light, this._dark);

  final String label;
  final Color _light;
  final Color _dark;

  /// لون الخلفية خلف الكلمة: فاتح في الوضع الفاتح وداكن في الليلي، فتبقى
  /// الكلمة مقروءة بلونها الأصلي.
  Color background(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;
}

/// الكلمات التي علّمها القارئ، محفوظة على الجهاز بموضعها (سورة:آية:كلمة).
/// مشتركة بين الروايات لأنها كلها على صفحات حفص نفسها.
class WordMarks extends ChangeNotifier {
  WordMarks(this._prefs) : _marks = _read(_prefs);

  static const _key = 'word_marks';
  final SharedPreferences _prefs;
  final Map<String, MarkColor> _marks;

  static Map<String, MarkColor> _read(SharedPreferences prefs) {
    final saved = prefs.getString(_key);
    if (saved == null) return {};
    final colors = MarkColor.values.asNameMap();
    return {
      for (final e in (jsonDecode(saved) as Map<String, dynamic>).entries)
        e.key: ?colors[e.value],
    };
  }

  /// يعيد قراءة التعليم بعد استعادته من حساب القارئ.
  void reload() {
    _marks
      ..clear()
      ..addAll(_read(_prefs));
    notifyListeners();
  }

  MarkColor? operator [](String location) => _marks[location];

  /// يعلّم الكلمة باللون [color]، أو يزيل تعليمها إن كان null.
  Future<void> set(String location, MarkColor? color) async {
    if (color == null) {
      _marks.remove(location);
    } else {
      _marks[location] = color;
    }
    notifyListeners();
    await _prefs.setString(
      _key,
      jsonEncode({for (final e in _marks.entries) e.key: e.value.name}),
    );
  }
}

/// يتيح الكلمات المعلّمة لصفحات المصحف، ويعيد رسم التعليم عند تغيّره.
class WordMarksScope extends InheritedNotifier<WordMarks> {
  const WordMarksScope({
    super.key,
    required WordMarks marks,
    required super.child,
  }) : super(notifier: marks);

  static WordMarks of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordMarksScope>()!.notifier!;
}

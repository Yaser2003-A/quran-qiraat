import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/reader_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('الدمج', () {
    test('أول ربط: تُجمع البيانات ويُقدَّم الحساب عند الاختلاف', () {
      final merged = mergeReaderData(
        base: null,
        // جهاز جديد سجّل صفحته الأولى للتو، فوقته أحدث.
        local: {'last_page': 1, 'last_read_at': 900, 'bookmarks|5': 'هنا'},
        remote: {
          'last_page': 300,
          'last_read_at': 100,
          'bookmarks|7': '',
          'theme_mode': 'dark',
        },
      );
      expect(merged, {
        'last_page': 300,
        'last_read_at': 100,
        'bookmarks|5': 'هنا',
        'bookmarks|7': '',
        'theme_mode': 'dark',
      });
    });

    test('إضافة على جهاز وحذف على آخر يصلان معًا', () {
      final merged = mergeReaderData(
        base: {'bookmarks|5': '', 'bookmarks|6': ''},
        local: {'bookmarks|5': '', 'bookmarks|6': '', 'bookmarks|9': 'ورد'},
        remote: {'bookmarks|6': '', 'word_marks|2:255:1': 'green'},
      );
      expect(merged, {
        'bookmarks|6': '',
        'bookmarks|9': 'ورد',
        'word_marks|2:255:1': 'green',
      });
    });

    test('فتح التطبيق على الصفحة نفسها لا يغلب قراءة أحدث على جهاز آخر', () {
      final merged = mergeReaderData(
        base: {'last_page': 10, 'last_read_at': 100},
        local: {'last_page': 10, 'last_read_at': 500},
        remote: {'last_page': 40, 'last_read_at': 300},
      );
      expect(merged, {'last_page': 40, 'last_read_at': 300});
    });

    test('قرأ على الجهازين: تُقدَّم القراءة الأحدث، لكل رواية على حدة', () {
      final merged = mergeReaderData(
        base: {'last_page': 10, 'warsh_last_page': 10},
        local: {
          'last_page': 20,
          'last_read_at': 500,
          'warsh_last_page': 21,
          'warsh_last_read_at': 100,
        },
        remote: {
          'last_page': 40,
          'last_read_at': 300,
          'warsh_last_page': 41,
          'warsh_last_read_at': 200,
        },
      );
      expect(merged, {
        'last_page': 20,
        'last_read_at': 500,
        'warsh_last_page': 41,
        'warsh_last_read_at': 200,
      });
    });

    test('قيمة من نسخة أحدث من التطبيق تبقى في الحساب', () {
      final merged = mergeReaderData(
        base: {'new_setting': 1},
        local: {},
        remote: {'new_setting': 1},
      );
      expect(merged, {'new_setting': 1});
    });
  });

  test('الكتابة على الجهاز ثم القراءة منه تعيد البيانات نفسها', () async {
    SharedPreferences.setMockInitialValues({
      'cloud_email': 'x',
      'last_page': 3,
    });
    final prefs = await SharedPreferences.getInstance();
    final data = <String, Object>{
      'theme_mode': 'dark',
      'show_usul': false,
      'chosen_riwayat': ['hafs', 'warsh'],
      'warsh_last_page': 9,
      'surah_page_2': 12,
      'warsh_bookmarks|12': 'ورد',
      'word_marks|2:255:1': 'green',
    };
    final decoded = decodeReaderData(encodeReaderData(data));
    await writeReaderData(prefs, current: readReaderData(prefs), next: decoded);
    expect(readReaderData(prefs), data);
    expect(prefs.getInt('last_page'), isNull);
    expect(prefs.getString('cloud_email'), 'x');
  });

  test('القيم غير الصالحة تُهمل، والمحتوى غير المفهوم يُرفض', () {
    expect(
      decodeReaderData(
        '{"version":1,"data":{"last_page":999,"theme_mode":"x",'
        '"bookmarks|700":"","riwaya":"warsh"}}',
      ),
      {'riwaya': 'warsh'},
    );
    for (final bad in ['', '[]', '{"version":2,"data":{}}']) {
      expect(() => decodeReaderData(bad), throwsFormatException);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/bookmarks.dart';
import 'package:quran_qiraat/data/cloud_sync.dart';
import 'package:quran_qiraat/data/reader_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late FakeAuth auth;
  late FakeDrive drive;
  late CloudSync cloud;
  var restored = 0;

  Future<void> device(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
    cloud = CloudSync(
      prefs: prefs,
      auth: auth,
      drive: drive.file,
      onRestored: () => restored++,
    );
  }

  setUp(() {
    auth = FakeAuth();
    drive = FakeDrive();
    restored = 0;
  });

  test('يحفظ من جهاز ويستعيد على جهاز جديد، والعربية سليمة', () async {
    await device({
      'last_page': 300,
      'last_read_at': 5,
      'chosen_riwayat': ['hafs', 'warsh'],
      'bookmarks': '{"12":"ورد اليوم"}',
    });
    final before = readReaderData(prefs);
    await cloud.signIn();
    expect(cloud.error, isNull);
    expect(cloud.account!.email, 'reader@example.com');
    expect(restored, 0);
    // بيانات الحساب نفسه لا تُرفع.
    expect(drive.content, isNot(contains('reader@example.com')));

    await device({});
    await cloud.signIn();
    expect(readReaderData(prefs), before);
    expect(Bookmarks(prefs).on(12)!.name, 'ورد اليوم');
    expect(restored, 1);
    expect(drive.writes, 1, reason: 'الاستعادة لا تعيد الرفع');
  });

  test('حذف علامة يصل إلى الحساب، وحذف ملف الحساب لا يمحو الجهاز', () async {
    await device({'bookmarks': '{"12":"","13":""}'});
    await cloud.signIn();
    await Bookmarks(prefs).remove(12);
    await cloud.sync();
    expect(drive.data.keys, ['bookmarks|13']);

    drive.content = null;
    await cloud.sync();
    expect(Bookmarks(prefs).count, 1);
    expect(drive.data.keys, ['bookmarks|13']);
  });

  test('رمز منتهٍ يُستبدل دون تدخل القارئ', () async {
    await device({'last_page': 4});
    drive.expired = auth.current;
    await cloud.signIn();
    expect(cloud.error, isNull);
    expect(drive.data['last_page'], 4);
  });

  test('انقطاع الشبكة وسحب الإذن: تبقى البيانات ويظهر السبب', () async {
    await device({'last_page': 4});
    drive.offline = true;
    await cloud.signIn();
    expect(cloud.error, CloudError.network);
    expect(cloud.account, isNotNull);
    drive.offline = false;
    auth.granted = false;
    await cloud.sync();
    expect(cloud.error, CloudError.permission);
    expect(prefs.getInt('last_page'), 4);
    auth.granted = true;
    await cloud.sync();
    expect(cloud.error, isNull);
    expect(drive.data['last_page'], 4);
  });

  test('بيانات حساب غير مفهومة لا يُكتب فوقها', () async {
    await device({'last_page': 4});
    drive.content = '{"version":9}';
    await cloud.signIn();
    expect(cloud.error, CloudError.unreadable);
    expect(drive.content, '{"version":9}');
  });

  test('إغلاق نافذة الدخول ليس خطأ', () async {
    await device({});
    auth.next = null;
    await cloud.signIn();
    expect(cloud.account, isNull);
    expect(cloud.error, isNull);
    expect(cloud.busy, isFalse);
  });

  test('الخروج يحفظ آخر التغييرات ويُبقي البيانات على الجهاز', () async {
    await device({'last_page': 4});
    await cloud.signIn();
    await prefs.setInt('last_page', 8);
    await cloud.signOut();
    expect(drive.data['last_page'], 8);
    expect(cloud.account, isNull);
    expect(prefs.getInt('last_page'), 8);
  });
}

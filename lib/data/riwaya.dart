import 'dart:ui' show Color;

/// الروايات الست المدققة من مجمع الملك فهد.
enum RiwayaId { hafs, shouba, warsh, qaloon, doori, soosi }

class RiwayaInfo {
  const RiwayaInfo({
    required this.id,
    required this.name,
    required this.fullName,
    required this.color,
    required this.approxMb,
    this.dataFile,
    this.fontFile,
    this.khilafAsset,
  });

  final RiwayaId id;

  /// الاسم القصير كما يظهر في الترويسة.
  final String name;

  /// الاسم مع القارئ، كما يظهر في قوائم الاختيار.
  final String fullName;
  final Color color;

  /// حجم التنزيل التقريبي بالميجابايت.
  final double approxMb;

  /// مسار ملف النص وملف الخط في مستودع بيانات المجمع. حفص لا تحتاجهما
  /// لأنها تُعرض بخطوط الصفحات.
  final String? dataFile;
  final String? fontFile;

  /// للروايات المعروضة على صفحات حفص: ملف مواضع الخلاف مع حفص.
  final String? khilafAsset;

  /// تُعرض على صفحات حفص بخطوط الصفحات: حفص، وشعبة مع تلوين مواضع الخلاف.
  bool get usesPageFonts => id == RiwayaId.hafs || khilafAsset != null;
}

/// بيانات المجمع (النص بالرسم العثماني، ورقم الصفحة والسطر لكل آية، والخط) من
/// نسخة مفتوحة على GitHub لملفات https://qurancomplex.gov.sa/techquran/dev/
/// مثبّتة على إصدار محدد حتى لا تتغير البيانات دون علمنا.
const kfgqpcDataBaseUrl =
    'https://raw.githubusercontent.com/thetruetruth/quran-data-kfgqpc/281dbbe8eed1370daa5a023b6cd81655cbfd6473';

const riwayat = <RiwayaInfo>[
  RiwayaInfo(
    id: RiwayaId.hafs,
    name: 'حفص',
    fullName: 'حفص عن عاصم',
    color: Color(0xFF0E5E5B),
    approxMb: 198,
  ),
  RiwayaInfo(
    id: RiwayaId.shouba,
    name: 'شعبة',
    fullName: 'شعبة عن عاصم',
    color: Color(0xFF4C6B2F),
    approxMb: 198,
    // شعبة وحفص كلاهما عن عاصم بالعدّ الكوفي ورسم واحد، فتُعرض شعبة على
    // صفحات حفص نفسها وتُلوَّن الكلمات التي تخالف فيها حفصًا.
    khilafAsset: 'assets/data/khilaf_shouba.json',
  ),
  RiwayaInfo(
    id: RiwayaId.warsh,
    name: 'ورش',
    fullName: 'ورش عن نافع',
    color: Color(0xFF9A4A1C),
    approxMb: 2.9,
    dataFile: 'warsh/data/warshData_v10.json',
    fontFile: 'warsh/font/warsh.10.ttf',
  ),
  RiwayaInfo(
    id: RiwayaId.qaloon,
    name: 'قالون',
    fullName: 'قالون عن نافع',
    color: Color(0xFF7A3E6B),
    approxMb: 2.9,
    dataFile: 'qaloon/data/QaloonData_v10.json',
    fontFile: 'qaloon/font/qaloon.10.ttf',
  ),
  RiwayaInfo(
    id: RiwayaId.doori,
    name: 'الدوري',
    fullName: 'الدوري عن أبي عمرو',
    color: Color(0xFF2B5FA8),
    approxMb: 2.9,
    dataFile: 'doori/data/DooriData_v09.json',
    fontFile: 'doori/font/doori.9.ttf',
  ),
  RiwayaInfo(
    id: RiwayaId.soosi,
    name: 'السوسي',
    fullName: 'السوسي عن أبي عمرو',
    color: Color(0xFF6B5A1E),
    approxMb: 2.9,
    dataFile: 'soosi/data/SoosiData09.json',
    fontFile: 'soosi/font/soosi.9.ttf',
  ),
];

RiwayaInfo riwayaInfo(RiwayaId id) => riwayat.firstWhere((r) => r.id == id);

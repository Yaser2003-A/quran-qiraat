import 'dart:ui' show Color;

/// الروايات الست المدققة من مجمع الملك فهد.
enum RiwayaId { hafs, shouba, warsh, qaloon, doori, soosi }

class RiwayaInfo {
  const RiwayaInfo({
    required this.id,
    required this.name,
    required this.fullName,
    required this.color,
    required this.fontFamily,
  });

  final RiwayaId id;

  /// الاسم القصير كما يظهر في الترويسة.
  final String name;

  /// الاسم مع القارئ، كما يظهر في قوائم الاختيار.
  final String fullName;
  final Color color;

  /// خط المجمع النصي للرواية، لكتابة كلمتها في بطاقة الخلاف.
  final String fontFamily;
}

/// كل الروايات تُعرض على صفحات حفص بخطوط الصفحات (نحو ١٩٨ ميجابايت تُنزَّل
/// مرة واحدة)، وتُلوَّن الكلمات التي تخالف فيها الرواية المختارة حفصًا.
const pageFontsApproxMb = 198;

const riwayat = <RiwayaInfo>[
  RiwayaInfo(
    id: RiwayaId.hafs,
    name: 'حفص',
    fullName: 'حفص عن عاصم',
    color: Color(0xFF0E5E5B),
    fontFamily: 'KFGQPCHafs',
  ),
  RiwayaInfo(
    id: RiwayaId.shouba,
    name: 'شعبة',
    fullName: 'شعبة عن عاصم',
    color: Color(0xFF4C6B2F),
    fontFamily: 'KFGQPCShouba',
  ),
  RiwayaInfo(
    id: RiwayaId.warsh,
    name: 'ورش',
    fullName: 'ورش عن نافع',
    color: Color(0xFF9A4A1C),
    fontFamily: 'KFGQPCWarsh',
  ),
  RiwayaInfo(
    id: RiwayaId.qaloon,
    name: 'قالون',
    fullName: 'قالون عن نافع',
    color: Color(0xFF7A3E6B),
    fontFamily: 'KFGQPCQaloon',
  ),
  RiwayaInfo(
    id: RiwayaId.doori,
    name: 'الدوري',
    fullName: 'الدوري عن أبي عمرو',
    color: Color(0xFF2B5FA8),
    fontFamily: 'KFGQPCDoori',
  ),
  RiwayaInfo(
    id: RiwayaId.soosi,
    name: 'السوسي',
    fullName: 'السوسي عن أبي عمرو',
    color: Color(0xFF6B5A1E),
    fontFamily: 'KFGQPCSoosi',
  ),
];

RiwayaInfo riwayaInfo(RiwayaId id) => riwayat.firstWhere((r) => r.id == id);

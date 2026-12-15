# القراءات العشر

تطبيق Flutter لأندرويد وiOS لقراءة القرآن الكريم بالروايات المختلفة، بصفحات مطابقة لمصحف المدينة، مع تمييز مواضع الخلاف بين الروايات.

## ما في هذه النسخة

- **صفحة المصحف** برواية حفص، مرسومة بخطوط صفحات مجمع الملك فهد (QCF V2، طبعة ١٤٢١هـ): خط مستقل لكل صفحة، و١٥ سطرًا مطابقة للمطبوع.
- **الفهرس**: السور مع بطاقة «متابعة القراءة»، وآخر صفحة وصل إليها القارئ في كل سورة.
- **الإعدادات**: المظهر الفاتح والليلي وحسب الجهاز.
- اختيار الرواية: حفص متاحة، والروايات الخمس الأخرى (شعبة، ورش، قالون، الدوري، السوسي) قيد التجهيز.

## التشغيل

```bash
flutter pub get
flutter run
flutter test
```

## مصادر البيانات

| ما هو | المصدر | ملاحظات |
|---|---|---|
| تقسيم الصفحات والأسطر (طبعة ١٤٢١هـ) | [QUL – Tarteel](https://qul.tarteel.ai) عبر [quranic-universal-library-mushaf-layouts](https://github.com/blueheron786/quranic-universal-library-mushaf-layouts) | `qpc-v2-15-lines.db` |
| رموز الكلمات في خطوط الصفحات | [zonetecde/mushaf-layout](https://github.com/zonetecde/mushaf-layout) (مأخوذة من quran.com) | صُحّح موضعان ناقصان في سورة الأنفال ٨:٦ والرعد ١٣:٣٧ |
| خطوط الصفحات QCF V2 | مجمع الملك فهد، عبر [quran.com-frontend-next](https://github.com/quran/quran.com-frontend-next/tree/production/public/fonts/quran/hafs/v2/ttf) | رواية حفص: تُنزَّل كلها (قرابة ١٩٨ م.ب) عند اختيار حفص وتُحفظ على الجهاز |
| خط KFGQPC Uthmanic Hafs | مجمع الملك فهد | للبسملة وأسماء السور |
| نص شعبة وورش وقالون والدوري والسوسي وخطوطها، مع صفحة كل آية وسطري بدايتها ونهايتها | مجمع الملك فهد ([qurancomplex.gov.sa/techquran/dev](https://qurancomplex.gov.sa/techquran/dev/)) عبر [thetruetruth/quran-data-kfgqpc](https://github.com/thetruetruth/quran-data-kfgqpc) | تُنزَّل كل رواية وحدها (قرابة ٣ م.ب). مواضع انتقال الآية الطويلة بين الأسطر مستنتجة بموازنة أعراض الأسطر (`lib/data/text_layout.dart`) |
| خط Almarai | [Google Fonts](https://fonts.google.com/specimen/Almarai) | رخصة OFL، في `assets/fonts/OFL-Almarai.txt` |

> قبل النشر في المتاجر: مراجعة شروط استخدام خطوط مجمع الملك فهد، واستضافة خطوط الصفحات على مصدر خاص بالتطبيق بدل quran.com.

## بنية الكود

```
lib/
  data/   بيانات المصحف، تحميل خطوط الصفحات، حفظ موضع القراءة، الإعدادات
  ui/     صفحة المصحف، الفهرس، الإعدادات، اختيار الرواية
  theme.dart  ألوان التطبيق وقواعد الأزرار
```

# القراءات العشر

تطبيق Flutter لأندرويد وiOS لقراءة القرآن الكريم بالروايات المختلفة، بصفحات مطابقة لمصحف المدينة، مع تمييز مواضع الخلاف بين الروايات.

## ما في هذه النسخة

- **صفحة المصحف** برواية حفص، مرسومة بخطوط صفحات مجمع الملك فهد (QCF V2، طبعة ١٤٢١هـ): خط مستقل لكل صفحة، و١٥ سطرًا مطابقة للمطبوع.
- **الفهرس**: السور مع بطاقة «متابعة القراءة»، وآخر صفحة وصل إليها القارئ في كل سورة.
- **العلامات المرجعية**: أيقونة أسفل كل صفحة تضع عليها علامة باسم اختياري، وقائمة العلامات في الفهرس.
- **البحث** من الفهرس عن سورة أو كلمة أو عبارة في القرآن كله: يتجاهل التشكيل واختلاف الرسم، ويعرض الآية مع اسم السورة، ولمسها يفتح صفحتها والكلمة مظللة.
- **الإعدادات**: المظهر الفاتح والليلي وحسب الجهاز.
- الروايات الست (حفص، شعبة، ورش، قالون، الدوري، السوسي) على صفحات حفص، مع تلوين مواضع خلاف الرواية المختارة: الفرش بالأحمر، والأصول بالأزرق (يمكن إخفاؤها من الإعدادات). لمس الكلمة يفتح بطاقة فيها وجه الخلاف وقراءة الروايات الست.
- **تعليم الكلمات**: الضغط المطوّل على كلمة يعلّمها بخلفية ملوّنة تُحفظ على الجهاز.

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
| رموز الكلمات في خطوط الصفحات | [zonetecde/mushaf-layout](https://github.com/zonetecde/mushaf-layout) (مأخوذة من quran.com) | صُحّحت مواضع في البقرة ٢:١٨١ (وكان رقم الآية ناقصًا) والأنفال ٨:٦ والرعد ١٣:٣٧ والصافات ٣٧:١٣٠ |
| خطوط الصفحات QCF V2 | مجمع الملك فهد، عبر [quran.com-frontend-next](https://github.com/quran/quran.com-frontend-next/tree/production/public/fonts/quran/hafs/v2/ttf) | رواية حفص: تُنزَّل كلها (قرابة ١٩٨ م.ب) عند اختيار حفص وتُحفظ على الجهاز |
| خط أسماء السور (sura_names) | مجمع الملك فهد، عبر [quran.com-frontend-next](https://github.com/quran/quran.com-frontend-next) | لاسم السورة في شريطها (`assets/fonts/SurahNames.ttf`) |
| خط KFGQPC Uthmanic Hafs | مجمع الملك فهد | للبسملة وأسماء السور |
| نص شعبة وورش وقالون والدوري والسوسي وخطوطها | مجمع الملك فهد ([qurancomplex.gov.sa/techquran/dev](https://qurancomplex.gov.sa/techquran/dev/)) عبر [thetruetruth/quran-data-kfgqpc](https://github.com/thetruetruth/quran-data-kfgqpc) | يُقارن نص كل رواية بحفص كلمةً كلمة، ويوصف الفرق بقواعد (`tool/khilaf_usul.py`). الخطوط في `assets/fonts` لكتابة الكلمة في بطاقة الخلاف |
| نص الآيات للبحث (`assets/data/ayat.json`) | نص حفص العثماني والإملائي لمجمع الملك فهد، من المستودع نفسه | يبنيه `tool/build_ayat.py <kfgqpc>` |
| مصفوفة القراءات (الفرش) | [Quran Foundation API](https://api-docs.quran.foundation) (`qiraat.read`) | للمراجعة فقط: شروطهم لا تسمح بتضمين بياناتهم في التطبيق إلا عبر Content Sync. `tool/fetch_qiraat.py` ثم `tool/build_khilaf_all.py <kfgqpc> <qf>` لمقارنة النتائج |
| خط Almarai | [Google Fonts](https://fonts.google.com/specimen/Almarai) | رخصة OFL، في `assets/fonts/OFL-Almarai.txt` |

> قبل النشر في المتاجر: مراجعة شروط استخدام خطوط مجمع الملك فهد، واستضافة خطوط الصفحات على مصدر خاص بالتطبيق بدل quran.com.

## بنية الكود

```
lib/
  data/   بيانات المصحف، تحميل خطوط الصفحات، حفظ موضع القراءة، الإعدادات
  ui/     صفحة المصحف، الفهرس، الإعدادات، اختيار الرواية
  theme.dart  ألوان التطبيق وقواعد الأزرار
```

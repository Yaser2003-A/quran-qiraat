"""يبني ملف مواضع الخلاف بين حفص ورواية أخرى من رواية عاصم (شعبة).

المدخلات: ملفات JSON للمجمع (https://qurancomplex.gov.sa/techquran/dev/)
من نسخة thetruetruth/quran-data-kfgqpc، وملف صفحات حفص في التطبيق.

الاستخدام:
  python3 tool/build_khilaf.py <مجلد quran-data-kfgqpc> shouba/data/ShoubaData08.json assets/data/khilaf_shouba.json
"""
import difflib
import json
import re
import sys

root, other_path, out_path = sys.argv[1:4]
hafs = json.load(open(f'{root}/hafs/data/hafsData_v18.json', encoding='utf-8'))
other = json.load(open(f'{root}/{other_path}', encoding='utf-8'))
assert len(hafs) == len(other) == 6236, 'الروايتان يجب أن تتفقا في عدّ الآي'

# عدد كلمات كل آية في صفحات حفص (QCF V2)، لمطابقة رقم الكلمة.
pages = json.load(open('assets/data/hafs_pages.json', encoding='utf-8'))
v2_count = {}
for p in pages:
    for l in p:
        if l['t'] == 'l':
            for loc, _ in l['w']:
                s, a, w = map(int, loc.split(':'))
                v2_count[(s, a)] = max(v2_count.get((s, a), 0), w)

# علامات الوقف وحرف التطويل لا تُعد خلافًا في القراءة.
NOISE = re.compile('[ـۖ-ۛ]')


def words(text):
    # رقم الآية ملتصق بآخر كلمة بمسافة غير منقسمة: يُحذف.
    text = re.sub(' [٠-٩]+', '', text.strip())
    return [w for w in text.split(' ') if w]


out = {}
for h, o in zip(hafs, other):
    s, a = h['sora'], h['aya_no']
    assert (o['sura_no'], o['aya_no']) == (s, a)
    hw, ow = words(h['aya_text']), words(o['aya_text'])
    n = v2_count[(s, a)]
    norm_h = [NOISE.sub('', w) for w in hw]
    norm_o = [NOISE.sub('', w) for w in ow]
    sm = difflib.SequenceMatcher(a=norm_h, b=norm_o, autojunk=False)
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            continue
        # كلمات حفص المختلفة، مع ما يقابلها في الرواية الأخرى.
        theirs = ' '.join(ow[j1:j2])
        for i in range(i1, max(i2, i1 + 1)):
            # تقسيم الكلمات في بيانات المجمع قد يختلف بكلمة عن صفحات حفص في
            # سبع آيات، فيُحصر الرقم في عدد كلمات الآية هناك.
            w = min(i, n - 1) + 1
            out[f'{s}:{a}:{w}'] = {'h': ' '.join(hw[i1:i2]), 'r': theirs}

json.dump(out, open(out_path, 'w', encoding='utf-8'), ensure_ascii=False,
          separators=(',', ':'), sort_keys=False)
print(len(out), 'موضعًا')

"""يبني assets/data/ayat.json: نص الآيات للبحث، من نص حفص لمجمع الملك فهد.

لكل آية نصّان بعدد الكلمات نفسه، والكلمات مرقّمة كما في صفحات المصحف:
  - الرسم العثماني، للعرض في النتائج.
  - الإملائي (aya_text_emlaey)، للبحث. ما كُتب في المصحف كلمة واحدة وفي الإملائي
    كلمتين («يا أيها») تفصل بينهما «_».
وفي ثلاث آيات يُضاف رقم كل كلمة في الصفحة، لأن كلمات الصفحة لا تطابق النص.

الاستخدام:
  python3 tool/build_ayat.py <مجلد quran-data-kfgqpc>
"""
import difflib
import functools
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'data')
MARKS = re.compile('[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]')

# كلمة في النص كُتبت في خط الصفحة كلمتين: «لو ما»، «ما لي»، «وما لي».
SPLIT = {(15, 7): 1, (27, 20): 4, (36, 22): 1}


def page_words(s, n, count):
    """رقم أول كلمة في الصفحة لكل كلمة من النص، ورقم آخر كلمة."""
    at = SPLIT.get((s, n), count)
    return [i + (i > at) for i in range(1, count + 1)], count + (at < count)


def skel(w):
    """هيكل الكلمة دون تشكيل ولا همزات ولا ألفات، للمقارنة بين الرسمين."""
    w = MARKS.sub('', w.replace('\u06e8', 'ن').replace('\u06e7', 'ي'))
    w = re.sub('[ٱأإآءؤئا]', '', w)
    return w.replace('ى', 'ي').replace('ة', 'ه')


def cost(u, e):
    return 1 - difflib.SequenceMatcher(None, skel(u), skel(e)).ratio()


def align(us, es):
    """يوزّع كلمات الإملائي على كلمات المصحف بالترتيب بأقل فرق."""
    if len(us) == len(es):
        return es

    @functools.lru_cache(None)
    def best(i, j):
        if i == len(us):
            return (0, ()) if j == len(es) else (1e9, ())
        out = (1e9, ())
        for n in range(0, 4):
            if j + n > len(es):
                break
            c = cost(us[i], ''.join(es[j:j + n])) + (0.1 * abs(n - 1))
            rest = best(i + 1, j + n)
            if c + rest[0] < out[0]:
                out = (c + rest[0], ('_'.join(es[j:j + n]) or '-',) + rest[1])
        return out

    return list(best(0, 0)[1])


def main():
    data = json.load(open(f'{sys.argv[1]}/hafs/data/hafsData_v18.json', encoding='utf-8'))
    pages = json.load(open(f'{ROOT}/hafs_pages.json', encoding='utf-8'))
    counts = {}
    for page in pages:
        for line in page:
            for loc, _ in line.get('w', []):
                s, a, w = map(int, loc.split(':'))
                counts[s, a] = max(counts.get((s, a), 0), w)

    out = [[] for _ in range(114)]
    for a in data:
        s, n = a['sora'], a['aya_no']
        # علامة الحزب ليست كلمة، ورقم الآية يكتبه التطبيق.
        text = re.sub('[\u0660-\u0669\u06dd]', '', a['aya_text']).replace('\u06de', ' ')
        us = text.split()
        es = align(us, a['aya_text_emlaey'].split())
        # «يا» النداء موصولة في الملف، والناس تكتبها مفصولة.
        es = [re.sub('^(و?يا)(?=.)', r'\1_', e) if re.match('(وَ)?يَٰ', u) else e
              for u, e in zip(us, es)]
        assert len(us) == len(es), (s, n, us, es)
        numbers, last = page_words(s, n, len(us))
        assert last == counts[s, n], (s, n, last, counts[s, n])
        assert len(out[s - 1]) == n - 1, (s, n)
        aya = [' '.join(us), ' '.join(es)]
        if numbers != list(range(1, len(us) + 1)):
            aya.append(numbers)
        out[s - 1].append(aya)
        if '-v' in sys.argv:
            for u, e in zip(us, es):
                if '_' in e or e == '-' or cost(u, e) > 0.4:
                    print(s, n, u, e)
    with open(f'{ROOT}/ayat.json', 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))


main()

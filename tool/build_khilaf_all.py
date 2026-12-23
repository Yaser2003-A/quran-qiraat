"""يبني assets/data/khilaf.json: مواضع الخلاف بين حفص والروايات الخمس، لكل كلمة من صفحات حفص.

المصادر:
  - نصوص مجمع الملك فهد لكل رواية (thetruetruth/quran-data-kfgqpc): تُقارن بحفص كلمةً كلمة،
    ويوصف الفرق بقواعد (khilaf_usul.py).
  - مصفوفة القراءات من Quran Foundation (qiraat/matrix/by_chapter): مدققة للفرش،
    فتحدد أي المواضع فرش، وتضيف ما فات المقارنة.

الاستخدام:
  python3 tool/build_khilaf_all.py <مجلد quran-data-kfgqpc> <مجلد ملفات qiraat chNNN.json>
"""
import collections
import difflib
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from khilaf_reason import OVERRIDES as SHOUBA_OVERRIDES  # noqa: E402
from khilaf_usul import word_reason  # noqa: E402

root = sys.argv[1]
# مجلد Quran Foundation اختياري: شروطهم لا تسمح بتضمين بياناتهم في التطبيق، فيُستعمل
# للمقارنة والمراجعة فقط، ويُبنى الملف المضمَّن في التطبيق دونه.
qf_dir = sys.argv[2] if len(sys.argv) > 2 else None
FILES = {
    'shouba': 'shouba/data/ShoubaData08.json',
    'warsh': 'warsh/data/warshData_v10.json',
    'qaloon': 'qaloon/data/QaloonData_v10.json',
    'doori': 'doori/data/DooriData_v09.json',
    'soosi': 'soosi/data/SoosiData09.json',
}
# رقم الراوي في Quran Foundation، ورقم القارئ.
QF = {'hafs': (1, 5), 'shouba': (2, 5), 'warsh': (4, 7), 'qaloon': (3, 7), 'doori': (7, 9), 'soosi': (8, 9)}
MARKS = re.compile('[ؐ-ًؚ-ٰٟۖ-ۭـ]')


def words(t):
    t = re.sub(' [٠-٩]+', '', t.strip()).replace('۞', ' ')
    return [w for w in t.split() if w]


def skel(w):
    w = MARKS.sub('', w)
    w = re.sub('[ٱأإآءؤئ]', 'ا', w).replace('ى', 'ي').replace('ے', 'ي').replace('ة', 'ه')
    return w.replace('ا', '')


def by_surah(data):
    out = collections.defaultdict(list)
    for a in data:
        s = a.get('sura_no') or a.get('sora')
        for i, w in enumerate(words(a['aya_text'])):
            out[s].append((a['aya_no'], i + 1, w))
    return out


hafs = by_surah(json.load(open(f'{root}/hafs/data/hafsData_v18.json', encoding='utf-8')))

# مواضع الفرش من Quran Foundation: لكل رواية، الكلمات التي تخالف فيها حفصًا.
# أرقام الكلمات في بياناتهم تخطئ أحيانًا، فنبحث عن نص القراءة نفسه في الآية،
# ونفضّل الموضع الأقرب إلى الرقم المذكور.
verse_words = collections.defaultdict(list)
for s, ws in hafs.items():
    for a, w, t in ws:
        verse_words[(s, a)].append((w, skel(t)))


def locate(s, a, text, near):
    parts = [skel(x) for x in re.split('[ \u00a0]+', re.sub('…|\\.\\.\\.', ' … ', text)) if x and x != '…']
    vw = verse_words[(s, a)]
    hits = []
    for p in parts:
        cands = [w for w, sk in vw if sk == p or (len(p) > 2 and sk.endswith(p))]
        if cands:
            hits.append(min(cands, key=lambda w: abs(w - near)))
    return hits


qf_farsh = collections.defaultdict(dict)
for f in sorted(glob.glob(f'{qf_dir}/ch*.json')) if qf_dir else []:
    for j in json.load(open(f, encoding='utf-8'))['junctures']:
        def pick(t, r):
            own = [x for x in j['readings'] if t in x['matrix']['transmitters']]
            return own or [x for x in j['readings'] if r in x['matrix']['readers']]
        h = pick(*QF['hafs'])
        if not h:
            continue
        s, a = map(int, j['verse_key'].split(':')[:2])
        near = j.get('start_word_position') or j.get('word_position') or 1
        for rid, tr in QF.items():
            if rid == 'hafs':
                continue
            o = pick(*tr)
            if not o or {x['id'] for x in o} == {x['id'] for x in h}:
                continue
            ht, ot = h[0]['text'], o[0]['text_uthmani'] or o[0]['text']
            hp = [x for x in re.split('[ \u00a0…]+', ht) if x and x != '...']
            op = [x for x in re.split('[ \u00a0…]+', ot) if x and x != '...']
            if len(hp) == len(op):
                diff = [x for x, y in zip(hp, op) if skel(x) != skel(y) or x != y]
                hp = [x for x, y in zip(hp, op) if x != y] or hp
            for w in locate(s, a, ' '.join(hp), near):
                qf_farsh[rid][f'{s}:{a}:{w}'] = ot

out = {}
stats = {}
for rid, path in FILES.items():
    other = by_surah(json.load(open(f'{root}/{path}', encoding='utf-8')))
    found = {}
    for s in range(1, 115):
        H, O = hafs[s], other[s]
        sm = difflib.SequenceMatcher(a=[skel(w) for *_, w in H], b=[skel(w) for *_, w in O], autojunk=False)
        pairs = []
        for tag, i1, i2, j1, j2 in sm.get_opcodes():
            if tag == 'equal' or (tag == 'replace' and i2 - i1 == j2 - j1):
                pairs += [(H[i1 + k], O[j1 + k][2]) for k in range(i2 - i1)]
            else:
                joined = ' '.join(w for *_, w in O[j1:j2])
                pairs += [(H[k], joined) for k in range(i1, i2)]
        for k, ((a, w, hw), ow) in enumerate(pairs):
            if not ow:
                continue  # البسملة ليست آية عند غير الكوفي
            prev = (pairs[k - 1][0][2], pairs[k - 1][1]) if k else None
            nxt = (pairs[k + 1][0][2], pairs[k + 1][1]) if k + 1 < len(pairs) else None
            res = word_reason(hw, ow, rid, prev, nxt)
            if res is None:
                continue
            loc = f'{s}:{a}:{w}'
            why, kind = res
            if why == '?':
                why = ''
            if rid == 'shouba' and loc in SHOUBA_OVERRIDES:
                why, kind = SHOUBA_OVERRIDES[loc], 'فرش'
            if loc in qf_farsh[rid]:
                kind = 'فرش'
            found[loc] = (hw, ow, why, kind)
    added = 0
    for loc, text in qf_farsh[rid].items():
        if loc not in found:
            s, a, w = map(int, loc.split(':'))
            hw = next((x for aa, ww, x in hafs[s] if aa == a and ww == w), None)
            if hw:
                found[loc] = (hw, text, '', 'فرش')
                added += 1
    agree = sum(1 for loc in qf_farsh[rid] if loc in found)
    stats[rid] = dict(total=len(found), farsh=sum(v[3] == 'فرش' for v in found.values()),
                      usul=sum(v[3] == 'أصول' for v in found.values()), qf=len(qf_farsh[rid]),
                      qf_added=added, no_reason=sum(not v[2] for v in found.values()))
    for loc, (hw, ow, why, kind) in found.items():
        e = out.setdefault(loc, {'h': hw, 'v': {}})
        e['v'][rid] = [ow, why, 'f' if kind == 'فرش' else 'u']

# «وما لي» في يس ٢٢ يقرؤها الستة بفتح الياء، والفرق في فصل الكتابة وحده.
out.pop('36:22:1', None)
# كلمة النص مكتوبة في الصفحة كلمتين («لو ما»، «ما لي»، «وما لي»)، فيتأخر رقم ما
# بعدها. وخلاف «ما لي» في الياء، فيقع على كلمتها الثانية.
SPLIT = {'15:7': 2, '27:20': 4, '36:22': 2}


def page_location(loc):
    aya, w = loc.rsplit(':', 1)
    return f'{aya}:{int(w) + 1}' if int(w) >= SPLIT.get(aya, 999) else loc


out = {page_location(k): v for k, v in out.items()}
key = lambda k: tuple(map(int, k.split(':')))
out = {k: out[k] for k in sorted(out, key=key)}
json.dump(out, open('assets/data/khilaf.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(json.dumps(stats, ensure_ascii=False, indent=1))
print('locations', len(out), 'bytes', os.path.getsize('assets/data/khilaf.json'))

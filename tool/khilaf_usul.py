"""يقارن كلمة حفص بكلمة رواية أخرى ويصف الخلاف (أصولًا وفرشًا) بقواعد على الضبط.

المدخل نصوص مجمع الملك فهد لكل رواية. الضبط المغربي (ورش وقالون) يختلف عن
المشرقي في أمور لا أثر لها في القراءة، فتُوحَّد أولًا (canon)، ثم يُوصف ما بقي.
"""
import re
import unicodedata

from khilaf_reason import NAMES, reason as farsh_reason

MAGHRIBI = {'warsh', 'qaloon'}
HAMZAS = set('ءأإؤئ')
SUKUN = 'ۡ'
SHADDA = 'ّ'
FATHA, DAMMA, KASRA = 'َ', 'ُ', 'ِ'
LOW_STOP = '۪'      # الإمالة أو التقليل في ضبط المجمع
LOW_MEEM = 'ۭ'      # التقليل عند أبي عمرو، أو ميم الإقلاب تحت الكسر
TASHIL = '۬'        # نقطة التسهيل
IMALA_SHOUBA = 'ٜ'
MADDA = 'ٓ'
KASRATAN = {'ٍ', 'ٖ'}
SMALL_WY = {'ۥ', 'ۦ'}
DROP = re.compile('[ۖ-ۜ۞ـ۟]')


def clusters(word):
    out = []
    for ch in word:
        if unicodedata.category(ch).startswith('M') or ch in 'ٰۥۦ':
            if out:
                out[-1][1].add(ch)
        else:
            out.append([ch, set()])
    return out


def _pre(w):
    w = re.sub('ـ([َُِ]?)[ٕٔ]', 'ء\\1', w)
    w = w.replace('ـۧ', 'ي').replace('ۧ', 'ي')
    w = DROP.sub('', w)
    w = w.replace('ْ', SUKUN).replace('ے', 'ي').replace('ى', 'ي')
    w = w.replace('ئ', 'ئ').replace('ؤ', 'ؤ').replace('أ', 'أ').replace('إ', 'إ')
    w = w.replace('ٰ', 'ا')
    # التنوين قبل ألف التنوين أو بعدها، وتنوين الإقلاب (فتحة مع ميم صغيرة).
    w = re.sub('([اي])([ًٗ]|َۢ)', '\\2\\1', w)
    w = w.replace('ٗ', 'ً')
    return w


def canon(h, r, rid):
    """يعيد عناقيد الكلمتين بعد توحيد ما لا أثر له في القراءة."""
    hc, rc = clusters(_pre(h)), clusters(_pre(r))
    for cl in (hc, rc):
        for c in cl:
            if LOW_MEEM in c[1] and (c[1] & (KASRATAN | {KASRA})):
                c[1].discard(LOW_MEEM)
                c[1].add('ۢ')
    # همزة الوصل: تُعرف من موضعها في كلمة حفص، وتُحذف علاماتها في الكلمتين.
    for i, c in enumerate(hc):
        if c[0] == 'ٱ':
            c[1] = set()
            if i < len(rc) and rc[i][0] in 'اٱ':
                rc[i][0], rc[i][1] = 'ٱ', set()
    for c in rc:
        if c[0] == 'ٱ':
            c[1] = set()
    if rid in MAGHRIBI:
        # لام مشددة في حفص بلا ضبط في المغربي (الذي، لله): رسم لا قراءة.
        for a, b in zip(hc, rc):
            if a[0] == b[0] == 'ل' and SHADDA in a[1] and not b[1]:
                a[1] = set()
        for cl in (hc, rc):
            for k, c in enumerate(cl):
                c[1].discard(SUKUN)
                if k == 0 or c[0] == 'ل':
                    c[1].discard(SHADDA)
    return hc, rc


def flat(cl):
    return ''.join(c + ''.join(sorted(m)) for c, m in cl)


def letters(cl):
    return ''.join(c for c, _ in cl)


def name(c):
    return NAMES.get(c, f'«{c}»')


def word_reason(h, r, rid, prev=None, nxt=None):
    """prev وnxt: أزواج (حفص، الرواية) للكلمة قبلها وبعدها، للخلاف بين كلمتين.

    يعيد (السبب، النوع) والنوع «أصول» أو «فرش»، أو None إن لم يبقَ فرق.
    """
    if ' ' in r:
        r = r.replace(' ', '')
    if not re.search('[\u064B-\u0650\u0656\u0657\u06E1]', h):
        return None  # الحروف المقطعة يضبطها المغربي بالحركات
    if rid in MAGHRIBI:
        h = re.sub('(^|[وفبل]َ?)ءَا', r'\1اا', h)
        r = re.sub('(^|[وفبل]َ?)(اٰ|ءَا)', r'\1اا', r)
    hc, rc = canon(h, r, rid)
    if flat(hc) == flat(rc):
        return None
    hl, rl = letters(hc), letters(rc)
    parts = []

    def first_shadda_added(pair):
        if not pair:
            return False
        a, b = canon(pair[0], pair[1], rid)
        return bool(b) and SHADDA in b[0][1] and SHADDA not in a[0][1]

    def first_hamza_dropped(pair):
        if not pair:
            return False
        a, b = canon(pair[0], pair[1], rid)
        return bool(a) and bool(b) and a[0][0] in 'ءأإ' and b[0][0] in 'اٱ'

    # إدغام بين كلمتين: يُشدَّد أول الكلمة الثانية.
    if rid not in MAGHRIBI and hl == rl and SHADDA in rc[0][1] and SHADDA not in hc[0][1] and prev:
        p = clusters(_pre(prev[0]))
        kind = 'الكبير' if (p and (p[-1][1] & {FATHA, DAMMA, KASRA})) else ''
        parts.append(f'بإدغام {name(p[-1][0] if p else "")} في {name(hc[0][0])}' + (' (الإدغام الكبير)' if kind else ''))
        hc[0][1].add(SHADDA)
        if flat(hc) == flat(rc):
            return parts[0], 'أصول'
    if rid not in MAGHRIBI and nxt and first_shadda_added(nxt) and hl[:-1] == rl[:-1] and len(hl) == len(rl):
        nh = clusters(_pre(nxt[0]))
        big = bool(hc[-1][1] & {FATHA, DAMMA, KASRA})
        return f'بإدغام {name(hc[-1][0])} في {name(nh[0][0] if nh else "")}' + (' (الإدغام الكبير)' if big else ''), 'أصول'

    if nxt and hl == rl and hc[-1][0] == 'م' and not (rc[-1][1] & {FATHA, DAMMA, KASRA}) \
            and (hc[-1][1] & {FATHA, DAMMA, KASRA}) and clusters(_pre(nxt[0]))[:1] and clusters(_pre(nxt[0]))[0][0] == 'ب':
        return 'بإخفاء الميم المتحركة عند الباء', 'أصول'

    # نقل حركة الهمزة إلى الساكن قبلها (ورش).
    if hc and rc and hc[0][0] in 'أإ' and rc[0][0] in 'اٱ' and hl[1:] == rl[1:]:
        return 'بنقل حركة الهمزة إلى الساكن قبلها', 'أصول'
    if rid == 'warsh' and nxt and first_hamza_dropped(nxt) and hl == rl:
        return 'بنقل حركة الهمزة إلى الساكن قبلها', 'أصول'
    m = re.fullmatch('(.*ٱل)([أإ])(.*)', hl)
    if m and rl == m.group(1) + 'ا' + m.group(3):
        return 'بنقل حركة الهمزة إلى لام التعريف', 'أصول'

    # إسقاط إحدى الهمزتين أو تسهيلها بين كلمتين.
    if hl and hl[-1] in HAMZAS and rl == hl[:-1] and nxt and clusters(_pre(nxt[0]))[:1] and clusters(_pre(nxt[0]))[0][0] in HAMZAS:
        return 'بإسقاط الهمزة الأولى من الهمزتين', 'أصول'

    # تسهيل الهمزة، مع الإدخال أو دونه.
    if any(TASHIL in c[1] for c in rc) and not any(TASHIL in c[1] for c in hc):
        h_n = sum(c in HAMZAS for c in hl)
        r_n = sum(c in HAMZAS for c in rl)
        idkhal = rl.count('ا') > hl.count('ا')
        if h_n > r_n or len(hl) == len(rl):
            return 'بتسهيل الهمزة' + (' مع الإدخال' if idkhal else ''), 'أصول'

    # الإبدال: همزة ساكنة تصير حرف مد، أو همزة تصير واوًا أو ياءً.
    if len(hl) == len(rl) and hl != rl:
        diffs = [i for i in range(len(hl)) if hl[i] != rl[i]]
        if all(hl[i] in HAMZAS and rl[i] in 'اويٱ' for i in diffs):
            if all(SUKUN in hc[i][1] or not (hc[i][1] - {MADDA}) for i in diffs):
                return 'بإبدال الهمزة الساكنة حرف مد', 'أصول'
            return 'بإبدال الهمزة ' + ('واوًا' if rl[diffs[0]] == 'و' else 'ياءً' if rl[diffs[0]] == 'ي' else 'ألفًا'), 'أصول'

    if hl == rl:
        n = len(hc)
        vowels = {FATHA, DAMMA, KASRA}
        # إدغام داخل الكلمة: يذهب سكون الحرف ويُشدَّد الذي بعده («اتخذتّم»).
        for i in range(1, n):
            if SHADDA in rc[i][1] and SHADDA not in hc[i][1] \
                    and not (rc[i - 1][1] & vowels) and not (hc[i - 1][1] & vowels):
                parts.append(f'بإدغام {name(hc[i - 1][0])} في {name(hc[i][0])}')
                rc[i - 1][1] = set(hc[i - 1][1])
                rc[i][1].discard(SHADDA)
        for i in range(n):
            (c, hm), (_, rm) = hc[i], rc[i]
            if hm == rm:
                continue
            if (LOW_STOP in rm and LOW_STOP not in hm) or (IMALA_SHOUBA in rm and IMALA_SHOUBA not in hm):
                parts.append('بالتقليل' if rid == 'warsh' else 'بالإمالة')
                rm.discard(LOW_STOP); rm.discard(IMALA_SHOUBA); rm |= hm & {FATHA}
            if LOW_MEEM in rm and LOW_MEEM not in hm:
                parts.append('بالتقليل')
                rm.discard(LOW_MEEM); rm |= hm & {FATHA}
            if TASHIL in rm and TASHIL not in hm:
                parts.append('بتسهيل الهمزة')
                rm.discard(TASHIL)
            # صلة ميم الجمع: ميم ساكنة تُضم وتوصل بواو.
            if c == 'م' and i == n - 1 and DAMMA in rm and 'ۥ' in rm and not (hm & {DAMMA, KASRA, FATHA}):
                parts.append('بصلة ميم الجمع')
                continue
            if i == n - 1 and '\u06E6' in rm and '\u06E6' not in hm and KASRA in hm:
                parts.append('بإثبات الياء الزائدة وصلًا')
                rm.discard('ۦ')
            if MADDA in hm and MADDA not in rm and not (c == 'ي' and FATHA in rm) and (
                    i >= n - 2 or (c == 'ا' and i <= 2 and i + 1 < n and hc[i + 1][0] in HAMZAS)):
                parts.append('بقصر المد المنفصل')
                rm.add(MADDA)
            if c == 'م' and i == n - 1 and DAMMA in hm and KASRA in rm and i > 0 and hc[i - 1][0] == 'ه':
                parts.append('بكسر ميم الجمع وصلًا')
                continue
            if c == 'ه' and (hm & {DAMMA, KASRA}) and not (rm & {DAMMA, KASRA, FATHA}) and i > 0 and hc[i - 1][0] in 'وفل':
                parts.append('بإسكان الهاء')
                continue
            if hm == rm:
                continue
            sub = farsh_reason(c + ''.join(sorted(hm)), c + ''.join(sorted(rm)))
            if sub:
                parts.append(sub)
            else:
                parts.append(None)
        seen = []
        for p in parts:
            if p not in seen:
                seen.append(p)
        if any(p and p.startswith('بإدغام') for p in seen):
            seen = [p for p in seen if not (p and p.startswith('بتشديد'))]
        if None in seen:
            # جزء لم يُعرف وصفه: نحاول على الكلمة كلها.
            full = farsh_reason(flat(hc), flat(rc))
            seen = [p for p in seen if p] + ([full] if full and full not in seen else [])
            if not seen:
                return '?', 'فرش'
        usul = all(p.startswith(('بكسر ميم الجمع', 'بفتح ياء الإضافة', 'بإسكان ياء الإضافة', 'بالإمالة', 'بالتقليل', 'بتسهيل', 'بصلة', 'بقصر', 'بإثبات الياء الزائدة', 'بإسكان الهاء', 'بإدغام')) for p in seen)
        return '، و'.join(seen), 'أصول' if usul else 'فرش'

    full = farsh_reason(flat(hc), flat(rc))
    return (full or '?'), 'فرش'

"""يصف سبب الخلاف بين كلمة حفص وكلمة الرواية الأخرى، بقواعد على الحروف والحركات.

الوصف يُستنتج من الفرق في الضبط، فيحتاج مراجعة من مختص قبل النشر.
"""
import re
import unicodedata

NAMES = {
    'ا': 'الألف', 'ب': 'الباء', 'ت': 'التاء', 'ث': 'الثاء', 'ج': 'الجيم',
    'ح': 'الحاء', 'خ': 'الخاء', 'د': 'الدال', 'ذ': 'الذال', 'ر': 'الراء',
    'ز': 'الزاي', 'س': 'السين', 'ش': 'الشين', 'ص': 'الصاد', 'ض': 'الضاد',
    'ط': 'الطاء', 'ظ': 'الظاء', 'ع': 'العين', 'غ': 'الغين', 'ف': 'الفاء',
    'ق': 'القاف', 'ك': 'الكاف', 'ل': 'اللام', 'م': 'الميم', 'ن': 'النون',
    'ه': 'الهاء', 'و': 'الواو', 'ي': 'الياء', 'ى': 'الألف', 'ة': 'التاء',
    'ء': 'الهمزة', 'أ': 'الهمزة', 'إ': 'الهمزة', 'ؤ': 'الهمزة', 'ئ': 'الهمزة',
    'ٱ': 'الألف', 'آ': 'الهمزة',
}
HAMZA_LETTERS = set('ءأإؤئآ')
FATHA, DAMMA, KASRA = 'َ', 'ُ', 'ِ'
TANWEEN = {'ً': 'fath', 'ٗ': 'fath', 'ٌ': 'damm', 'ٞ': 'damm',
           'ٍ': 'kasr', 'ٖ': 'kasr'}
SUKUN = {'ۡ', 'ْ'}
SHADDA = 'ّ'
IMALA = 'ٜ'
IGNORE = re.compile('[ـۖ-ۛ]')
VOWEL_NAME = {FATHA: 'فتح', DAMMA: 'ضم', KASRA: 'كسر'}
TANWEEN_NAME = {'fath': 'النصب', 'damm': 'الرفع', 'kasr': 'الجر'}


def clusters(word):
    """يقسم الكلمة إلى حروف، ومع كل حرف علاماته."""
    out = []
    for ch in IGNORE.sub('', word):
        if unicodedata.category(ch).startswith('M') or ch in '\u0670\u06E5\u06E6':
            if out:
                out[-1][1].add(ch)
        else:
            out.append((ch, set()))
    return out


def vowel(marks):
    for v in (FATHA, DAMMA, KASRA):
        if v in marks:
            return v
    return None


def tanween(marks):
    for m in marks:
        if m in TANWEEN:
            return TANWEEN[m]
    return None


def letters(cl):
    return ''.join(c for c, _ in cl)


def reason(hafs, other):
    h, o = clusters(hafs), clusters(other)
    hl, ol = letters(h), letters(o)

    # الهمزة على الألف: فتحها أو كسرها.
    if hl != ol and hl.replace('إ', 'أ') == ol.replace('إ', 'أ'):
        i = next(k for k in range(len(hl)) if hl[k] != ol[k])
        return 'بكسر الهمزة' if ol[i] == 'إ' else 'بفتح الهمزة'

    # همزة الاستفهام: «أن» ← «ءأن».
    if hl != ol and ol[:1] == 'ء' and ol[1:2] in 'أإ' and ol[1:] == hl.lstrip('و'):
        return 'بهمزتين على الاستفهام'

    if hl != ol:
        # حرف المضارعة: تاء الخطاب أو ياء الغيبة أو نون العظمة.
        strip = lambda s: s[2:] if s[:2] in ('ول', 'فل') else s.lstrip('وفأل')
        hs, os_ = strip(hl), strip(ol)
        if len(hs) == len(os_) and hs[1:] == os_[1:] and hs[0] != os_[0]:
            if os_[0] == 'ي':
                return 'بالياء على الغيبة'
            if os_[0] == 'ت':
                return 'بالتاء على الخطاب'
            if os_[0] == 'ن':
                return 'بالنون'
        h_hamz = sum(c in HAMZA_LETTERS for c in hl)
        o_hamz = sum(c in HAMZA_LETTERS for c in ol)
        if o_hamz > h_hamz:
            return 'بالهمز'
        if o_hamz < h_hamz:
            return 'بترك الهمز'
        # البناء للمجهول: «نوحي» ← «يوحى»، «يوصي» ← «يوصى».
        if hl[-1:] == 'ي' and ol[-1:] == 'ى' and hl[1:-1] == ol[1:-1]:
            return 'بالبناء للمجهول'
        # ألف زائدة أو محذوفة مع بقاء بقية الحروف.
        nh = re.sub('[أإؤئ]', 'ء', hl)
        no = re.sub('[أإؤئ]', 'ء', ol)
        if nh.replace('و', '') == no.replace('و', '') and len(no) < len(nh):
            return 'بحذف الواو'
        if hl.replace('ا', '') == ol.replace('ا', ''):
            return 'بإثبات الألف' if len(ol) > len(hl) else 'بحذف الألف'
        if hl.replace('و', '') == ol.replace('و', '') and len(ol) < len(hl):
            return 'بحذف الواو'
        return None

    parts = []
    n = len(h)
    for i in range(n):
        (c, hm), (_, om) = h[i], o[i]
        if hm == om:
            continue
        name = NAMES.get(c, f'«{c}»')
        if '\u06DC' in hm and '\u06DC' not in om:
            parts.append('بالصاد')
            continue
        if '\u06DC' in om and '\u06DC' not in hm:
            parts.append('بالسين')
            continue
        if '\u06E0' in hm and '\u06E0' not in om:
            parts.append('بإثبات الألف وصلًا ووقفًا')
            continue
        if '\u0670' in om and '\u0670' not in hm:
            parts.append('بإثبات الألف')
            continue
        if '\u0670' in hm and '\u0670' not in om:
            parts.append('بحذف الألف')
            continue
        # هاء الكناية: إسكانها أو قصرها أو صلتها.
        if c == 'ه' and ({'\u06E5', '\u06E6'} & hm) and (om & SUKUN):
            parts.append('بإسكان هاء الكناية')
            continue
        if c == 'ه' and ({'\u06E5', '\u06E6'} & hm) and not ({'\u06E5', '\u06E6'} & om):
            parts.append('بقصر هاء الكناية')
            continue
        if c == 'ه' and ({'\u06E5', '\u06E6'} & om) and not ({'\u06E5', '\u06E6'} & hm):
            parts.append('بصلة هاء الكناية')
            continue
        # إدغام: يذهب سكون الحرف ويُشدَّد الذي بعده.
        if (hm & SUKUN) and not (om & SUKUN) and vowel(om) is None and i + 1 < n \
                and SHADDA in o[i + 1][1] and SHADDA not in h[i + 1][1]:
            nxt = NAMES.get(h[i + 1][0], h[i + 1][0])
            parts.append(f'بإدغام {name} في {nxt}')
            continue
        if i > 0 and SHADDA in om and SHADDA not in hm and (h[i - 1][1] & SUKUN) \
                and not (o[i - 1][1] & SUKUN) and vowel(o[i - 1][1]) is None:
            continue  # جزء من الإدغام السابق
        if IMALA in om and IMALA not in hm:
            parts.append('بالإمالة')
            continue
        if IMALA in hm and IMALA not in om:
            parts.append('بالفتح دون إمالة')
            continue
        last = i == n - 1 or all(x in 'ٰۥۦ' for x, _ in h[i + 1:])
        if c == 'ي' and last:
            if vowel(hm) == FATHA and vowel(om) is None:
                parts.append('بإسكان ياء الإضافة')
                continue
            if vowel(hm) is None and vowel(om) == FATHA:
                parts.append('بفتح ياء الإضافة')
                continue
        if (SHADDA in om) != (SHADDA in hm) and (vowel(om) == vowel(hm) or SHADDA in hm):
            parts.append(f'بتشديد {name}' if SHADDA in om else f'بتخفيف {name}')
            continue
        if tanween(om) and tanween(hm) and tanween(om) != tanween(hm):
            parts.append(f'ب{TANWEEN_NAME[tanween(om)]}')
            continue
        if tanween(om) and not tanween(hm):
            parts.append('بالتنوين')
            continue
        if tanween(hm) and not tanween(om):
            parts.append('بترك التنوين')
            continue
        if om & SUKUN and not hm & SUKUN:
            parts.append(f'بإسكان {name}')
            continue
        v = vowel(om)
        if v and v != vowel(hm):
            extra = ' مع التشديد' if SHADDA in om and SHADDA not in hm else ''
            parts.append(f'ب{VOWEL_NAME[v]} {name}{extra}')
            continue
    # إزالة التكرار مع حفظ الترتيب.
    seen = []
    for p in parts:
        if p not in seen:
            seen.append(p)
    return '، و'.join(seen) or None


# مواضع وصفها يدويًا لأن الفرق فيها أكبر من حرف أو حركة.
OVERRIDES = {
    '5:67:14': 'بالجمع «رسالاته»',
    '6:124:18': 'بالجمع «رسالاته»',
    '30:50:3': 'بالإفراد «أثر»',
    '31:20:15': 'بالإفراد «نعمة»',
    '12:62:2': '«لفتيته» بدل «لفتيانه»',
    '19:90:3': '«ينفطرن» من الانفطار',
    '42:5:3': '«ينفطرن» من الانفطار',
    '18:96:1': '«ائتوني» بهمزة وصل',
    '18:96:16': '«ائتوني» بهمزة وصل',
    '27:87:17': '«آتوه» بالمد وضم التاء',
    '29:25:8': 'بتنوين «مودة» ونصب «بينكم»',
    '29:25:9': 'بتنوين «مودة» ونصب «بينكم»',
    '36:35:5': 'بحذف الهاء',
    '43:71:9': 'بحذف الهاء',
    '43:68:1': 'بإثبات الياء مفتوحة',
    '27:36:8': 'بحذف الياء',
    '55:24:3': 'بكسر الشين',
    '9:106:2': 'بالهمز',
    '7:123:3': 'بهمزتين على الاستفهام',
    '20:71:2': 'بهمزتين على الاستفهام',
    '26:49:2': 'بهمزتين على الاستفهام',
    '41:44:9': 'بتحقيق الهمزتين',
    '29:50:5': 'بالإفراد «آية»',
    '8:42:29': 'بياءين، الأولى مكسورة والثانية مفتوحة «حَيِيَ»',
    '2:98:8': '«ميكائيل» بهمزة مكسورة بعد الألف ثم ياء',
    '18:2:6': 'بإسكان الدال مع الإشمام، وكسر النون والهاء ووصلها بياء',
}

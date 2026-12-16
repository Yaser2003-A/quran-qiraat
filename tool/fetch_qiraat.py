"""ينزّل مصفوفة القراءات من Quran Foundation لكل سورة إلى مجلد (chNNN.json).

يحتاج متغيري البيئة QF_CLIENT_ID وQF_CLIENT_SECRET، وصلاحية qiraat.read.
الاستخدام: python3 tool/fetch_qiraat.py <مجلد الإخراج>
"""
import json
import os
import subprocess
import sys

out_dir = sys.argv[1]
os.makedirs(out_dir, exist_ok=True)
cid, secret = os.environ['QF_CLIENT_ID'], os.environ['QF_CLIENT_SECRET']


def curl(*args):
    return subprocess.run(['curl', '-sS', '-f', '-m', '30', *args], capture_output=True, text=True, check=True).stdout


token = json.loads(curl('-u', f'{cid}:{secret}', '-d', 'grant_type=client_credentials&scope=qiraat.read',
                        'https://oauth2.quran.foundation/oauth2/token'))['access_token']
for ch in range(1, 115):
    page, junctures, first = 1, [], None
    while True:
        d = json.loads(curl('-H', f'x-auth-token: {token}', '-H', f'x-client-id: {cid}',
                            f'https://apis.quran.foundation/content/api/v4/qiraat/matrix/by_chapter/{ch}'
                            f'?language=ar&page={page}&per_page=50'))
        first = first or d
        junctures += d.get('junctures', [])
        nxt = (d.get('pagination') or {}).get('next_page')
        if not nxt:
            break
        page = nxt
    first['junctures'] = junctures
    json.dump(first, open(f'{out_dir}/ch{ch:03d}.json', 'w', encoding='utf-8'), ensure_ascii=False)

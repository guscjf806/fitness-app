"""logs.json으로 확인용 화면(정리_확인.html)을 만든다. 회원 이름은 넣지 않는다.

사용: python3 -I page_kakao.py <kakao_logs 폴더>
"""
import collections
import html
import json
import os
import re
import sys

DIR = sys.argv[1]
H = re.compile(r'통증|아프|아파|아픈|수술|디스크|부상|다치|병원|재활|체중|몸무게|kg 빠|체지방|인바디|생리|임신|약 드')
e = html.escape

L = json.load(open(os.path.join(DIR, 'logs.json'), encoding='utf-8'))
subs = [s for l in L for i in l['items'] for s in i['exercises']]
cnt = collections.Counter(s['canonical'] for s in subs)
app = {s['canonical']: s['exercise_id'] for s in subs if s['exercise_id']}
rehab = {s['canonical'] for s in subs if s.get('category') == '재활'}
tools = {s['canonical']: s['tools'] for s in subs if s.get('tools')}
spell = collections.defaultdict(collections.Counter)
for s in subs:
    spell[s['canonical']][s['name']] += 1
members = len({l['member'] for l in L})
dates = sorted(l['workout_on'] for l in L)
ex = next(l for l in L if len(l['items']) >= 3 and any(i['superset'] for i in l['items'])
          and not any(H.search(t) for i in l['items'] for t in i['description']) and all(i['dose_raw'] for i in l['items']))


def dose(d):
    if not d:
        return '<span class=m>없음</span>'
    p = []
    if d['weight_kg']:
        p.append('무게 ' + ', '.join(f'{w:g}kg' for w in d['weight_kg']))
    if d['bodyweight']:
        p.append('맨몸/빈 바')
    if d['reps']:
        p.append('횟수 ' + ', '.join(map(str, d['reps'])) + '개')
    if d['seconds']:
        p.append(', '.join(map(str, d['seconds'])) + '초')
    if d['sets']:
        p.append(f"{d['sets']}세트")
    return ' · '.join(p) or '<span class=m>숫자 없음</span>'


def item(i):
    out = f"<div class=item><b>{e(i['no'])}. {e(i['title'])}</b>{' <span class=tag>묶음</span>' if i['superset'] else ''}"
    out += f"<div class=raw>원문: {e(' / '.join(i['dose_raw']))}</div>"
    for s in i['exercises']:
        v = ' (' + e(', '.join(s['variant'])) + ')' if s['variant'] else ''
        link = ' · 앱 운동과 연결됨' if s['exercise_id'] else ' · <span class=new>새 운동</span>'
        out += f"<div>→ <b>{e(s['canonical'])}</b>{v}: {dose(s['dose'])}{link}</div>"
    return out + f"<div class=desc>{'<br>'.join(e(t) for t in i['description'])}</div></div>"


rows = ''.join(
    f"<tr><td>{e(n)}{' <span class=tag>재활</span>' if n in rehab else ''}{''.join(' <span class=tag>도구: ' + e(t) + '</span>' for t in tools.get(n, []))}</td><td class=r>{k}</td><td>{'✓ ' + e(app[n]) if n in app else '<span class=new>새 운동</span>'}</td>"
    f"<td class=s>{e(', '.join(x for x, _ in spell[n].most_common(4)))}</td></tr>" for n, k in cnt.most_common())
linked = sum(1 for s in subs if s['exercise_id'])
page = f"""<!doctype html><html lang=ko><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1"><title>카톡 운동일지 정리</title>
<style>
:root{{--bg:#fafaf9;--fg:#1c1917;--sub:#57534e;--line:#e7e5e4;--acc:#0f766e;--warn:#b45309;--card:#fff}}
@media (prefers-color-scheme:dark){{:root{{--bg:#1c1917;--fg:#f5f5f4;--sub:#a8a29e;--line:#44403c;--acc:#2dd4bf;--warn:#fbbf24;--card:#292524}}}}
body{{background:var(--bg);color:var(--fg);font:16px/1.6 -apple-system,'Apple SD Gothic Neo',sans-serif;margin:0 auto;padding:16px;max-width:860px}}
h1{{font-size:24px}}h2{{font-size:19px;margin-top:32px}}.card{{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:16px;margin:12px 0}}
.stats{{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px}}.stat b{{display:block;font-size:26px;color:var(--acc)}}.stat{{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px}}
.item{{border-top:1px solid var(--line);padding:10px 0}}.raw{{color:var(--sub);font-size:14px}}.desc{{color:var(--sub);font-size:14px;margin-top:4px}}
.tag{{font-size:12px;border:1px solid var(--acc);color:var(--acc);border-radius:6px;padding:0 6px}}.new{{color:var(--warn);font-weight:600}}.m{{color:var(--sub)}}
table{{width:100%;border-collapse:collapse;font-size:14px}}td,th{{border-bottom:1px solid var(--line);padding:6px 4px;text-align:left;vertical-align:top}}.r{{text-align:right}}.s{{color:var(--sub);font-size:13px}}
.tw{{overflow-x:auto}}
</style>
<h1>카톡 운동일지 정리 (확인용)</h1>
<p>아직 수퍼베이스에 저장하지 않았어요. 이 화면은 대표님 맥북에만 있어요. 회원 이름은 넣지 않았어요.</p>
<div class=stats>
<div class=stat><b>{len(L):,}</b>운동일지</div><div class=stat><b>{members}</b>회원 (코드로)</div>
<div class=stat><b>{len(subs):,}</b>운동 기록</div><div class=stat><b>{len(cnt)}</b>운동 이름(묶은 뒤)</div>
<div class=stat><b>{linked * 100 // len(subs)}%</b>앱 운동과 연결</div><div class=stat><b>{dates[0][:7]}~{dates[-1][:7]}</b>기간</div>
</div>
<h2>운동일지 하나는 이렇게 나뉘어요</h2>
<div class=card><div class=raw>{e(ex['workout_on'])} · {e(ex['first_line'])}</div>{''.join(item(i) for i in ex['items'])}</div>
<h2>운동 이름 묶음 ({len(cnt)}개)</h2>
<p>띄어쓰기·오타가 다른 이름은 하나로 묶었어요(오른쪽 칸이 원래 쓰신 이름). <b>'새 운동'</b>은 앱 운동 71개에 없는 것이에요. 같은 운동인데 잘못 나뉜 게 보이면 알려 주세요.</p>
<div class=tw><table><tr><th>묶은 이름</th><th class=r>횟수</th><th>앱 운동</th><th>원래 쓰신 이름</th></tr>{rows}</table></div>
</html>"""
open(os.path.join(DIR, '정리_확인.html'), 'w', encoding='utf-8').write(page)
print('page ok')

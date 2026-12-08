"""logs.json의 운동 이름을 같은 운동끼리 묶고(canonical), 앱 운동 71개와 잇는다(exercise_id).
일지 글에 회원 이름이 들어 있으면 '회원님'으로 바꾼다.

사용: python3 -I canon_kakao.py <kakao_logs 폴더> <exercises.dart>
"""
import collections
import json
import os
import re
import sys

DIR, EX_DART = sys.argv[1], sys.argv[2]

# 오타·띄어쓰기 고치기 (원문 이름은 name에 그대로 남긴다)
SPELL = [
    # 사용자가 알려 준 오타 (2026-12-08)
    (r'스쿠ㅝ트', '스쿼트'), (r'드데리프트', '데드리프트'), (r'립\s*쓰러스트', '힙쓰러스트'), (r'타아$', '타이'),
    (r'레터럴\s*레이드', '레터럴레이즈'),
    # 이름 가운데 잘못 들어간 점·낱자음·낱모음(렛풀ㄹ다운, 티바ㅣ로우, 스미스스쿼트ㅈ, 케이블.플라이)
    (r'\.', ''), (r'[ㄱ-ㅎㅏ-ㅣ]', ''),
    (r'렛', '랫'), (r'푸쉬', '푸시'), (r'어시시트|어시스트', '어시스트'), (r'스쾃', '스쿼트'), (r'오버해드', '오버헤드'),
    (r'스탭', '스텝'), (r'케이플', '케이블'), (r'스플리\b|스플리스', '스플릿 스'), (r'버핏', '버피'), (r'팩\s*댁|펙\s*댁', '펙덱'),
    (r'시티드\s*로우', '시티드로우'), (r'레그\s*익스텐션', '레그익스텐션'), (r'레그\s*프레스', '레그프레스'),
    (r'레그\s*컬', '레그컬'), (r'하리퍼', '하이퍼'), (r'스밋', '스미스'), (r'ㅡ', ''), (r'힙\s*쓰러스트', '힙쓰러스트'), (r'아놀드\s*프레스', '아놀드프레스'),
]
WHOLE = {'점프': '점프스쿼트', '익스텐션': '레그익스텐션', '런자': '런지', '불스스': '불가리안스플릿스쿼트', '사레레': '사이드레터럴레이즈', '데드': '데드리프트', '스미스벤치': '스미스벤치프레스'}

# 묶은 이름(띄어쓰기 없음) → 앱 운동 id. 같은 동작이 분명한 것만. 나머지는 트레이너 확인 대상
TO_APP = {
    '벤치프레스': 'bench', '푸시업': 'pushup', '데드리프트': 'deadlift', '풀업': 'pullup', '랫풀다운': 'lat',
    '시티드로우': 'seatedrow', '덤벨로우': 'dbrow', '원암덤벨로우': 'dbrow', '밀리터리프레스': 'ohp', '오버헤드프레스': 'ohp',
    '사이드레터럴레이즈': 'latraise', '케이블푸시다운': 'pushdown', '트라이셉스푸시다운': 'pushdown', '덤벨컬': 'dbcurl',
    '스쿼트': 'squat', '레그프레스': 'legpress', '레그컬': 'legcurl', '힙쓰러스트': 'hipthrust', '점프스쿼트': 'jumpsquat',
    '플랭크': 'plank', '덤벨숄더프레스': 'dbpress', '펙덱플라이': 'pecdeck', '레그익스텐션': 'legext',
    '스미스스쿼트': 'smithsquat', '티바로우': 'tbarrow', '아웃타이': 'hipabd', '리버스런지': 'reverselunge', '백런지': 'reverselunge',
    '스텝업': 'stepup', '버피': 'burpee', '해머컬': 'hammercurl', '덤벨플라이': 'dbfly', '케이블컬': 'cablecurl',
    '불가리안스플릿스쿼트': 'bulg', '데드버그': 'deadbug', '크런치': 'crunch', '바벨로우': 'row', '친업': 'chinup',
    '루마니안데드리프트': 'rdl', '데드리프트-루마니안': 'rdl', '런지': 'lunge', '원레그브릿지': 'singlebridge', '힙브릿지': 'bridge',
}


def base_and_variant(name):
    v = re.findall(r'\(([^)]*)\)', name)
    b = re.sub(r'\([^)]*\)?', '', name)
    if '-' in b and not b.startswith('데드리프트-루마니안'):
        b, _, extra = b.partition('-')
        v.append(extra)
    return b, [x.strip() for x in v if x.strip()]


def canon(name):
    b, variant = base_and_variant(name)
    # 앞에 붙은 점·쉼표와 겹쳐 친 자음(ㄷ데드리프트)을 뗀다
    b = re.sub(r'^[^가-힣A-Za-z0-9]+', '', b.strip())
    b = re.sub(r'^[ㄱ-ㅎㅏ-ㅣ]+(?=[가-힣])', '', b)
    for a, z in SPELL:
        b = re.sub(a, z, b)
    b = re.sub(r'\s', '', b)
    return WHOLE.get(b, b), variant


def main():
    app = dict(re.findall(r"id: '([^']+)', name: '([^']+)'", open(EX_DART, encoding='utf-8').read()))
    by_name = {re.sub(r'\s', '', n): i for i, n in app.items()}
    missing = sorted(set(TO_APP.values()) - set(app))
    logs = json.load(open(os.path.join(DIR, 'logs.json'), encoding='utf-8'))
    members = json.load(open(os.path.join(DIR, 'members.json'), encoding='utf-8'))
    scrubbed = 0
    for log in logs:
        name = members[log['member']]['name']
        bare = re.sub(r'\s*회원님$', '', name)
        pats = [p for p in {name, bare, bare[1:] if len(bare) == 3 else None} if p and len(p) >= 2]

        def scrub(t):
            nonlocal scrubbed
            for p in pats:
                if p in t:
                    t = t.replace(p, '회원')
                    scrubbed += 1
            return t
        log['intro'] = [scrub(t) for t in log['intro']]
        for it in log['items']:
            it['description'] = [scrub(t) for t in it['description']]
            for s in it['exercises']:
                c, variant = canon(s['name'])
                s['canonical'] = c
                s['variant'] = variant
                s['category'] = '재활' if re.search(r'안정화', c) else None
                s['tools'] = ['보수'] if '보수' in c else []
                s['exercise_id'] = TO_APP.get(c) if TO_APP.get(c) in app else by_name.get(c)
    json.dump(logs, open(os.path.join(DIR, 'logs.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    subs = [s for l in logs for i in l['items'] for s in i['exercises']]
    cnt = collections.Counter(s['canonical'] for s in subs)
    linked = collections.Counter(s['canonical'] for s in subs if s['exercise_id'])
    print(f'app ids missing: {missing}')
    print(f'exercises={len(subs)} canonical={len(cnt)} linked_rows={sum(linked.values())} linked_names={len(linked)} scrubbed={scrubbed}')
    with open(os.path.join(DIR, 'names.tsv'), 'w', encoding='utf-8') as f:
        f.write('묶은이름\t횟수\t앱운동\n')
        for n, k in cnt.most_common():
            eid = next((s['exercise_id'] for s in subs if s['canonical'] == n), None)
            f.write(f'{n}\t{k}\t{app.get(eid, "") if eid else ""}\n')


main()

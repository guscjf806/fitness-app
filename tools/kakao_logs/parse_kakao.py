"""카톡 내보내기(.txt)에서 선생님(Yangery)이 보낸 운동일지만 뽑아 구조화한다.

사용: python3 -I parse_kakao.py <카톡 폴더> <출력 폴더> <exercises.dart>
출력: members.json(코드=이름, 비공개), logs.json(코드만), unmatched.txt
"""
import datetime as dt
import json
import os
import re
import sys

SRC, OUT, EX_DART = sys.argv[1], sys.argv[2], sys.argv[3]
TRAINER = 'Yangery'

HEAD = re.compile(r'^(\d{4})\. (\d{1,2})\. (\d{1,2})\. (오전|오후) (\d{1,2}):(\d{2}), (.+?) : ?(.*)$')
DAYSEP = re.compile(r'^\d{4}년 \d{1,2}월 \d{1,2}일 [월화수목금토일]요일$')
# 운동일지 첫 줄: '오늘/어제/○요일에/저번주 ○요일에/작년에 하셨던 운동…' (오타 포함), 사진·인사 글은 뺀다
START = re.compile(r'^\s*\|?\s*(오늘|어제|저번주\s*)?([월화수목금토일]요일에)?\s*하셨던\s*\S*(운|ㅇ|욷|동)')
NOT_LOG = re.compile(r'사진|동영상')
WEEKDAY = {'월': 0, '화': 1, '수': 2, '목': 3, '금': 4, '토': 5, '일': 6}
# 번호: 1. / 1) / 1 이름 / 쉬프트 오타 !. @. #. $.
SHIFT = {'!': '1', '@': '2', '#': '3', '$': '4', '%': '5', '^': '6', '&': '7', '*': '8'}
ITEM = re.compile(r'^\s*([0-9]{1,2}|[!@#$%^&*])\s*[.)]?\s+(\S.*)$|^\s*([!@#$%^&*])\.(\S.*)$')
DOSE_TOKEN = re.compile(r'\d\s*(개|키로|킬로|kg|세트|초|칸|분|회|번|m|미터|바퀴|단계|lb|파운드)|빈\s*바|맨몸|무게\s*없이|무게없이')
PART = re.compile(r'([가-힣()\s·,]+?)\s*운동\s*(입니다|이에요|예요)')
BYE = re.compile(r'고생\s*많|수고\s*많|오늘도\s*고생|^\(최고\)$')


def load_exercises():
    names = re.findall(r"id: '([^']+)', name: '([^']+)'", open(EX_DART, encoding='utf-8').read())
    return {norm(n): (i, n) for i, n in names}


def norm(s):
    s = re.sub(r'\(.*?\)|[\s·\-_/]', '', s)
    return s.replace('렛', '랫').replace('풀다운', '풀다운').replace('푸쉬', '푸시').replace('스쿼트', '스쿼트')


def parse_dose(text):
    """'15키로 30개 4세트' 같은 줄에서 무게·횟수·세트를 어림해 뽑는다. 원문도 늘 같이 남긴다."""
    w = re.findall(r'(\d+(?:\.\d+)?)\s*(키로|킬로|kg)', text)
    reps = re.findall(r'(\d+)\s*개', text)
    secs = re.findall(r'(\d+)\s*초', text)
    sets = re.findall(r'(\d+)\s*세트', text)
    return {
        'raw': text,
        'weight_kg': [float(x[0]) for x in w] or None,
        'reps': [int(x) for x in reps] or None,
        'seconds': [int(x) for x in secs] or None,
        'sets': int(sets[-1]) if sets else (len(reps) if len(reps) > 1 and not sets else None),
        'bodyweight': bool(re.search(r'맨몸|무게\s*없이|빈\s*바', text)),
    }


def workout_date(sent: dt.date, first: str):
    if first.startswith('어제'):
        return sent - dt.timedelta(days=1)
    m = re.search(r'([월화수목금토일])요일에', first)
    if m:
        back = (sent.weekday() - WEEKDAY[m.group(1)]) % 7 or 7
        if '저번주' in first:
            back += 7 if back < 7 else 0
        return sent - dt.timedelta(days=back)
    if first.startswith('작년'):
        return None
    return sent


def read_messages(path):
    """(보낸 사람, 보낸 날, 글 줄 목록) 목록"""
    msgs = []
    for line in open(path, encoding='utf-8-sig').read().replace('\r\n', '\n').split('\n'):
        m = HEAD.match(line)
        if m:
            y, mo, d = int(m.group(1)), int(m.group(2)), int(m.group(3))
            msgs.append([m.group(7).strip(), dt.date(y, mo, d), [m.group(8)]])
        elif DAYSEP.match(line.strip()):
            continue
        elif msgs:
            msgs[-1][2].append(line)
    return msgs


def split_items(lines):
    """번호 줄로 운동 묶음을 나눈다. 번호 줄은 빈 줄 다음이거나 글 처음이어야 한다"""
    intro, items, prev_blank = [], [], True
    for ln in lines:
        m = ITEM.match(ln)
        name = (m.group(2) or m.group(4)) if m else None
        if m and prev_blank and name and not DOSE_TOKEN.search(name) and len(name) < 40:
            items.append({'no': SHIFT.get(m.group(1) or m.group(3), m.group(1) or m.group(3)), 'title': name.strip(), 'lines': []})
        elif items:
            items[-1]['lines'].append(ln)
        else:
            intro.append(ln)
        prev_blank = not ln.strip()
    return intro, items


def build_item(it, ex_index):
    lines = [l.strip() for l in it['lines'] if l.strip()]
    dose_lines, rest = [], []
    for l in lines:
        if not rest and DOSE_TOKEN.search(l) and len(l) < 60 and not PART.search(l):
            dose_lines.append(l)
        else:
            rest.append(l)
    rest = [l for l in rest if not BYE.search(l)]
    parts = [p.group(1).strip() for l in rest for p in [PART.search(l)] if p]
    # '프론트+백런지'는 앞뒤로 번갈아 하는 런지 한 동작이라 나누지 않는다
    title = re.sub(r'프론트\s*\+\s*백\s*런지', '프론트 백 런지', it['title'])
    # 보수(도구)와 만세는 다른 운동에 붙여 쓰는 말이라 앞뒤 운동과 하나로 (사용자 확인 2026-12-08)
    title = re.sub(r'보수\s*\+\s*', '보수 ', title)
    title = re.sub(r'\s*\+\s*만세', ' 만세', title)
    names = [n.strip() for n in re.split(r'\s*\+\s*', title) if n.strip()]
    doses = ([dose_lines[0]] if len(names) == 1 else [d.strip() for d in re.split(r'\s*\+\s*', dose_lines[0])]) if dose_lines else []
    subs = []
    for i, n in enumerate(names):
        hit = ex_index.get(norm(n))
        d = doses[i] if i < len(doses) else None
        # 묶음 마지막에 'n세트'가 붙으면 묶음 전체 세트로 본다
        if d and len(names) > 1 and dose_lines and i < len(names) - 1:
            tail = re.findall(r'(\d+)\s*세트', dose_lines[0])
            if tail and '세트' not in d:
                d = f'{d} {tail[-1]}세트'
        subs.append({'name': n, 'exercise_id': hit[0] if hit else None, 'dose': parse_dose(d) if d else None})
    return {
        'no': it['no'],
        'title': it['title'],
        'superset': len(names) > 1,
        'exercises': subs,
        'dose_raw': dose_lines,
        'body_part_text': parts,
        'description': rest,
    }


def main():
    ex_index = load_exercises()
    members, logs, skipped = {}, [], []
    files = sorted(f for f in os.listdir(SRC) if f.endswith('.txt'))
    for f in files:
        msgs = read_messages(os.path.join(SRC, f))
        others = sorted({s for s, _, _ in msgs if s != TRAINER})
        name = others[0] if others else '(이름 없음)'
        code = f'회원{len(members) + 1:02d}'
        members[code] = {'name': name, 'file': f}
        for sender, sent, body in msgs:
            if sender != TRAINER or not START.match(body[0]):
                continue
            if NOT_LOG.search(body[0]):
                skipped.append((code, str(sent), body[0][:30]))
                continue
            intro, items = split_items(body[1:])
            if not items:
                skipped.append((code, str(sent), body[0][:30] + ' (번호 없음)'))
                continue
            wd = workout_date(sent, body[0].strip().lstrip('|').strip())
            logs.append({
                'member': code,
                'sent_on': str(sent),
                'workout_on': str(wd) if wd else None,
                'first_line': body[0].strip(),
                'intro': [l.strip() for l in intro if l.strip()],
                'items': [build_item(it, ex_index) for it in items],
            })
    os.makedirs(OUT, exist_ok=True)
    json.dump(members, open(os.path.join(OUT, 'members.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    json.dump(logs, open(os.path.join(OUT, 'logs.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    with open(os.path.join(OUT, 'skipped.txt'), 'w', encoding='utf-8') as s:
        for row in skipped:
            s.write(' | '.join(row) + '\n')
    print(f'files={len(files)} logs={len(logs)} skipped={len(skipped)}')


main()

# fitness-app (운동 앱, 가칭)

## 문서

- 기획서: [docs/기획서.md](docs/기획서.md) — 기능 범위, 화면(S01~S20), DB·RLS, 계산 규칙, 개발 순서의 기준
- 프로토타입: [docs/prototype/index.html](docs/prototype/index.html) — 화면 흐름과 디자인 참고용 HTML 데모 (실제 앱 코드 아님)

## 작업 방식

- 개발자는 비전공자다. 작업 전에 계획을 쉬운 말로 설명한다
- 한 번에 한 단계씩 진행하고, 단계마다 실행해서 확인하는 방법을 알려준다
- 개발 순서는 기획서 17번을 따른다

## 지켜야 할 규칙

- 스택: Flutter + Supabase(Auth, Postgres, Storage, Edge Functions) + Claude API + FCM
- Claude API는 Edge Function에서만 호출한다. API 키를 앱에 넣지 않는다
- 모든 테이블에 RLS를 켠다
- 색과 글꼴은 테마 파일 한 곳에서만 정의한다
- 무료 사용 횟수 같은 값은 설정 파일 상수로 관리한다
- 몸 정보와 식단 사진은 로그에 남기지 않는다

## 실행·확인

- 앱 코드는 `app/` (Flutter). 실행: `cd app && flutter run -d chrome`, 테스트: `flutter test`, 점검: `flutter analyze`
- Flutter SDK 위치: `~/flutter` (PATH는 ~/.zshrc에 등록)
- 지금은 목업 단계: 데이터는 `app/lib/data/mock_data.dart`, 역할 전환은 `app/lib/state/demo_state.dart`
- 비밀 값(키, 서명 파일)은 `private/`에만 둔다. 이 폴더는 .gitignore 처리됨
- 운동 종목 데이터 `app/lib/data/exercises.dart`, `docs/운동설명_검수.md`, `supabase/migrations/20261027000000_exercises.sql`, `supabase/seed.sql`은 `tools/gen_exercises.py`로 만든다 (`python3 -I tools/gen_exercises.py tools/prototype_figures.json app/lib/data/exercises.dart docs/운동설명_검수.md supabase`). 트레이너 검수가 시작된 뒤에는 다시 실행하지 말고(검수 체크가 지워짐) 두 파일을 직접 고친다

## Supabase

- 프로젝트: `guscjf806's Project` (ref `feqxciztzgadnvamwakv`, 도쿄 리전 ap-northeast-1). Claude Code의 Supabase 커넥터로 연결됨
- 적용된 것 (2026-10-27): `supabase/migrations/`의 exercises·gear·exercise_gear 표, `supabase/seed.sql` 데이터 (운동 71, 기구 25, 연결 81)
- 카톡 PT 운동일지 (2026-12-08): `pt_logs`·`pt_log_items`·`pt_log_exercises` 표 (일지 1,018, 운동 기록 3,534). 회원은 코드(회원01…)만, '코드=이름' 대응표와 원본은 `private/kakao_logs/`에만. 건강 이야기 줄은 올리지 않음. 서버 전용(RLS 켜고 정책 없음). 새 카톡을 정리할 때는 `tools/kakao_logs/`의 parse → canon → page 순서로 돌리고, 확인받은 뒤 저장한다. 나중에 회원별 값을 일반값으로 보정하고 대응표를 지워 익명화할 것
- 식재료 가격표 (2026-12-21): `food_prices` 표(재료 76, 그중 18가지는 손으로 넣은 값 `source='manual'`), Edge Function `fetch-prices`(농산물 aT·축산물품질평가원 자료, 키는 서버 비밀 값 `DATA_GO_KR_KEY`), pg_cron 예약 `food-prices-daily`(매일 새벽 5시·5시 30분). 자세히는 `docs/식비_예산_설계.md`
- 개인정보가 들어가는 표(profiles, meal_posts 등)는 약관·동의서 전문가 검토가 끝난 뒤에 만든다
- 표를 바꾼 뒤에는 Supabase 보안·성능 점검(advisors)을 다시 돌린다

## 운동 종목 관리 페이지

- 주소: https://claude.ai/artifact/3QufBk19HNCFQFZY5Cxf28 (선생님이 운동 데이터를 보고 고치는 곳, 원본: `tools/admin/exercise-manager.src.html` — `__FIGS__` 자리에 `tools/prototype_figures.json`의 FIG를 넣어 게시)
- 데이터는 이 페이지의 DB(`exercises` 71개, `meta/gear`, `meta/sync`)에 있다. 동작 그림 상태(anim: own/borrowed/none, anim_needed), 강도별 기본 횟수(dose.low/mid/high: sets·reps·unit·rest), 시작 무게(start_weight), 메모, 검수(reviewed)는 아직 여기에만 있다
- 사용자가 "운동 관리 페이지 반영해줘"라고 하면: ArtifactData로 `updated_at`이 `meta/sync.synced_at`보다 새로운 문서를 읽어 → `app/lib/data/exercises.dart`·`docs/운동설명_검수.md`·Supabase(`exercises`, `exercise_gear`)에 반영 → 테스트 → `meta/sync.synced_at`을 지금 시각으로 바꾼다. 새 칸(anim, dose 등)은 처음 반영할 때 Supabase에 칸을 추가한다

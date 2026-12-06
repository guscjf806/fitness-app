-- 테스트용 임시 피드백 창구 (사용자 요청 2026-12-07). 상사·테스트하는 분이 앱 화면에서 의견을 남긴다.
-- 이름·연락처 같은 개인정보는 받지 않는다. 앱에서는 보내기만 되고, 읽기는 Supabase 대시보드에서만.
-- 테스트가 끝나면 표를 지운다: drop table public.feedback;
create table public.feedback (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  screen text check (char_length(screen) <= 100),
  role text check (char_length(role) <= 20),
  message text not null check (char_length(message) between 1 and 2000)
);

alter table public.feedback enable row level security;

create policy "누구나 의견 보내기만" on public.feedback
  for insert to anon, authenticated
  with check (true);

revoke select, update, delete on public.feedback from anon, authenticated;

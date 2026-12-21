-- 식재료 가격표 (식비 예산 기능, 2026-12-21). 회원 정보는 없다.
-- 앱은 읽기만 하고, 쓰기는 서버(Edge Function fetch-prices)만 한다.
create table public.food_prices (
  name text primary key,                          -- 앱에서 쓰는 재료 이름
  category text not null,
  price_per_100g numeric(10,1) not null check (price_per_100g > 0), -- 먹는 부분 100g 값(원)
  raw_price integer not null check (raw_price > 0),   -- 조사된 값(원)
  raw_unit text not null,                         -- 조사 단위 (예: 10개, 1마리)
  raw_grams integer not null check (raw_grams > 0),   -- 조사 단위의 무게(g). 개·마리는 우리가 정한 값
  edible_ratio numeric(3,2) not null check (edible_ratio > 0 and edible_ratio <= 1), -- 껍질·뼈를 뺀 비율
  source text not null check (source in ('at', 'ekape', 'manual')),
  source_item text not null,
  surveyed_on date not null,
  held_price integer,                             -- 갑자기 크게 달라 반영을 미룬 값
  held_on date,
  updated_at timestamptz not null default now()
);

alter table public.food_prices enable row level security;

create policy "가격표는 누구나 읽기만" on public.food_prices
  for select to anon, authenticated using (true);

revoke all on public.food_prices from anon, authenticated;
grant select on public.food_prices to anon, authenticated;
grant select, insert, update on public.food_prices to service_role;

-- 매일 새벽 예약이 쓰는 표. 값은 서버 안에서 무작위로 만들고 어디에도 보여 주지 않는다
create extension if not exists pg_net with schema extensions;
create extension if not exists pg_cron;

select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'food_price_cron', '가격표 새벽 갱신용')
where not exists (select 1 from vault.secrets where name = 'food_price_cron');

create function public.food_price_token_ok(token text) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (select 1 from vault.decrypted_secrets where name = 'food_price_cron' and decrypted_secret = token);
$$;
revoke all on function public.food_price_token_ok(text) from public, anon, authenticated;
grant execute on function public.food_price_token_ok(text) to service_role;

-- 매일 새벽 5시(한국 시간 = 20:00 UTC)
select cron.schedule('food-prices-daily', '0 20 * * *', $job$
  select net.http_post(
    url := 'https://feqxciztzgadnvamwakv.supabase.co/functions/v1/fetch-prices',
    headers := jsonb_build_object('Content-Type', 'application/json',
      'x-cron-token', (select decrypted_secret from vault.decrypted_secrets where name = 'food_price_cron')),
    body := '{}'::jsonb,
    timeout_milliseconds := 100000);
$job$);

// 매일 새벽 농산물(aT)·축산물(축산물품질평가원) 소비자가격을 받아 food_prices 표를 고친다.
// 서버 예약(pg_cron)만 부를 수 있다. 인증키는 응답과 로그에 절대 넣지 않는다.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { foods } from './foods.ts';

type Price = { price: number; unit: string; grams?: number; label: string; on: string };

/** 될 때는 1초 안에 오지만 자주 응답 없이 멈추는 곳이라, 짧게 끊고 여러 번 다시 부른다 */
async function get(url: string): Promise<string> {
  for (let i = 0; i < 10; i++) {
    try {
      const r = await fetch(url, { signal: AbortSignal.timeout(5000) });
      const text = await r.text();
      if (r.ok) return text;
    } catch { /* 다시 부른다. 주소에 인증키가 있어 오류 내용은 남기지 않는다 */ }
  }
  throw new Error('source not responding');
}

const today = () => new Date(Date.now() + 9 * 3600_000).toISOString().slice(0, 10); // 한국 날짜

async function fromAt(key: string): Promise<Map<string, Price>> {
  const page = async (n: number) => {
    const q = new URLSearchParams({ serviceKey: key, pageNo: String(n), numOfRows: '100', returnType: 'JSON' });
    return JSON.parse(await get('https://apis.data.go.kr/B552845/recent/price?' + q)).response.body;
  };
  const first = await page(1);
  const pages = Math.min(20, Math.ceil(first.totalCount / 100));
  // 한 쪽을 못 받아도 나머지는 쓴다
  const rest = (await Promise.allSettled(Array.from({ length: pages - 1 }, (_, i) => page(i + 2))))
    .flatMap((p) => (p.status === 'fulfilled' ? [p.value] : []));
  console.log(`at pages ${rest.length + 1}/${pages}`);
  const out = new Map<string, Price>();
  for (const x of [first, ...rest].flatMap((b) => b.items?.item ?? [])) {
    if (x.se_cd !== '01') continue; // 소매만
    const price = Number(x.exmn_dd_prc);
    if (!(price > 0) || !/^\d{8}$/.test(x.exmn_ymd)) continue;
    const size = Number(x.unit_sz);
    const grams = x.unit === 'g' ? size : x.unit === 'kg' ? size * 1000 : undefined;
    const on = x.exmn_ymd.replace(/(\d{4})(\d{2})(\d{2})/, '$1-$2-$3');
    const id = `${x.item_cd}-${x.vrty_cd}`;
    if ((out.get(id)?.on ?? '') < on) out.set(id, { price, unit: `${x.unit_sz}${x.unit}`, grams, label: `${x.item_nm} ${x.vrty_nm}`, on });
  }
  return out;
}

async function fromEkape(key: string): Promise<Map<string, Price>> {
  const [y, m] = today().split('-').map(Number);
  const months = [[y, m], m === 1 ? [y - 1, 12] : [y, m - 1]]; // 달 초에는 이번 달 값이 없어 지난달도 본다
  const calls = ['4301', '4304', '9901', '9903'].flatMap((kind) => months.map(([yy, mm]) => ({ kind, yy, mm })));
  const out = new Map<string, Price>();
  await Promise.all(calls.map(async ({ kind, yy, mm }) => {
    const q = new URLSearchParams({ serviceKey: key, standYm: `${yy}${String(mm).padStart(2, '0')}`, judgeKind: kind });
    // 이 기관은 https를 지원하지 않는다 (2026-12-21 확인)
    const xml = await get('http://data.ekape.or.kr/openapi-data/service/user/grade/consumerPriceTenDays?' + q);
    if (!xml.includes('NORMAL SERVICE')) throw new Error('ekape refused');
    const last = new Date(Date.UTC(yy, mm, 0)).getUTCDate();
    for (const [, item] of xml.matchAll(/<item>(.*?)<\/item>/gs)) {
      const tag = (t: string) => item.match(new RegExp(`<${t}>(.*?)</${t}>`))?.[1]?.trim() ?? '';
      const id = `${kind}-${tag('itemCd')}-${tag('grdNm')}`;
      for (const [n, day] of [[1, 10], [2, 20], [3, last]]) { // 초순·중순·하순
        const price = Number(tag(`ntslPrc_${n}`));
        if (!(price > 0)) continue;
        const end = `${yy}-${String(mm).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
        const on = end > today() ? today() : end;
        if ((out.get(id)?.on ?? '') < on) out.set(id, { price, unit: tag('unit').replace('원/', ''), label: `${tag('judgeKindNm')} ${tag('itemNm')}`, on });
      }
    }
  }));
  return out;
}

Deno.serve(async (req) => {
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const token = req.headers.get('x-cron-token') ?? '';
  const { data: ok } = token ? await db.rpc('food_price_token_ok', { token }) : { data: false };
  if (ok !== true) return new Response('unauthorized', { status: 401 });

  let key = (Deno.env.get('DATA_GO_KR_KEY') ?? '').trim();
  try { if (key.includes('%')) key = decodeURIComponent(key); } catch { /* 그대로 쓴다 */ }

  // 한쪽이 안 되어도 다른 쪽은 고친다. 못 받은 재료는 지난 값이 그대로 남는다
  const [at, ekape] = await Promise.allSettled([fromAt(key), fromEkape(key)]);
  const { data: rows, error } = await db.from('food_prices').select('name, price_per_100g, surveyed_on, source');
  if (error) return Response.json({ error: 'read failed' }, { status: 500 });
  const old = new Map(rows.map((r) => [r.name, r]));
  const oldest = new Date(Date.now() - 60 * 86400_000).toISOString().slice(0, 10);

  const save: Record<string, unknown>[] = [];
  const held: string[] = [], missing: string[] = [];
  for (const f of foods) {
    const from = f.source === 'at' ? at : ekape;
    if (from.status !== 'fulfilled') continue;
    const found = f.items.map((id) => from.value.get(id)).filter((p): p is Price => !!p).sort((a, b) => (a.on < b.on ? 1 : a.on > b.on ? -1 : 0))[0];
    const grams = f.grams ?? found?.grams;
    // 조사가 끝난 옛날 값은 쓰지 않는다
    if (!found || !grams || found.on < oldest) { missing.push(f.name); continue; }
    const was = old.get(f.name);
    if (was?.source === 'manual' || (was && found.on < was.surveyed_on)) continue;
    const per100 = Math.round((found.price / (grams * f.edible)) * 1000) / 10;
    // 갑자기 크게 달라지면 지난 값을 그대로 두고 표시만 한다
    if (was && (per100 > was.price_per_100g * 2.5 || per100 < was.price_per_100g * 0.4)) {
      held.push(f.name);
      await db.from('food_prices').update({ held_price: found.price, held_on: found.on }).eq('name', f.name);
      continue;
    }
    save.push({
      name: f.name, category: f.category, price_per_100g: per100, raw_price: found.price, raw_unit: found.unit, raw_grams: grams,
      edible_ratio: f.edible, source: f.source, source_item: found.label, surveyed_on: found.on, held_price: null, held_on: null,
      updated_at: new Date().toISOString(),
    });
  }
  if (save.length) {
    const { error: e } = await db.from('food_prices').upsert(save);
    if (e) return Response.json({ error: 'save failed' }, { status: 500 });
  }
  const result = { at: at.status, ekape: ekape.status, saved: save.length, held, missing };
  console.log(JSON.stringify(result));
  return Response.json(result, { status: at.status === 'fulfilled' && ekape.status === 'fulfilled' ? 200 : 502 });
});

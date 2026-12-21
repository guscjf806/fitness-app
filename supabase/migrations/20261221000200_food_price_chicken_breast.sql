-- 닭가슴살은 공공 자료에 없어 손으로 넣는다 (사용자 확인 2026-12-21). manual이라 새벽 갱신이 바꾸지 않는다
insert into public.food_prices (name, category, price_per_100g, raw_price, raw_unit, raw_grams, edible_ratio, source, source_item, surveyed_on)
values ('닭가슴살', '고기·달걀', 1000, 1000, '100g', 100, 1, 'manual', '온라인 생닭가슴살 판매가 참고', '2026-12-21');

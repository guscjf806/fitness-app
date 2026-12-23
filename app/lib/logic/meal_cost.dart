/// 식비 계산과 예산 맞추기 (docs/식비_예산_설계.md). 금액은 AI가 아니라 가격표로 코드가 계산한다
library;

import '../data/food_prices.dart';
import '../data/mock_data.dart';
import 'format.dart';

/// 지금 쓰는 100g 가격. 앱을 켤 때 서버 값으로 바뀐다 (services/food_price_service.dart)
final Map<String, double> foodPrices = {...foodPriceSnapshot};

/// 식단에 나오는 이름 → 가격표 재료와 비율. 여기 없으면 같은 이름의 가격을 찾는다
/// 밥은 익힌 무게라 쌀 무게로 바꾼다(밥 200g ≒ 쌀 90g). 섞인 채소의 비율은 어림값
const _parts = <String, Map<String, double>>{
  '현미밥': {'현미': 0.45},
  '잡곡밥': {'잡곡': 0.45},
  '귀리밥': {'잡곡': 0.45},
  '소고기 우둔살': {'소고기 우둔살': 1},
  '고등어구이': {'고등어': 1},
  '연어구이': {'연어': 1},
  '무가당 플레인 요거트': {'플레인 요거트': 1},
  '샐러드 채소': {'상추': 0.5, '방울토마토': 0.3, '파프리카': 0.2},
  '쌈채소': {'상추': 0.8, '깻잎': 0.2},
  '비빔 채소': {'당근': 0.3, '애호박': 0.4, '시금치': 0.3},
  '나물': {'시금치': 0.5, '무': 0.5},
  '구운 채소': {'애호박': 0.4, '새송이버섯': 0.3, '양파': 0.3},
};

/// 못 먹는 음식(S03-2 선택지)에 걸리는 이름. 싼 음식으로 바꿀 때 넣지 않는다
const _avoid = <String, List<String>>{
  '우유': ['그릭요거트', '무가당 플레인 요거트', '단백질 분말'],
  '달걀': ['달걀'],
  '땅콩': ['땅콩버터'],
  '견과류': ['아몬드', '호두'],
  '대두': ['두부'],
  '밀가루': ['통밀빵', '호밀빵'],
  '생선': ['연어구이', '고등어구이'],
  '토마토': ['샐러드 채소'],
};

/// 재료값(원). 가격표에 없는 재료면 null
double? foodCost(String name, int grams) {
  var won = 0.0;
  for (final e in (_parts[name] ?? {name: 1.0}).entries) {
    final price = foodPrices[e.key];
    if (price == null) return null;
    won += price * grams * e.value / 100;
  }
  return won;
}

/// 금액과, 가격을 몰라 빼고 더한 재료 이름
class MealCost {
  const MealCost(this.won, this.unknown);
  final double won;
  final Set<String> unknown;

  /// '약 2,300원'. 모르는 재료가 있으면 더 나올 수 있어 '이상'을 붙인다
  String get text {
    if (won == 0 && unknown.isNotEmpty) return '가격 준비 중';
    return '약 ${formatWon(won)}${unknown.isEmpty ? '' : ' 이상'}';
  }
}

MealCost costOf(Iterable<Meal> meals) {
  var won = 0.0;
  final unknown = <String>{};
  for (final f in meals.expand((m) => m.foods)) {
    final c = foodCost(f.name, f.grams);
    c == null ? unknown.add(f.name) : won += c;
  }
  return MealCost(won, unknown);
}

/// 100원 단위로 반올림한 '52,300원'
String formatWon(num won) => '${formatNumber((won / 100).round() * 100)}원';

/// 예산 창의 금액 버튼(원). 내 식단으로 맞출 수 있는 금액만 낮은 것부터 최대 세 개 (결정 d1223-1)
/// [least]는 가장 저렴하게 바꾼 금액, [full]은 바꾸지 않은 금액. 가격이 매일 조금씩 바뀌어도 맞게 가장 낮은 버튼은 5% 여유를 둔다
List<int> budgetChoices(double least, double full) {
  if (full <= 0) return const []; // 가격을 하나도 모르면 직접 적게 한다
  final low = (least * 1.05 / 10000).ceil(), high = (full / 10000).round();
  if (high <= low) return [low * 10000];
  return {low, ((low + high) / 2).round(), high}.map((v) => v * 10000).toList();
}

bool _canEat(String name, List<String> allergies, String note) =>
    !allergies.any((a) => _avoid[a]?.contains(name) ?? false) &&
    // 직접 적은 못 먹는 음식은 낱말이 겹치면 넣지 않는다
    !note.split(RegExp(r'[,\s·/]+')).any(
        (w) => w.isNotEmpty && [name, ...?_parts[name]?.keys].any((n) => n.contains(w) || w.contains(n)));

const snackTitle = '간식';

/// 예산에 드는 끼니. 간식을 빼기로 했으면 간식 값은 세지 않는다
Iterable<Meal> budgetMeals(Iterable<Meal> meals, {required bool snack}) => meals.where((m) => snack || m.title != snackTitle);

/// 일주일 재료값을 예산에 맞춘다. [week]는 요일(0~6)별 식단.
/// 넘으면 '없으면 →' 음식 가운데 많이 아끼는 것부터, 예산 안에 들어올 때까지만 바꾼다. 칼로리가 비슷한 음식이라 끼니 칼로리는 그대로 둔다
List<List<Meal>> fitToBudget(List<List<Meal>> week, int budget,
    {required bool snack, List<String> allergies = const [], String allergyNote = ''}) {
  // 같은 식단을 여러 요일에 쓰므로 음식 하나를 바꾸면 그 요일들이 함께 바뀐다
  final days = <Food, int>{};
  for (final f in week.expand((d) => budgetMeals(d, snack: snack)).expand((m) => m.foods)) {
    days[f] = (days[f] ?? 0) + 1;
  }
  final saving = <Food, double>{};
  for (final e in days.entries) {
    final f = e.key;
    final now = foodCost(f.name, f.grams), alt = foodCost(f.altName, f.altGrams);
    if (now != null && alt != null && alt < now && _canEat(f.altName, allergies, allergyNote)) saving[f] = (now - alt) * e.value;
  }
  var total = costOf(week.expand((d) => budgetMeals(d, snack: snack))).won;
  final swap = <Food>{};
  for (final e in saving.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) {
    if (total <= budget) break;
    swap.add(e.key);
    total -= e.value;
  }
  if (swap.isEmpty) return week;
  return [
    for (final d in week)
      [
        for (final m in d)
          Meal(m.title, m.kcal, [
            for (final f in m.foods) swap.contains(f) ? Food(f.altName, f.altGrams, f.name, f.grams, cheaper: true) : f,
          ]),
      ],
  ];
}

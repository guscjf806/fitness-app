import 'package:flutter/material.dart';

import '../data/food_calories.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// '먹었어요 > 직접 입력': 식단표와 다르게 먹었을 때 먹은 음식을 골라 칼로리를 센다 (사용자 요청 2026-12-28).
/// arguments: 끼니 이름
class MealEntryScreen extends StatefulWidget {
  const MealEntryScreen({super.key});

  @override
  State<MealEntryScreen> createState() => _MealEntryScreenState();
}

class _MealEntryScreenState extends State<MealEntryScreen> {
  String group = foodGroups.first;
  final search = TextEditingController();
  late String slot;
  List<EatenFood>? _foods;
  List<EatenFood> get foods => _foods!;
  bool changed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_foods != null) return;
    slot = (ModalRoute.of(context)?.settings.arguments as String?) ?? demo.todayMeals.first.title;
    _foods = [...?demo.eatenFoods[slot]];
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _add(EatenFood f) => setState(() {
        changed = true;
        // 이미 있으면 한 개 더
        final i = foods.indexWhere((x) => x.name == f.name && x.unit == f.unit && x.kcal == f.kcal);
        i < 0 ? foods.add(f) : foods[i] = foods[i].withCount(foods[i].count + 1);
      });

  /// 반 개씩 바꾸고, 0이 되면 뺀다
  void _step(int i, double by) => setState(() {
        changed = true;
        final n = foods[i].count + by;
        n <= 0 ? foods.removeAt(i) : foods[i] = foods[i].withCount(n);
      });

  /// 목록의 그 음식을 지금 몇 개 넣었는지. 없으면 null
  EatenFood? _picked(FoodKcal f) => foods.where((x) => x.name == f.name && x.unit == f.unit && x.kcal == f.kcal).firstOrNull;

  /// 넣은 음식의 양을 바꾸거나 빼는 창. 목록 위에 두면 음식을 넣을 때마다 목록이 밀려서 따로 연다 (리뷰 12/28 #1)
  void _editPicked() => showAppSheet<void>(
        context,
        maxHeightFactor: .7,
        builder: (sheet) => StatefulBuilder(builder: (_, redraw) {
          void step(int i, double by) {
            _step(i, by);
            foods.isEmpty ? Navigator.pop(sheet) : redraw(() {});
          }

          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetTitle('먹은 음식'),
            for (var i = 0; i < foods.length; i++) _EatenRow(foods[i], onMinus: () => step(i, -.5), onPlus: () => step(i, .5)),
            AppButton('다 골랐어요', onPressed: () => Navigator.pop(sheet)),
          ]);
        }),
      );

  Future<void> _addOwn() async {
    final f = await showDialog<EatenFood>(context: context, builder: (_) => _OwnFoodDialog(name: search.text.trim()));
    if (f == null || !mounted) return;
    search.clear();
    _add(f);
  }

  void _save() {
    if (foods.isEmpty) {
      toast(context, '먹은 음식을 하나 이상 골라 주세요');
      return;
    }
    demo.setEaten(slot, customAmount, foods: foods);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final searching = search.text.trim().isNotEmpty;
    final list = searching ? searchFoods(search.text) : [for (final f in foodCalories) if (f.group == group) f];
    return DiscardGuard(
      dirty: changed,
      title: '고른 음식을 버릴까요?',
      body: '나가면 고른 음식이 기록되지 않아요.',
      keepLabel: '계속 고르기',
      okLabel: '버리고 나가기',
      child: Scaffold(
        appBar: pageBar(context, '$slot 직접 입력'),
        body: TabBody(top: AppSpace.s, children: [
          TextField(
            controller: search,
            decoration: InputDecoration(
              hintText: '음식 찾기 (예: 김치찌개)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching
                  ? IconButton(tooltip: '지우기', icon: const Icon(Icons.close), onPressed: () => setState(search.clear))
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpace.m),
          if (!searching)
            ChipWrap([
              for (final g in foodGroups) SelectChip(g, selected: g == group, onSelected: (_) => setState(() => group = g)),
            ]),
          if (list.isEmpty) const Muted('목록에 없어요. 직접 넣어 주세요.', top: AppSpace.s),
          for (final f in list)
            LineRow(
              onTap: () => _add(EatenFood(f.name, f.unit, f.kcal)),
              left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                WordText(f.name, style: AppText.bodyStrong),
                Muted('${f.unit} · 약 ${kcalText(f.kcal)}', bottom: 0),
              ]),
              right: _AddMark(_picked(f)),
            ),
          AppButton('목록에 없는 음식 넣기', kind: ButtonKind.soft, onPressed: _addOwn),
          const Muted('칼로리는 양과 조리법에 따라 달라요.', top: AppSpace.s),
        ]),
        bottomNavigationBar: BottomActionBar(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // 목록을 내려도 무엇을 넣었는지 늘 보이게 (리뷰 12/28 #1)
            if (foods.isNotEmpty)
              InkWell(
                onTap: _editPicked,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(children: [
                    Expanded(
                      child: Text([for (final f in foods) '${f.name} ${f.countText}'].join(', '),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body),
                    ),
                    const SizedBox(width: AppSpace.s),
                    Text('양 바꾸기', style: AppText.bodyStrong.copyWith(color: AppColors.primaryDark)),
                  ]),
                ),
              ),
            AppButton(foods.isEmpty ? '저장' : '약 ${kcalText(eatenFoodsKcal(foods))}로 저장', top: 0, onPressed: _save),
          ]),
        ),
      ),
    );
  }
}

/// 목록 줄 오른쪽 표시: 안 넣었으면 +, 넣었으면 같은 크기 동그라미 안에 개수. 크기가 같아 줄이 움직이지 않는다 (리뷰 12/28 #1)
class _AddMark extends StatelessWidget {
  const _AddMark(this.food);
  final EatenFood? food;

  @override
  Widget build(BuildContext context) {
    final size = scaledIcon(context, 28, max: 44);
    final f = food;
    if (f == null) return Icon(Icons.add_circle_outline, semanticLabel: '넣기', color: AppColors.primaryDark, size: size);
    return Semantics(
      label: '${f.countText}개 넣음, 하나 더 넣기',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(AppSpace.xs),
        decoration: const BoxDecoration(color: AppColors.primaryDark, shape: BoxShape.circle),
        child: FittedBox(child: Text(f.countText, style: AppText.bodyStrong.copyWith(color: AppColors.surface))),
      ),
    );
  }
}

/// 고른 음식 한 줄: 이름·양·칼로리와 − + 버튼
class _EatenRow extends StatelessWidget {
  const _EatenRow(this.food, {required this.onMinus, required this.onPlus});
  final EatenFood food;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) => LineRow(
        rightBelowOnLargeText: true,
        left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          WordText(food.name, style: AppText.bodyStrong),
          Muted('${food.unit} · 약 ${kcalText(eatenFoodsKcal([food]))}', bottom: 0),
        ]),
        right: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: food.count <= .5 ? '${food.name} 빼기' : '${food.name} 줄이기',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(food.count <= .5 ? Icons.close : Icons.remove, color: AppColors.textSub, size: scaledIcon(context, 24, max: 40)),
            onPressed: onMinus,
          ),
          // 1 ↔ 1.5로 바뀌어도 − 버튼이 움직이지 않게 폭을 고정 (디자인 리뷰 12/28 #2)
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(32),
            child: Text(food.countText, textAlign: TextAlign.center, softWrap: false, style: AppText.bodyStrong),
          ),
          IconButton(
            tooltip: '${food.name} 늘리기',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.add, color: AppColors.primaryDark, size: scaledIcon(context, 24, max: 40)),
            onPressed: onPlus,
          ),
        ]),
      );
}

/// 목록에 없는 음식: 이름과 칼로리를 직접 적는다
class _OwnFoodDialog extends StatefulWidget {
  const _OwnFoodDialog({required this.name});
  final String name;

  @override
  State<_OwnFoodDialog> createState() => _OwnFoodDialogState();
}

class _OwnFoodDialogState extends State<_OwnFoodDialog> {
  late String name = widget.name;
  String kcal = '';

  int? get _kcal {
    final v = int.tryParse(kcal.trim());
    return v != null && v >= 1 && v <= 5000 ? v : null;
  }

  void _done() {
    final v = _kcal;
    if (v == null || name.trim().isEmpty) return;
    Navigator.pop(context, EatenFood(name.trim(), '직접 적음', v));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const WordText('목록에 없는 음식'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(
            initialValue: name,
            autofocus: name.isEmpty,
            decoration: const InputDecoration(labelText: '음식 이름'),
            onChanged: (v) => setState(() => name = v),
          ),
          const SizedBox(height: AppSpace.m),
          NumField(
            label: '칼로리',
            suffix: 'kcal',
            value: kcal,
            decimal: false,
            autofocus: name.isNotEmpty,
            error: kcal.isNotEmpty && _kcal == null ? '1에서 5,000 사이의 숫자로 적어 주세요' : null,
            onChanged: (v) => setState(() => kcal = v),
            onSubmitted: (_) => _done(),
          ),
          const Muted('포장지·메뉴판의 칼로리를 적어요.', top: AppSpace.s, bottom: 0),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('그만두기')),
          TextButton(onPressed: _kcal == null || name.trim().isEmpty ? null : _done, child: const Text('넣기')),
        ],
      );
}

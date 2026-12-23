/// 식단 탭의 '예산에 맞춰 짜기' 카드와 예산 묻는 창 (결정 d1215-1·2, docs/식비_예산_설계.md)
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../logic/meal_cost.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class BudgetCard extends StatelessWidget {
  /// const로 만들면 값이 바뀌어도 다시 그려지지 않아 일부러 const가 아니다
  // ignore: prefer_const_constructors_in_immutables
  BudgetCard({super.key});

  @override
  Widget build(BuildContext context) {
    // 아직 예시 식단이면 내 식단부터 만들게 한다
    if (demo.isGuest || demo.showsExamplePlan) return const SizedBox.shrink();
    final budget = demo.weeklyBudget;
    if (!demo.usesBudget || budget == null) {
      // 오늘 식단이 아래로 많이 밀리지 않게 납작한 카드로
      return AppCard(
        showArrow: true,
        onTap: () => showBudgetSheet(context),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('예산에 맞춰 짜기', style: AppText.bodyStrong),
          Muted('일주일 식비에 맞춰 더 저렴한 재료로 바꿔 드려요.', bottom: 0),
        ]),
      );
    }
    final cost = demo.weekCost;
    // 예산을 정한 뒤에도 납작하게. 자세한 안내는 창 안에 둔다 (디자인 리뷰 12/22 #1)
    return AppCard(
      showArrow: true,
      onTap: () => showBudgetSheet(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('일주일 재료값', style: AppText.bodyStrong),
        BigNumber(cost.text),
        Muted('예산 ${formatWon(budget)} · ${demo.budgetSnack ? '간식 포함' : '간식 빼고'}', bottom: 0),
        if (cost.won > budget)
          WordText('예산보다 약 ${formatWon(cost.won - budget)} 많아요', style: AppText.captionCaution)
        else if (cost.unknown.isEmpty)
          const Text('예산 안에 들어와요', style: AppText.captionAccent),
        if (cost.unknown.isNotEmpty) Muted('가격을 모르는 재료 ${cost.unknown.length}개는 뺐어요', bottom: 0),
      ]),
    );
  }
}

void showBudgetSheet(BuildContext context) => showAppSheet<void>(context, builder: (_) => _BudgetForm(parentContext: context));

class _BudgetForm extends StatefulWidget {
  const _BudgetForm({required this.parentContext});
  final BuildContext parentContext;

  @override
  State<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<_BudgetForm> {
  final bool editing = demo.weeklyBudget != null;
  late int? budget = demo.weeklyBudget;
  bool snack = demo.budgetSnack;
  late bool custom = editing && !demo.budgetChoicesFor(snack: snack).contains(budget);

  /// '직접 입력'을 눌렀을 때만 자판을 바로 연다
  bool typing = false;
  String eating = demo.budgetEating;
  String? error;

  /// 금액 고르는 부분. 오류가 나면 이 자리로 올려 보여 준다
  final _amount = GlobalKey();

  void _save() {
    final b = budget;
    if (b == null || b < AppConfig.minWeeklyBudget || b > AppConfig.maxWeeklyBudget) {
      setState(() => error = custom
          ? '${formatWon(AppConfig.minWeeklyBudget)}~${formatWon(AppConfig.maxWeeklyBudget)} 사이로 적어 주세요.'
          : '일주일 식비를 골라 주세요.');
      // 큰 글씨에서 오류 글이 창 위로 가려져 반응이 없는 것처럼 보이지 않게 (디자인 리뷰 12/23 #2)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _amount.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
      });
      return;
    }
    demo.update(() {
      demo.weeklyBudget = b;
      demo.budgetEating = eating;
      demo.budgetSnack = snack;
    });
    final messenger = ScaffoldMessenger.of(widget.parentContext);
    Navigator.pop(context);
    final cost = demo.weekCost;
    // 바꾼 음식이 있는지에 따라 알림을 나눈다 (디자인 리뷰 12/22 #5)
    final swapped = [for (var d = 0; d < 7; d++) ...demo.mealsOn(d)].expand((m) => m.foods).any((f) => f.cheaper);
    toastOn(
        messenger,
        switch ((swapped, cost.won > b)) {
          (false, false) => '지금 식단이 이미 예산 안에 들어와요',
          (false, true) => '더 저렴하게 바꿀 재료가 없어요',
          (true, true) => '가장 저렴한 재료로 바꿨어요',
          (true, false) => cost.unknown.isEmpty ? '일주일 ${formatWon(b)}에 맞춰 식단을 정리했어요' : '예산에 맞춰 봤어요. 가격을 모르는 재료는 뺐어요',
        });
  }

  @override
  Widget build(BuildContext context) {
    final b = budget;
    // 적는 중인 금액('6')에는 안내하지 않는다 (디자인 리뷰 12/23 #1)
    final valid = b != null && b >= AppConfig.minWeeklyBudget && b <= AppConfig.maxWeeklyBudget;
    final now = demo.weekCostWith(snack: snack), least = demo.minWeekCost(snack: snack);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle(editing ? '식비 예산 바꾸기' : '예산에 맞춰 짜기'),
      Column(key: _amount, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const FieldLabel('일주일에 식비로 얼마를 쓰고 싶으세요?'),
        // 어림잡아 고르지 않게 지금 금액과 가장 낮출 수 있는 금액을 먼저 보여 준다 (리뷰 12/23 #2)
        Muted(least < now.won
            ? '지금 식단은 일주일에 ${now.text}, 가장 저렴하게 바꾸면 약 ${formatWon(least)}이에요.'
            : '지금 식단은 일주일에 ${now.text}이에요. 더 저렴하게 바꿀 재료는 없어요.'),
        ChipWrap([
          for (final v in demo.budgetChoicesFor(snack: snack))
            SelectChip('${v ~/ 10000}만 원', selected: !custom && budget == v, onSelected: (_) => setState(() {
                  custom = false;
                  budget = v;
                  error = null;
                })),
          SelectChip('직접 입력', selected: custom, onSelected: (_) => setState(() {
                if (custom) return;
                custom = typing = true;
                budget = null;
                error = null;
              })),
        ]),
        if (custom) ...[
          const SizedBox(height: AppSpace.m),
          NumField(
            label: '일주일 식비',
            value: budget == null ? '' : '$budget',
            hint: '예: 60000',
            suffix: '원',
            decimal: false,
            autofocus: typing,
            error: error,
            onChanged: (v) => setState(() {
              budget = int.tryParse(v);
              error = null;
            }),
            onSubmitted: (_) => _save(),
          ),
        ] else if (error != null)
          Padding(padding: const EdgeInsets.only(top: AppSpace.s), child: WordText(error!, style: AppText.captionCaution)),
      ]),
      if (valid)
        Muted('하루 세 끼로 나누면 한 끼에 약 ${formatWon(b / 21)}이에요.', top: AppSpace.s, bottom: 0),
      // 고른 금액으로는 못 맞추는 것을 고르기 전에 알린다. 고르는 것은 막지 않는다 (디자인 리뷰 12/22 #2)
      if (valid && b < least)
        WordText('지금 식단은 가장 저렴한 재료로 바꿔도 일주일에 약 ${formatWon(least)}이 들어요.',
            style: AppText.captionCaution),
      const SizedBox(height: AppSpace.m),
      const FieldLabel('주로 어떻게 드세요?'),
      Seg(options: const ['집밥', '외식·배달', '섞어서'], value: eating, onChanged: (v) => setState(() => eating = v)),
      const FieldLabel('간식 값도 이 예산에 넣을까요?'),
      Seg(options: const ['예', '아니요'], value: snack ? '예' : '아니요', onChanged: (v) => setState(() {
            snack = v == '예';
            // 금액 버튼이 바뀌어도 고른 금액은 그대로 둔다. 버튼에 없으면 직접 입력 칸에 보인다 (결정 d1223-1)
            if (budget != null) custom = !demo.budgetChoicesFor(snack: snack).contains(budget);
            typing = false;
          })),
      // 카드에서 옮겨 온 안내 (디자인 리뷰 12/22 #1)
      if (eating != '집밥') const Muted('외식·배달 가격은 준비 중이라 지금은 모두 집에서 해 먹는 값으로 계산해요.', top: AppSpace.s, bottom: 0),
      if (demo.weekCost.unknown.isNotEmpty)
        Muted('가격을 아직 모르는 재료는 빼고 더해요: ${demo.weekCost.unknown.join(', ')}', top: AppSpace.s, bottom: 0),
      const Muted('먹는 양만큼 계산한 값이에요. 지역과 가게마다 다르고, 포장 단위로 사면 처음에는 더 들 수 있어요.', top: AppSpace.s, bottom: 0),
      AppButton('이 예산으로 맞추기', onPressed: _save),
      if (editing)
        AppButton('예산 맞춤 끄기', kind: ButtonKind.quiet, onPressed: () {
          final messenger = ScaffoldMessenger.of(widget.parentContext);
          final old = demo.weeklyBudget;
          Navigator.pop(context);
          demo.update(() => demo.weeklyBudget = null);
          toastOn(messenger, '예산 맞춤을 껐어요. 식단은 처음 재료로 돌아가요',
              actionLabel: '되돌리기', onAction: () => demo.update(() => demo.weeklyBudget = old));
        }),
    ]);
  }
}

/// '얼마나 먹었어요?' 창. 식단 탭과 식단 올리기가 같이 쓴다 (디자인 리뷰 12/17 #4)
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import 'common.dart';

/// 한 번 누르면 바로 '다 먹음'으로 기록한다. 양이 달랐으면 다시 눌러서 고친다.
/// 동그라미와 칼로리 고리가 움직여 알림은 띄우지 않는다
Future<void> logMeal(BuildContext context, String slot, int planKcal) async {
  if (demo.eatenMeals.contains(slot)) return pickMealAmount(context, slot, planKcal);
  demo.setEaten(slot, '다 먹음');
  HapticFeedback.lightImpact();
}

/// 먹은 양을 고르는 창. 이미 고른 끼니는 양을 바꾸거나 되돌릴 수 있다 (결정 d1112-2)
/// AI 답변 없이 기록만 한 끼니도 이 창으로 양을 골라 식단표 칼로리로 센다 (결정 d1212-1)
/// 식단표와 다르게 먹었으면 '직접 입력'으로 먹은 음식을 고른다 (사용자 요청 2026-12-28)
Future<void> pickMealAmount(BuildContext context, String slot, int planKcal) async {
  final eaten = demo.eatenMeals.contains(slot);
  final custom = eaten && demo.eatenAmount(slot) == customAmount;
  final foods = custom ? demo.eatenFoods[slot] : null;
  final messenger = ScaffoldMessenger.of(context);

  /// 하나하나 직접 넣은 음식이 잘못 누른 한 번에 사라지지 않게 되돌리기를 붙인다 (리뷰 12/28 #3)
  void offerUndo(String message) {
    if (foods == null) return;
    toastOn(messenger, message, actionLabel: '되돌리기', onAction: () => demo.setEaten(slot, customAmount, foods: foods));
  }

  final own = await showAppSheet<bool>(
    context,
    builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle('$slot, 얼마나 먹었어요?'),
      // 쉬운 말로, 고르기 전에 칼로리를 보여 준다 (리뷰 11/17 #6)
      for (final amount in AppConfig.mealAmountFactors.keys)
        AppButton('$amount · 약 ${formatNumber(amountKcal(planKcal, amount))} kcal',
            kind: eaten && demo.eatenAmount(slot) == amount ? ButtonKind.primary : ButtonKind.soft,
            selected: eaten && demo.eatenAmount(slot) == amount, onPressed: () {
          demo.setEaten(slot, amount);
          Navigator.pop(sheet);
          offerUndo('직접 넣은 음식 대신 \'$amount\'으로 바꿨어요');
        }),
      AppButton(custom ? '직접 입력 · 약 ${formatNumber(demo.eatenKcal(slot, planKcal))} kcal' : '다른 걸 먹었어요 · 직접 입력',
          kind: custom ? ButtonKind.primary : ButtonKind.soft, selected: custom, onPressed: () => Navigator.pop(sheet, true)),
      if (eaten)
        AppButton('안 먹은 걸로 되돌리기', kind: ButtonKind.quiet, onPressed: () {
          demo.clearEaten(slot);
          Navigator.pop(sheet);
          offerUndo('$slot 기록을 지웠어요');
        }),
    ]),
  );
  if (own == true && context.mounted) await Navigator.pushNamed(context, Routes.mealEntry, arguments: slot);
}

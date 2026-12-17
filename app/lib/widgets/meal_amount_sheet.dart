/// '얼마나 먹었어요?' 창. 식단 탭과 식단 올리기가 같이 쓴다 (디자인 리뷰 12/17 #4)
library;

import 'package:flutter/material.dart';

import '../config.dart';
import '../state/demo_state.dart';
import 'common.dart';

/// '먹었어요'를 누르면 먹은 양을 고른다. 이미 고른 끼니는 양을 바꾸거나 되돌릴 수 있다 (결정 d1112-2)
/// AI 답변 없이 기록만 한 끼니도 이 창으로 양을 골라 식단표 칼로리로 센다 (결정 d1212-1)
Future<void> pickMealAmount(BuildContext context, String slot, int planKcal) {
  final eaten = demo.eatenMeals.contains(slot);
  return showAppSheet<void>(
    context,
    builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle('$slot, 얼마나 먹었어요?'),
      // 쉬운 말로, 고르기 전에 칼로리를 보여 준다 (리뷰 11/17 #6)
      const Muted('고른 양에 맞춰 오늘 먹은 칼로리를 대략 계산해요.'),
      for (final amount in AppConfig.mealAmountFactors.keys)
        AppButton('$amount · 약 ${formatNumber(amountKcal(planKcal, amount))} kcal',
            kind: eaten && demo.eatenAmount(slot) == amount ? ButtonKind.primary : ButtonKind.soft,
            selected: eaten && demo.eatenAmount(slot) == amount, onPressed: () {
          demo.update(() {
            demo.eatenMeals.add(slot);
            demo.eatenAmounts[slot] = amount;
          });
          Navigator.pop(sheet);
        }),
      if (eaten)
        AppButton('안 먹은 걸로 되돌리기', kind: ButtonKind.quiet, onPressed: () {
          demo.update(() {
            demo.eatenMeals.remove(slot);
            demo.eatenAmounts.remove(slot);
          });
          Navigator.pop(sheet);
        }),
    ]),
  );
}

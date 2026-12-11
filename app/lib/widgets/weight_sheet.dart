import 'package:flutter/material.dart';

import '../screens/onboarding.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// '72,5' · ' 72.5 ' → 72.5. 숫자가 아니면 null
double? parseKg(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

/// 72.0 → '72', 72.5 → '72.5'
String formatKg(double kg) => kg == kg.roundToDouble() ? '${kg.round()}' : kg.toStringAsFixed(1);

/// 몸무게를 적고 칼로리가 조금만 바뀌었을 때 띄우는 알림 띠 문구
String weightSavedToast({required bool editing, required int before, required int after}) =>
    '${editing ? '이번 주 몸무게를 고쳤어요' : '이번 주 몸무게를 기록했어요'} · '
    '${before == after ? '목표 칼로리는 ${formatNumber(after)} kcal 그대로예요' : '목표 칼로리 ${formatNumber(before)} → ${formatNumber(after)} kcal'}';

/// 이번 주 몸무게 기록 (기획서 B4: 몸무게 재입력 → TDEE 재계산 → 식단·운동 루틴 재생성 제안).
/// 몸무게가 늘거나 줄었다고 칭찬·경고하지 않는다 (기획서 14번 원칙). 기록한 행동만 인정한다.
void showWeightSheet(BuildContext context) {
  showAppSheet<void>(context, builder: (_) => _WeightForm(parentContext: context));
}

class _WeightForm extends StatefulWidget {
  const _WeightForm({required this.parentContext});
  final BuildContext parentContext;

  @override
  State<_WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends State<_WeightForm> {
  (int before, int after)? saved;
  String? error;
  final editing = demo.weightLoggedThisWeek;

  /// 창이 닫히는 동안에도 입력 칸이 쓰므로 창과 함께 정리한다 (바로 닫고 알림 띠를 띄울 때, 사용자 요청 2026-12-10)
  final controller = TextEditingController(text: demo.weightLogs.isEmpty ? demo.weight : formatKg(demo.weightLogs.last.kg));

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _save() {
    // 일부 안드로이드 숫자 키패드는 소수점이 쉼표로 나온다. 쉼표는 점으로, 앞뒤 공백은 지우고 읽는다 (리뷰 12/11 #3)
    final kg = parseKg(controller.text);
    if (kg == null || kg < 30 || kg > 250) {
      setState(() => error = '30~250kg 사이로 입력해 주세요.');
      return;
    }
    final before = demo.tdee.target;
    final now = DateTime.now();
    demo.update(() {
      // 입력 글자 그대로가 아니라 정리한 숫자로 저장한다(' 72', '72.' 같은 값이 남지 않게)
      demo.weight = formatKg(kg);
      // 이번 주에 이미 적었으면 새 줄 대신 그 기록을 고친다 (사용자 요청 2026-12-07)
      if (editing) demo.weightLogs.removeLast();
      demo.weightLogs.add(WeightLog('${now.month}월 ${now.day}일', kg));
    });
    final after = demo.tdee.target;
    // 루틴을 새로 만들 만큼 바뀌지 않았으면 결과 창 없이 바로 닫고 알림 띠로 알린다. 누를 단계를 줄인다 (사용자 요청 2026-12-10)
    if ((after - before).abs() < 50) {
      final messenger = ScaffoldMessenger.of(widget.parentContext);
      Navigator.pop(context);
      toastOn(messenger, weightSavedToast(editing: editing, before: before, after: after));
      return;
    }
    setState(() => saved = (before, after));
  }

  @override
  Widget build(BuildContext context) {
    final result = saved;
    if (result != null) {
      // 여기는 칼로리가 크게 바뀌어 새 루틴을 권할 때만 온다
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetTitle(editing ? '이번 주 몸무게를 고쳤어요' : '이번 주 몸무게를 기록했어요'),
        const SizedBox(height: AppSpace.sPlus),
        Muted('목표 칼로리가 ${formatNumber(result.$1)} → ${formatNumber(result.$2)} kcal로 바뀌었어요.'),
        const Muted('지금 식단·운동 루틴은 바뀌기 전 칼로리로 만들었어요. 새로 만들면 바뀐 칼로리에 맞춰져요.'),
        AppButton('새 식단·운동 루틴 만들기', onPressed: () {
          Navigator.pop(context);
          openPlanMaker(widget.parentContext);
        }),
        AppButton('닫기', kind: ButtonKind.soft, onPressed: () => Navigator.pop(context)),
      ]);
    }
    final last = demo.weightLogs.isEmpty ? null : demo.weightLogs.last;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle(editing ? '이번 주 몸무게 고치기' : '이번 주 몸무게'),
      const SizedBox(height: AppSpace.xsPlus),
      Muted(last == null
          ? '일주일에 한 번, 같은 시간대(예: 아침 공복)에 재면 좋아요.'
          : editing
              ? '${last.date}에 적은 ${formatKg(last.kg)}kg을 고쳐요.'
              : '지난 기록: ${last.date} ${formatKg(last.kg)}kg'),
      TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: '몸무게 (kg)', errorText: error),
        onSubmitted: (_) => _save(),
      ),
      AppButton(editing ? '고치기' : '기록하기', onPressed: _save),
    ]);
  }
}

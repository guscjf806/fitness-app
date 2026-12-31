import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../logic/tdee.dart';
import '../screens/onboarding.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// '72,5' · ' 72.5 ' → 72.5. 숫자가 아니면 null
double? parseKg(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

bool _inRange(double? kg) => kg != null && kg >= minWeight && kg <= maxWeight;

/// 72.0 → '72', 72.5 → '72.5'
String formatKg(double kg) => kg == kg.roundToDouble() ? '${kg.round()}' : kg.toStringAsFixed(1);

/// 몸무게를 적어 목표 칼로리가 조금 바뀌었을 때의 알림. 그대로면 null이라 띄우지 않는다
String? weightSavedToast({required int before, required int after}) =>
    before == after ? null : '목표 칼로리 ${formatNumber(before)} → ${formatNumber(after)} kcal';

/// 이번 주 몸무게 기록 (기획서 B4: 몸무게 재입력 → TDEE 재계산 → 식단·운동 루틴 재생성 제안).
/// 몸무게가 늘거나 줄었다고 칭찬·경고하지 않는다 (기획서 14번 원칙). 기록한 행동만 인정한다.
///
/// [log]를 주면 그 기록을 고치거나 지운다 (리뷰 12/25 #2)
Future<void> showWeightSheet(BuildContext context, {WeightLog? log}) =>
    showAppSheet<void>(context, builder: (_) => _WeightForm(parentContext: context, log: log));

class _WeightForm extends StatefulWidget {
  const _WeightForm({required this.parentContext, this.log});
  final BuildContext parentContext;
  final WeightLog? log;

  @override
  State<_WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends State<_WeightForm> {
  (int before, int after)? saved;
  String? error;
  late final bool editing = widget.log != null || demo.weightLoggedThisWeek;

  /// 고칠 기록. 새로 적을 때는 null
  late final WeightLog? target = widget.log ?? (editing ? demo.weightLogs.last : null);

  /// 가장 최근 기록을 고칠 때만 지금 몸무게와 목표 칼로리가 바뀐다
  late final bool latest = target == null || identical(target, demo.weightLogs.last);
  late final String what = widget.log == null ? '이번 주 몸무게' : '${widget.log!.date} 몸무게';

  /// 창이 닫히는 동안에도 입력 칸이 쓰므로 창과 함께 정리한다 (바로 닫고 알림 띠를 띄울 때, 사용자 요청 2026-12-10)
  late final controller = TextEditingController(text: demo.weightLogs.isEmpty ? demo.weight : formatKg((widget.log ?? demo.weightLogs.last).kg));

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _save() {
    // 일부 안드로이드 숫자 키패드는 소수점이 쉼표로 나온다. 쉼표는 점으로, 앞뒤 공백은 지우고 읽는다 (리뷰 12/11 #3)
    final kg = parseKg(controller.text);
    if (kg == null || !_inRange(kg)) {
      setState(() => error = '${formatKg(minWeight)}~${formatKg(maxWeight)}kg 사이로 입력해 주세요.');
      return;
    }
    final before = demo.tdee.target;
    if (!latest) {
      demo.update(() => demo.weightLogs[demo.weightLogs.indexOf(target!)] = WeightLog(target!.day, kg));
      Navigator.pop(context);
      return;
    }
    demo.update(() {
      // 입력 글자 그대로가 아니라 정리한 숫자로 저장한다(' 72', '72.' 같은 값이 남지 않게)
      demo.weight = formatKg(kg);
      // 이번 주에 이미 적었으면 새 줄 대신 그 기록을 고친다 (사용자 요청 2026-12-07)
      if (editing) demo.weightLogs.removeLast();
      // 그래프에서 고른 기록은 적은 날짜를 그대로 둔다
      demo.weightLogs.add(WeightLog(widget.log?.day ?? demo.today, kg));
    });
    final after = demo.tdee.target;
    // 루틴을 새로 만들 만큼 바뀌지 않았으면 결과 창 없이 바로 닫고 알림 띠로 알린다. 누를 단계를 줄인다 (사용자 요청 2026-12-10)
    if ((after - before).abs() < AppConfig.replanKcalGap) {
      final messenger = ScaffoldMessenger.of(widget.parentContext);
      Navigator.pop(context);
      if (weightSavedToast(before: before, after: after) case final text?) toastOn(messenger, text);
      return;
    }
    setState(() => saved = (before, after));
  }

  void _delete() {
    final messenger = ScaffoldMessenger.of(widget.parentContext);
    // 지우고 나면 가장 최근 기록이 바뀌므로 먼저 확인해 둔다
    final logs = [...demo.weightLogs], weight = demo.weight, wasLatest = latest;
    demo.update(() {
      demo.weightLogs.remove(target);
      // 가장 최근 기록을 지우면 그 앞 기록이 지금 몸무게가 된다
      if (wasLatest && demo.weightLogs.isNotEmpty) demo.weight = formatKg(demo.weightLogs.last.kg);
    });
    Navigator.pop(context);
    toastOn(messenger, '$what를 지웠어요', actionLabel: '되돌리기', onAction: () => demo.update(() {
          demo.weightLogs = logs;
          demo.weight = weight;
        }));
  }

  /// 창을 열 때 적힌 몸무게가 없었는지
  late final bool _empty = parseKg(controller.text) == null;

  Widget _stepButton(double step) => FilledButton(
        style: AppButtonStyle.soft(minimumSize: const Size(0, 48)).copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero)),
        onPressed: () {
          final now = parseKg(controller.text);
          if (now == null) return;
          HapticFeedback.selectionClick();
          setState(() {
            error = null;
            controller.text = formatKg(((now + step).clamp(minWeight, maxWeight) * 10).round() / 10);
          });
        },
        child: FittedBox(fit: BoxFit.scaleDown, child: Text('${step > 0 ? '+' : '−'}${step.abs()}')),
      );

  @override
  Widget build(BuildContext context) {
    final result = saved;
    if (result != null) {
      // 여기는 칼로리가 크게 바뀌어 새 루틴을 권할 때만 온다
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetTitle(editing ? '$what를 고쳤어요' : '이번 주 몸무게를 기록했어요'),
        Muted('목표 칼로리가 ${formatNumber(result.$1)} → ${formatNumber(result.$2)} kcal로 바뀌었어요.'),
        const Muted('새로 만들면 바뀐 칼로리에 맞춰져요.'),
        AppButton('새 식단·운동 루틴 만들기', onPressed: () {
          Navigator.pop(context);
          openPlanMaker(widget.parentContext);
        }),
        AppButton('닫기', kind: ButtonKind.soft, onPressed: () => Navigator.pop(context)),
      ]);
    }
    final last = target ?? demo.weightLogs.lastOrNull;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle(editing ? '$what 고치기' : '이번 주 몸무게'),
      if (!editing) Muted(last == null
          ? '매주 아침 공복에 재면 좋아요.'
          : '지난 기록: ${last.date} ${formatKg(last.kg)}kg'),
      TextField(
        controller: controller,
        // 지난번과 조금만 다르니 키보드 대신 아래 버튼으로 맞춘다. 숫자를 누르면 직접 적는다
        autofocus: _empty,
        onChanged: (_) => setState(() => error = null),
        textAlign: TextAlign.center,
        style: AppText.bigNumber.copyWith(color: AppColors.primaryDark),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: '몸무게 (kg)', error: fieldError(error)),
        onSubmitted: (_) => _save(),
      ),
      // 맞출 숫자가 있을 때만. 적는 중인 '7'에서 누르면 30으로 튀지 않게 (디자인 리뷰 12/31 #1)
      if (_inRange(parseKg(controller.text))) ...[
      const SizedBox(height: AppSpace.s),
      Row(children: [
        for (final (i, step) in const [-0.5, -0.1, 0.1, 0.5].indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.s),
          Expanded(child: _stepButton(step)),
        ],
      ]),
      ],
      AppButton(editing ? '고치기' : '기록하기', onPressed: _save),
      if (widget.log != null) Center(child: DangerTextButton('이 기록 지우기', onPressed: _delete)),
    ]);
  }
}

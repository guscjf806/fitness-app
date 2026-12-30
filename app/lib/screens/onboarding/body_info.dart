import 'package:flutter/material.dart';

import '../../logic/tdee.dart';
import '../../routes.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'setup_page.dart';

/// S02 몸 정보 입력
class BodyInfoScreen extends StatefulWidget {
  const BodyInfoScreen({super.key});

  @override
  State<BodyInfoScreen> createState() => _BodyInfoScreenState();
}

class _BodyInfoScreenState extends State<BodyInfoScreen> {
  /// [다음]을 한 번 누른 뒤부터 칸 아래에 안내를 보여 준다
  /// 이미 계산한 값이 잘못돼 다시 온 것이면 처음부터 보여 준다 (리뷰 12/27 #1)
  bool tried = demo.calorieCalculated && demo.bodyErrors.isNotEmpty;
  final openedWeight = demo.weight;

  bool _valid() {
    final errors = demo.bodyErrors;
    if (errors.isNotEmpty) {
      setState(() => tried = true);
      toast(context, errors['age'] == underAgeError ? '$underAgeError.' : '입력한 값을 확인해 주세요.');
      return false;
    }
    demo.update(() => demo.syncWeightLog(openedWeight)); // 입력한 숫자를 기기에 저장
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final errors = tried ? demo.bodyErrors : const <String, String>{};
    return SetupPage(title: '몸 정보', step: 1, canSave: _valid, isValid: () => demo.bodyErrors.isEmpty, onNext: () => Navigator.pushNamed(context, Routes.condition), children: [
      // 로그인 전에 넣은 정보가 어디에 있는지 알린다 (결정 d1029-local-notice)
      if (demo.isGuest) const Muted('로그인하기 전에는 이 폰에만 저장돼요.'),
      const FieldLabel('성별'),
      Seg(options: const ['남', '여'], value: demo.sex, onChanged: (v) => demo.update(() => demo.sex = v)),
      if (errors['sex'] != null) Padding(padding: const EdgeInsets.only(bottom: AppSpace.m), child: fieldError(errors['sex'])) else const SizedBox(height: AppSpace.m),
      // 폰에서 라벨이 잘리지 않게 한 줄에 한 칸씩 (리뷰 10/29 #2)
      NumField(label: '키 (cm)', hint: '예: 165', showHint: true, value: demo.height, error: errors['height'], onChanged: (v) => demo.update(() => demo.height = v)),
      const SizedBox(height: AppSpace.m),
      NumField(label: '나이 (만)', hint: '예: 35', showHint: true, value: demo.age, error: errors['age'], onChanged: (v) => demo.update(() => demo.age = v)),
      // 놓치면 안 되는 안내는 큰 경고 상자로, 나이 칸 바로 아래에 (리뷰 10/29 #6, 디자인 리뷰 11/05 #5)
      if (errors['age'] == underAgeError)
        const WarningBox('만 $minAge세 미만은 이용할 수 없어요. 생일이 지났는지 만 나이로 확인해 주세요.'),
      const SizedBox(height: AppSpace.m),
      NumField(label: '몸무게 (kg)', hint: '예: 60', showHint: true, value: demo.weight, error: errors['weight'], onChanged: (v) => demo.update(() => demo.weight = v)),
      const SizedBox(height: AppSpace.m),
      _OptionalField(
        label: '근육량 (kg, 선택)',
        hint: '예: 25',
        value: demo.muscle,
        unknown: demo.muscleUnknown,
        error: errors['muscle'],
        onChanged: (v) => demo.update(() => demo.muscle = v),
        onUnknown: () => demo.update(() => demo.muscleUnknown = !demo.muscleUnknown),
      ),
      // 설명 → 단위 → 칸을 한 질문으로 묶는다 (디자인 리뷰 12/02-2 #3)
      const FieldLabel('체지방', sub: '인바디 결과지의 단위로 골라 주세요.'),
      // 인바디 결과지에 따라 kg이나 %로 적는다 (결정 d1029-bodyfat-unit)
      if (!demo.bodyFatUnknown) ...[
        Seg(options: const ['kg', '%'], value: demo.bodyFatUnit, onChanged: (v) => demo.update(() => demo.bodyFatUnit = v)),
      ],
      // 테두리 위에 놓인 칸 이름이 위 버튼이나 설명에 닿지 않게. 성별 아래도 같다 (디자인 리뷰 12/27 #5)
      const SizedBox(height: AppSpace.m),
      _OptionalField(
        label: demo.bodyFatUnit == '%' ? '체지방률 (%, 선택)' : '체지방량 (kg, 선택)',
        hint: demo.bodyFatUnit == '%' ? '예: 25' : '예: 15',
        value: demo.bodyFat,
        unknown: demo.bodyFatUnknown,
        error: errors['bodyFat'],
        onChanged: (v) => demo.update(() => demo.bodyFat = v),
        onUnknown: () => demo.update(() => demo.bodyFatUnknown = !demo.bodyFatUnknown),
      ),
      const FieldLabel('목표'),
      Seg(options: const ['감량', '유지', '증량'], value: demo.goal, onChanged: (v) => demo.update(() => demo.goal = v)),
    ]);
  }
}

class _OptionalField extends StatelessWidget {
  const _OptionalField({required this.label, required this.hint, required this.value, required this.unknown, required this.onChanged, required this.onUnknown, this.error});
  final String label;

  /// 키·나이 칸과 같은 모양으로 보이는 흐린 예시. '잘 모르겠음'이면 숨긴다 (디자인 리뷰 12/27 #5)
  final String hint;
  final String? error;
  final String value;
  final bool unknown;
  final ValueChanged<String> onChanged;
  final VoidCallback onUnknown;

  @override
  Widget build(BuildContext context) {
    final field = NumField(
        key: ValueKey('$label$unknown'),
        label: label,
        hint: unknown ? null : hint,
        showHint: true,
        value: unknown ? '' : value,
        enabled: !unknown,
        error: unknown ? null : error,
        onChanged: onChanged);
    final chip = SelectChip('잘 모르겠음', selected: unknown, onSelected: (_) => onUnknown());
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      // 아주 큰 글씨에서는 칸 이름이 잘리지 않게 칩을 아래 줄로 (디자인 리뷰 12/02-2 #1)
      child: isLargeText(context)
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [field, const SizedBox(height: AppSpace.xs), chip])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: field),
              const SizedBox(width: AppSpace.s),
              chip,
            ]),
    );
  }
}

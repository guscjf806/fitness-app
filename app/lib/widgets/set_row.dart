import 'package:flutter/material.dart';

import '../state/workout_session.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// 세트 한 줄: 무게(kg) / 횟수(회 또는 초) / 완료 체크
class SetRow extends StatelessWidget {
  const SetRow({
    super.key,
    required this.number,
    required this.entry,
    required this.unit,
    required this.bodyweight,
    required this.onToggle,
    required this.onKg,
    required this.onReps,
    required this.onLeave,
    this.problem,
    required this.keepKg,
  });
  final int number;
  final SetEntry entry;
  final String unit;
  final bool bodyweight;
  final VoidCallback onToggle;
  final ValueChanged<String> onKg;
  final ValueChanged<String> onReps;

  /// 숫자 칸에서 나갈 때
  final VoidCallback onLeave;

  /// 숫자가 이상해 완료하지 못했을 때 그 칸을 빨갛게 하고 아래에 보일 말
  final String? problem;

  /// 무게 칸을 누를 때 부른다. 돌려받은 함수를 부르면 아래 세트까지 누르기 전 무게로 돌아간다
  final VoidCallback Function() keepKg;

  @override
  Widget build(BuildContext context) {
    // 폭을 숫자로 고정하지 않아서 큰 글씨·좁은 폰에서도 줄이 넘치지 않게 (디자인 리뷰 10/30 #3)
    Widget field(String value, String suffix, ValueChanged<String> onChanged, VoidCallback Function() keep, {bool suggested = false, bool wrong = false}) =>
        Expanded(child: _NumCell(value: value, suffix: suffix, onChanged: onChanged, keep: keep, suggested: suggested, wrong: problem != null && wrong, onLeave: onLeave));
    // '1세트'와 '10세트'의 칸 시작 위치가 맞게 글씨 크기에 비례한 고정 폭 (디자인 리뷰 11/07 #2)
    final scaler = MediaQuery.textScalerOf(context);
    final label = Text('$number세트', softWrap: false, style: AppText.bodyStrong);
    final check = IconButton(
      tooltip: '$number세트 완료',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: onToggle,
      icon: PopIn(
        on: entry.done,
        child: Icon(entry.done ? Icons.check_circle : Icons.check_circle_outline,
            color: entry.done ? AppColors.primary : AppColors.textSub, size: scaledIcon(context, 30, max: 44)),
      ),
    );
    final fields = <Widget>[
      if (bodyweight)
        const Expanded(child: Muted('맨몸', bottom: 0, align: TextAlign.center))
      else
        field(entry.kg, 'kg', onKg, keepKg, suggested: entry.suggested && !entry.done, wrong: entry.badKg), // 완료한 세트는 이번 기록이다 (디자인 리뷰 12/31 #3)
      const Padding(padding: EdgeInsets.symmetric(horizontal: AppSpace.xs), child: Text('/')),
      field(entry.reps, unit, onReps, () {
        final before = entry.reps;
        return () => onReps(before);
      }, wrong: entry.badReps),
    ];
    return AnimatedContainer(
      duration: motionTime(context, 200),
      margin: const EdgeInsets.only(bottom: AppSpace.s),
      // 체크 버튼에 이미 여백이 있어 오른쪽은 좁게. 그려진 모양은 양쪽이 같다
      padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.xs, AppSpace.s),
      decoration: BoxDecoration(
        color: entry.done ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.box),
        border: Border.all(color: entry.done ? AppColors.primary : Colors.transparent),
      ),
      // 아주 큰 글씨에서는 한 줄에 다 넣으면 숫자가 잘려서 두 줄로 나눈다
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (isLargeText(context)) ...[
          Row(children: [Expanded(child: label), check]),
          Row(children: fields),
        ] else
          Row(children: [
            SizedBox(width: scaler.scale(48), child: label),
            const SizedBox(width: AppSpace.s),
            ...fields,
            const SizedBox(width: AppSpace.xs),
            check,
          ]),
        if (problem case final text?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Semantics(liveRegion: true, child: WordText(text, style: AppText.caption.copyWith(color: AppColors.warningText))),
          ),
      ]),
    );
  }
}

final _wrongBorder = OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.small), borderSide: const BorderSide(color: AppColors.warning));

/// 숫자 칸. 다른 세트에서 값이 채워지면(무게 복사) 이 칸도 따라 바뀐다. 입력 중인 칸은 건드리지 않는다.
/// 누르면 숫자와 단위가 사라지고 커서만 남는다. 아무것도 안 적었거나 적었다 지우고 나가면 원래 숫자가 돌아온다 (사용자 요청 2026-12-28, 리뷰 12/28 #4)
class _NumCell extends StatefulWidget {
  const _NumCell({required this.value, required this.suffix, required this.onChanged, required this.keep, required this.onLeave, this.suggested = false, this.wrong = false});
  final String value;
  final String suffix;
  final ValueChanged<String> onChanged;
  final bool suggested;
  final bool wrong;
  final VoidCallback onLeave;

  /// 칸을 누를 때 지금 값을 기억하고, 되돌리는 함수를 준다
  final VoidCallback Function() keep;

  @override
  State<_NumCell> createState() => _NumCellState();
}

class _NumCellState extends State<_NumCell> {
  late final controller = TextEditingController(text: widget.value);
  final focus = FocusNode();

  /// 누르기 전 값과, 그 값으로 되돌리는 함수
  String before = '';
  VoidCallback? restore;

  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() {
          if (focus.hasFocus) {
            before = controller.text;
            restore = widget.keep();
            controller.clear();
            return;
          }
          if (controller.text.trim().isEmpty) {
            controller.text = before;
            restore?.call();
          }
          widget.onLeave();
        }));
  }

  @override
  void didUpdateWidget(_NumCell old) {
    super.didUpdateWidget(old);
    if (!focus.hasFocus && controller.text != widget.value) controller.text = widget.value;
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        focusNode: focus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: widget.suggested ? const TextStyle(color: AppColors.textSub) : null,
        decoration: InputDecoration(
            suffixText: focus.hasFocus ? null : widget.suffix,
            hintText: focus.hasFocus ? null : widget.suffix,
            isDense: true,
            enabledBorder: widget.wrong ? _wrongBorder : null,
            focusedBorder: widget.wrong ? _wrongBorder : null,
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.l)),
        // 빈칸인 채로 완료 체크나 다른 곳을 누르면 바로 원래 숫자가 보이게
        onTapOutside: (_) => focus.unfocus(),
        onChanged: widget.onChanged,
      );
}

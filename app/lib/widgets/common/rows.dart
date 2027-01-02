/// 공용 부품: 한 줄 목록(LineRow, SwitchRow)과 입력 칸·진행 막대
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

/// 켜고 끄는 스위치가 있는 줄. 스위치 색은 테마(switchTheme)에서 정한다 (디자인 리뷰 11/02 #2)
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, this.subtitle, required this.value, required this.onChanged});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => LineRow(
        left: subtitle == null ? WordText(title) : TitleNote(title, subtitle!),
        hasControl: true,
        // 스위치 바깥 여백을 없애 화살표·글자와 오른쪽 끝선을 맞춘다
        right: Switch(value: value, onChanged: onChanged, padding: EdgeInsets.zero),
      );
}

/// 쉬기 모드 스위치. 내 정보와 내 기록이 같은 문구·안내를 쓴다 (리뷰 11/03 #3)
class RestModeSwitch extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  RestModeSwitch({super.key});

  @override
  Widget build(BuildContext context) => SwitchRow(
        title: '쉬기 모드',
        subtitle: '아플 때 켜요. 기록은 유지, 알림은 멈춤 · 최대\u00A0${AppConfig.restModeMaxDays}일',
        value: demo.restMode,
        onChanged: demo.setRestMode,
      );
}

/// 이름과 회색 글을 한 줄에. 글자가 크면(1.3배 이상, LineRow와 같은 기준) 회색 글을 아래 줄 왼쪽으로 내려
/// 좁은 칸에서 꺾이지 않게 한다 (디자인 리뷰 11/30 #3, 12/08 #4). 연속 기록 줄과 선생님 홈 미션 줄이 같이 쓴다
class NameNoteRow extends StatelessWidget {
  const NameNoteRow({super.key, required this.name, required this.note, this.gap = AppSpace.s, this.noteAlign});
  final Widget name;
  final String note;
  final double gap;

  /// 한 줄일 때 회색 글 정렬. 아래로 내려가면 늘 왼쪽
  final TextAlign? noteAlign;

  @override
  Widget build(BuildContext context) {
    if (note.isEmpty) return name;
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.3) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, Muted(note, bottom: 0)]);
    }
    return Row(children: [
      name,
      SizedBox(width: gap),
      Expanded(child: Muted(note, bottom: 0, align: noteAlign)),
    ]);
  }
}

/// 누르면 다른 화면이 열린다는 오른쪽 화살표. 목록 줄·카드가 같은 크기와 색을 쓴다
class RowArrow extends StatelessWidget {
  const RowArrow({super.key});

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.chevron_right, size: scaledIcon(context, 20, max: 32), color: AppColors.textSub);
}

/// 제목 한 줄 + 아래 회색 설명. LineRow의 왼쪽 칸에 쓴다. [strong]이면 제목을 굵게
class TitleNote extends StatelessWidget {
  const TitleNote(this.title, this.note, {super.key, this.strong = false});
  final String title;
  final String note;
  final bool strong;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WordText(title, style: strong ? AppText.bodyStrong : null),
        Muted(note, bottom: 0),
      ]);
}

/// 앞에 그림(운동 그림·끼니 아이콘·체크 동그라미)이 있는 줄의 왼쪽 칸. 그림과 글 사이를 어디서나 같게
class LeadRow extends StatelessWidget {
  const LeadRow(this.lead, this.child, {super.key});
  final Widget lead;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Row(children: [lead, const SizedBox(width: AppSpace.m), Expanded(child: child)]);
}

/// 줄에서 누르는 체크 동그라미. 누르는 자리는 48px, 동그라미는 줄 끝선에 붙는다
class CheckButton extends StatelessWidget {
  const CheckButton(this.on, {super.key, required this.onPressed, this.tooltip, this.alignment = Alignment.centerRight});
  final bool on;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        alignment: alignment,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: CheckCircle(on),
      );
}

/// 아래 구분선이 있는 한 줄
class LineRow extends StatelessWidget {
  const LineRow({super.key, required this.left, this.right, this.onTap, this.showArrow = false, this.rightBelowOnLargeText = false, this.hasControl = false});
  final Widget left;
  final Widget? right;
  final VoidCallback? onTap;

  /// 오른쪽 끝에 누를 수 있다는 화살표를 붙인다 (디자인 리뷰 10/29 #3)
  final bool showArrow;

  /// 글자가 크면(1.3배 이상) 오른쪽 글을 왼쪽 글 아래 줄로 내린다. 왼쪽 이름이 좁아져 쪼개지지 않게 (디자인 리뷰 11/06 #2)
  final bool rightBelowOnLargeText;

  /// 스위치·동그라미처럼 높이 48짜리 누르는 것이 든 줄. 그만큼 위아래 여백을 줄여 다른 줄과 높이를 맞춘다
  final bool hasControl;

  @override
  Widget build(BuildContext context) {
    final below = rightBelowOnLargeText && right != null && MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return InkWell(
      onTap: onTap,
      child: Container(
        // 글자 한 줄이어도 누르는 자리가 48px 이상 되게 (디자인 리뷰 11/04 #5)
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.symmetric(vertical: hasControl ? AppSpace.xs : AppSpace.m),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line))),
        child: Row(
          children: [
            Expanded(
              child: below
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [left, const SizedBox(height: AppSpace.xs), right!])
                  : left,
            ),
            if (right != null && !below) ...[const SizedBox(width: AppSpace.m), right!],
            if (showArrow) ...[
              const SizedBox(width: AppSpace.xs),
              const RowArrow(),
            ],
          ],
        ),
      ),
    );
  }
}

/// 입력 칸 아래 오류 글. 큰 글씨에서 단어 중간에 줄이 바뀌지 않게 `errorText:` 대신 `error:`에 넣는다 (디자인 리뷰 12/23 #3)
/// `error:`에는 테마의 errorStyle이 적용되지 않아 크기와 색을 직접 넣는다
Widget? fieldError(String? text, {TextStyle style = AppText.small}) =>
    text == null
        ? null
        // 바로 아래 칸의 오류로 보이지 않게 띄운다 (디자인 리뷰 12/27 #3)
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.m),
            child: WordText(text, style: style.copyWith(color: AppColors.warningText)),
          );

/// 숫자 입력칸
class NumField extends StatelessWidget {
  const NumField({super.key, required this.label, required this.value, required this.onChanged, this.hint, this.showHint = false, this.error, this.enabled = true, this.decimal = true, this.suffix, this.autofocus = false, this.onSubmitted});
  final String label;
  final String value;
  final String? hint;

  /// 빈칸일 때 누르기 전에도 흐린 예시를 보여 줄지 (리뷰 12/26 #3)
  final bool showHint;
  final String? error;
  final bool enabled;

  /// 소수점을 받을지. 횟수·세트처럼 정수만 받는 칸은 false (리뷰 11/06 #2)
  final bool decimal;

  /// 칸 안쪽 오른쪽의 단위. 좁은 칸에서 라벨이 잘리지 않게 라벨과 나눈다 (디자인 리뷰 11/06 #4)
  final String? suffix;
  final ValueChanged<String> onChanged;

  /// 창이 열리자마자 키보드를 띄울지, 키보드 완료 버튼을 누를 때 할 일 (디자인 리뷰 11/12 #5)
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      enabled: enabled,
      autofocus: autofocus,
      onFieldSubmitted: onSubmitted,
      keyboardType: decimal ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
      inputFormatters: decimal ? null : [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        floatingLabelBehavior: showHint ? FloatingLabelBehavior.always : null,
        error: fieldError(error),
        // suffixText는 비었을 때 안 보여서 늘 보이는 작은 글자로 (디자인 리뷰 11/07 #5)
        suffixIcon: suffix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: AppSpace.s),
                child: Text(suffix!, style: AppText.smallSub),
              ),
        suffixIconConstraints: const BoxConstraints(),
      ),
      onChanged: onChanged,
    );
  }
}

/// 숫자가 바뀌면 굴러가듯 올라가거나 내려간다
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.value, {super.key, required this.builder});
  final int value;
  final Widget Function(int) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
        tween: IntTween(end: value),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => builder(v),
      );
}

/// 화면에 들어올 때 0에서 1로 한 번 차오른다. 그래프가 자라나는 데 쓴다
class GrowIn extends StatefulWidget {
  const GrowIn({super.key, required this.builder});
  final Widget Function(double) builder;

  @override
  State<GrowIn> createState() => _GrowInState();
}

class _GrowInState extends State<GrowIn> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final _eased = CurvedAnimation(parent: _motion, curve: Curves.easeOutCubic);
  ScrollPosition? _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
      return;
    }
    if (_motion.value > 0) return;
    _scroll?.removeListener(_later);
    _scroll = Scrollable.maybeOf(context)?.position;
    _scroll?.addListener(_later);
    _later();
  }

  @override
  void didUpdateWidget(GrowIn old) {
    super.didUpdateWidget(old);
    if (_motion.value == 0) _later();
  }

  /// 스크롤 알림은 자리를 다시 잡기 전에 온다. 다 그린 뒤의 자리로 본다
  void _later() => WidgetsBinding.instance.addPostFrameCallback((_) => _check());

  /// 목록은 화면 아래 내용도 미리 만들어 둔다. 실제로 보일 때 시작해야 움직임을 볼 수 있다
  void _check() {
    if (!mounted || _motion.value > 0 || _motion.isAnimating) return;
    final box = context.findRenderObject() as RenderBox?;
    final view = Scrollable.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return;
    if (view != null && box.localToGlobal(Offset(0, box.size.height / 2), ancestor: view).dy > view.size.height) return;
    _scroll?.removeListener(_later);
    _motion.forward();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_later);
    _eased.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _eased, builder: (_, _) => widget.builder(_eased.value));
}

/// 동그란 진행 막대. 값이 바뀌면 차오른다. 가운데에 [child]를 둔다
class ProgressRing extends StatelessWidget {
  const ProgressRing(this.value, {super.key, required this.size, this.stroke = 8, this.color = AppColors.primary, required this.child});
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, v, inner) => SizedBox.square(
          dimension: size,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: stroke,
                strokeAlign: BorderSide.strokeAlignInside,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: AppColors.track,
              ),
            ),
            inner!,
          ]),
        ),
        child: child,
      );
}

class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.small),
          child: GrowIn(builder: (t) => LinearProgressIndicator(
            value: value.clamp(0, 1) * t,
            minHeight: 8,
            color: AppColors.primary,
            backgroundColor: AppColors.track,
          )),
        ),
      );
}

/// 누르면 고르는 창이 뜨는 입력 칸 (종목, 수업 날짜 등) (디자인 리뷰 11/08 #5)
class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.label, required this.child, required this.icon, required this.onTap});
  final String label;
  final Widget child;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.small),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(labelText: label),
          child: Row(children: [Expanded(child: child), icon]),
        ),
      );
}

/// 슈퍼세트·트라이세트 묶음. 어디서 끝나는지 보이게 상자 하나로 감싼다 (디자인 리뷰 12/29 #2, 12/30 #4)
class SuperSetGroup extends StatelessWidget {
  const SuperSetGroup(this.label, {super.key, required this.children, this.inCard = false});
  final String label;
  final List<Widget> children;

  /// 이미 회색 카드 안이면 흰 바탕과 테두리로 구분한다
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Muted(label, bottom: 0), ...children]);
    if (!inCard) return AppCard(child: body);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
      child: Material(
        color: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.box), side: const BorderSide(color: AppColors.line)),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.m, 0), child: body),
      ),
    );
  }
}

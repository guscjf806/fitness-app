/// 공용 부품: 버튼·고르기 버튼·요일 칩
library;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'text.dart';

/// 연한 버튼 색. AppButton(soft)과 회원 줄의 작은 버튼이 같이 쓴다 (디자인 리뷰 11/10 #4)
abstract final class AppButtonStyle {
  static ButtonStyle soft({Size? minimumSize}) => FilledButton.styleFrom(
      backgroundColor: AppColors.primarySoft, foregroundColor: AppColors.primaryDark, minimumSize: minimumSize);
}

/// primary: 진한 주 버튼, soft: 연한 보조 버튼, quiet: 흰 바탕·회색 테두리의 조용한 버튼 (디자인 리뷰 11/10 #1)
/// danger: 되돌리기 어려운 일(수업 취소 등)을 마무리하는 빨간 버튼 (디자인 리뷰 11/29 #3)
enum ButtonKind { primary, soft, quiet, danger }

class AppButton extends StatelessWidget {
  const AppButton(this.label,
      {super.key, required this.onPressed, this.kind = ButtonKind.primary, this.top = AppSpace.m, this.selected = false});
  final String label;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final double top;

  /// 여러 개 중에 지금 고른 버튼. 색만으로 구분하지 않게 글 앞에 체크를 붙이고 읽어 주기에도 알린다 (디자인 리뷰 11/17 #2)
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: FilledButton(
        onPressed: onPressed,
        style: switch (kind) {
          ButtonKind.primary => null,
          // 고른 연한 버튼은 고르기(Seg)처럼 청록 테두리로 구분한다 (디자인 리뷰 11/29 #2)
          ButtonKind.soft => selected
              ? AppButtonStyle.soft().copyWith(side: const WidgetStatePropertyAll(BorderSide(color: AppColors.primary, width: 2)))
              : AppButtonStyle.soft(),
          ButtonKind.quiet => FilledButton.styleFrom(
              backgroundColor: AppColors.background,
              foregroundColor: AppColors.textSub,
              side: const BorderSide(color: AppColors.line)),
          ButtonKind.danger => FilledButton.styleFrom(backgroundColor: AppColors.warningText, foregroundColor: Colors.white),
        },
        // 큰 글씨에서 단어 중간에 끊기지 않게 (디자인 리뷰 11/07 #3)
        // 두 줄이 되어도 글자가 버튼 위아래 끝에 닿지 않게 (디자인 리뷰 12/27 #2)
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
          child: !selected
              ? WordText(label, textAlign: TextAlign.center)
              : Semantics(
                  selected: true,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check, size: scaledIcon(context, 18)),
                    const SizedBox(width: AppSpace.s),
                    Flexible(child: WordText(label, textAlign: TextAlign.center)),
                  ]),
                ),
        ),
      ),
    );
  }
}

/// 나란히 놓는 두 버튼. 큰 글씨에서 한쪽만 두 줄이 되어도 두 버튼 높이를 맞춘다 (디자인 리뷰 11/18 #1)
/// [left]가 없으면 [right]만 꽉 채운다. [rightFlex]로 오른쪽을 더 넓게 둘 수 있다
class ButtonPair extends StatelessWidget {
  const ButtonPair({super.key, this.left, required this.right, this.rightFlex = 1, this.gap = AppSpace.s});
  final Widget? left;
  final Widget right;
  final int rightFlex;
  final double gap;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (left != null) ...[
            Expanded(child: left!),
            SizedBox(width: gap),
          ],
          Expanded(flex: rightFlex, child: right),
        ]),
      );
}

/// 지우기·빼기 글자 버튼. 글자색만 바꾸면 눌림 물결이 초록이라 물결까지 경고색으로 (디자인 리뷰 11/07 #7)
class DangerTextButton extends StatelessWidget {
  const DangerTextButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(foregroundColor: AppColors.warningText),
        onPressed: onPressed,
        child: WordText(label),
      );
}

/// 줄이나 카드의 오른쪽 끝에 두는 글자 버튼. 글자가 화살표·숫자와 같은 오른쪽 끝선에 서고, 누르는 자리는 48px 그대로.
/// 가운데나 확인 창에는 보통 TextButton을 쓴다
class EndTextButton extends StatelessWidget {
  const EndTextButton(this.label, {super.key, required this.onPressed, this.icon, this.danger = false, this.semanticsLabel});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(
          foregroundColor: danger ? AppColors.warningText : null,
          padding: const EdgeInsets.only(left: AppSpace.m),
          alignment: Alignment.centerRight,
        ),
        onPressed: onPressed,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: scaledIcon(context, 20, max: 32)),
            const SizedBox(width: AppSpace.xs),
          ],
          Flexible(child: Text(keepWords(label), semanticsLabel: semanticsLabel ?? label)),
        ]),
      );
}

/// '더 보기' 글자 링크: 글자 + 화살표 아이콘. 목록 줄의 화살표와 같은 모양 (디자인 리뷰 10/31 #2)
class MoreLink extends StatelessWidget {
  const MoreLink(this.text, {super.key, this.color = AppColors.primaryDark});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(text, style: AppText.bodyStrong.copyWith(color: color)),
        Icon(Icons.chevron_right, size: scaledIcon(context, 18, max: 32), color: color),
      ]);
}

/// 고르는 부품(Seg·칩·요일)의 글씨. 고른 것은 청록 굵게
TextStyle _pickStyle(bool selected) => TextStyle(
    color: selected ? AppColors.primaryDark : AppColors.text, fontWeight: selected ? FontWeight.w700 : FontWeight.w400);

/// 여러 개 중 하나 고르기 (예: 남/여, 상/중/하)
class Seg extends StatelessWidget {
  const Seg({super.key, required this.options, required this.value, required this.onChanged});
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget button(int i) => _SegButton(label: options[i], selected: options[i] == value, onTap: () => onChanged(options[i]));
    // 아주 큰 글씨에서 3개 이상이면 위아래로 쌓는다 (디자인 리뷰 11/13 #3, 세트 버튼과 같은 기준)
    final stack = options.length >= 3 && isLargeText(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s, bottom: AppSpace.m),
      child: stack
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpace.s),
                button(i),
              ],
            ])
          // 글자 줄 수가 달라도 버튼 높이를 맞춘다 (디자인 리뷰 11/13 #3)
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 버튼 사이만 띄워서 양 끝이 카드·입력 칸과 줄이 맞게 (디자인 리뷰 11/06 #7)
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0) const SizedBox(width: AppSpace.s),
                    Expanded(child: button(i)),
                  ],
                ],
              ),
            ),
    );
  }
}

/// 크롬 탭처럼 고른 탭이 아래 내용과 이어져 보이는 탭 줄. 하나만 고른다 (사용자 요청 2026-12-27)
class PageTabs extends StatelessWidget {
  const PageTabs({super.key, required this.options, required this.value, required this.onChanged});
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const line = BorderSide(color: AppColors.primary, width: 1.5);
    const radius = BorderRadius.vertical(top: Radius.circular(AppRadius.small));
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s, bottom: AppSpace.s),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final o in options)
            Expanded(
              // 긴 이름의 탭을 더 넓게 해서 큰 글씨에서 덜 쪼개지게
              flex: o.length + 5,
              child: Semantics(
                button: true,
                selected: o == value,
                inMutuallyExclusiveGroup: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onChanged(o),
                    child: Ink(
                      decoration: o == value
                          ? const BoxDecoration(
                              color: AppColors.background, borderRadius: radius, border: Border(top: line, left: line, right: line))
                          : const BoxDecoration(color: AppColors.surface, border: Border(bottom: line)),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.s),
                            child: WordText(o, textAlign: TextAlign.center, style: o == value ? AppText.bodyStrongAccent : AppText.bodySub),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _SegButton extends StatelessWidget {
  const _SegButton({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.small),
        side: BorderSide(color: selected ? AppColors.primary : AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.small),
        onTap: onTap,
        // 손가락으로 누르기 쉽게 높이 48px 이상 (디자인 리뷰 10/30 #1)
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          // 큰 글씨에서 글자가 테두리에 닿지 않게 안쪽 여백, 넘치면 낱말 단위로 두 줄 (디자인 리뷰 11/11 #2)
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
            child: Center(
              child: WordText(label,
                  textAlign: TextAlign.center,
                  style: _pickStyle(selected)),
            ),
          ),
        ),
      ),
    );
  }
}

/// 고르는 칩. 선택 표시는 체크 없이 색과 굵은 글씨로 통일한다 (디자인 리뷰 11/05 #4)
class SelectChip extends StatelessWidget {
  const SelectChip(this.label, {super.key, required this.selected, required this.onSelected});
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        // 컴퓨터 브라우저에서는 누르는 자리 여백이 빠져 칩 줄이 붙는다. 어디서나 폰과 같은 48px로 (디자인 리뷰 12/23 #4)
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        selected: selected,
        labelStyle: _pickStyle(selected),
        onSelected: onSelected,
      );
}

/// 고르는 칩 묶음. 칩마다 누르는 자리(높이 48px)의 위아래 여백이 이미 있어, 보통 글씨에서는 줄 사이를 더 띄우지 않는다.
/// 큰 글씨에서는 칩이 그 자리를 꽉 채우므로 띄운다 (디자인 리뷰 12/23 #4)
class ChipWrap extends StatelessWidget {
  const ChipWrap(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: AppSpace.s, runSpacing: isLargeText(context) ? AppSpace.s : 0, children: children);
}

/// 옆으로 밀어 전날·다음 날로 옮긴다. 요일 칩을 정확히 누르지 않아도 되게
class DaySwipe extends StatefulWidget {
  const DaySwipe({super.key, required this.day, required this.onChanged, required this.child, this.count = 7});

  /// 넘길 수 있는 칸 수. 운동 진행에서는 종목 수
  final int count;
  final int day;
  final ValueChanged<int> onChanged;
  final Widget child;

  @override
  State<DaySwipe> createState() => _DaySwipeState();
}

class _DaySwipeState extends State<DaySwipe> {
  double _moved = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onHorizontalDragStart: (_) => _moved = 0,
        onHorizontalDragUpdate: (d) => _moved += d.delta.dx,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          // 빠르게 튕기거나, 천천히라도 충분히 밀면 넘긴다. 세로로 스크롤하다 살짝 비낀 것은 넘기지 않는다
          final by = v.abs() >= 300 ? v : (_moved.abs() >= 80 ? _moved : 0);
          if (by == 0) return;
          final next = widget.day + (by < 0 ? 1 : -1);
          if (next >= 0 && next < widget.count) widget.onChanged(next);
        },
        child: widget.child,
      );
}

/// 날짜·요일 칩. 일주일(7칸)은 한눈에 보이게 화면 폭에 나누고, 더 많거나 글씨가 크면 가로로 스크롤한다
class DayChips extends StatelessWidget {
  /// '화 휴식'을 요일과 작은 글('오늘', '휴식')로 나눈다
  (String, List<String>) _parts(int i) {
    // 첫 빈칸에서만 나눈다. '시작 전'이 '시작·전'이 되지 않게 (디자인 리뷰 12/21 #5)
    final cut = labels[i].indexOf(' ');
    return (
      cut < 0 ? labels[i] : labels[i].substring(0, cut),
      [if (i == today) '오늘', if (cut >= 0) labels[i].substring(cut + 1)],
    );
  }

  /// 두 줄 칩: 위는 요일, 아래는 작은 글씨로 '오늘'/'휴식' (결정 dd1031-daychip).
  /// 칩 높이가 같게 아랫줄이 비어도 자리를 둔다
  Widget _label(int i) {
    final (day, notes) = _parts(i);
    final on = i == selected;
    // 칩 폭이 들쭉날쭉하지 않게 최소 폭. '오늘·휴식'처럼 길어질 수 있어 고정 폭은 쓰지 않는다
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(day, style: _pickStyle(on)),
        Text(notes.isEmpty ? ' ' : notes.join('·'), style: AppText.small.copyWith(color: on ? AppColors.primaryDark : AppColors.textSub)),
      ]),
    );
  }

  const DayChips({super.key, required this.labels, required this.selected, required this.onSelect, this.today});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  /// 오늘인 칸. 주면 그 칩 아랫줄에 '오늘'을 써서 식단·운동 탭이 같은 모양이 된다 (리뷰 11/01 #6)
  final int? today;

  /// 일주일 칸 하나: 요일 네모 + 아래 작은 글. 글이 네모 밖에 있어 글이 없는 요일도 가운데가 맞는다
  Widget _weekCell(int i) {
    final (day, notes) = _parts(i);
    final on = i == selected;
    final radius = BorderRadius.circular(AppRadius.box);
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () => onSelect(i),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Ink(
              height: 40,
              decoration: BoxDecoration(
                color: on ? AppColors.primarySoft : AppColors.surface,
                borderRadius: radius,
                border: Border.all(color: on ? AppColors.primary : AppColors.surface, width: 1.5),
              ),
              child: Center(child: Text(day, style: _pickStyle(on))),
            ),
            const SizedBox(height: AppSpace.xxs),
            // 좁은 폰에서 '오늘·휴식'이 옆 칸을 넘지 않게
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(notes.isEmpty ? ' ' : notes.join('·'), style: i == today ? AppText.smallAccent : AppText.smallSub),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 큰 글씨 기준은 LineRow와 같은 1.3배
    if (labels.length == 7 && MediaQuery.textScalerOf(context).scale(1) < 1.3) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 칸 사이만 띄워 양 끝이 카드와 줄이 맞게
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            Expanded(child: _weekCell(i)),
          ],
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s),
                child: _KeepInView(
                  i == selected,
                  child: ChoiceChip(
                    label: _label(i),
                    selected: i == selected,
                    showCheckmark: false,
                    // 앱 전체의 '선택됨'과 같은 연한 청록 (결정 dd1107-selected)
                    selectedColor: AppColors.primarySoft,
                    shape: const StadiumBorder(),
                    onSelected: (_) => onSelect(i),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 가로로 미는 줄에서 고른 칩이 늘 보이게 한다. 처음 그릴 때와 [on]이 켜질 때 그 칩을 가운데로 데려온다 (디자인 리뷰 01/01 #1)
class _KeepInView extends StatefulWidget {
  const _KeepInView(this.on, {required this.child});
  final bool on;
  final Widget child;

  @override
  State<_KeepInView> createState() => _KeepInViewState();
}

class _KeepInViewState extends State<_KeepInView> {
  @override
  void initState() {
    super.initState();
    if (widget.on) _show(Duration.zero);
  }

  @override
  void didUpdateWidget(_KeepInView old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) _show(MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200));
  }

  /// Scrollable.ensureVisible은 바깥 세로 화면까지 움직여서, 가장 가까운 가로 줄만 직접 움직인다
  void _show(Duration duration) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = mounted ? context.findRenderObject() : null;
        if (chip == null || !chip.attached) return;
        Scrollable.of(context).position.ensureVisible(chip, alignment: .5, duration: duration, curve: Curves.easeOutCubic);
      });

  @override
  Widget build(BuildContext context) => widget.child;
}

/// [value]가 커지면 오른쪽에서, 작아지면 왼쪽에서 내용이 미끄러져 들어온다. 요일이나 종목을 넘긴 방향이 보이게
class SlideOnChange extends StatefulWidget {
  const SlideOnChange({super.key, required this.value, required this.child});
  final int value;
  final Widget child;

  @override
  State<SlideOnChange> createState() => _SlideOnChangeState();
}

class _SlideOnChangeState extends State<SlideOnChange> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 220), value: 1);
  late final _eased = CurvedAnimation(parent: _motion, curve: Curves.easeOutCubic);
  double _from = 0;

  @override
  void didUpdateWidget(SlideOnChange old) {
    super.didUpdateWidget(old);
    if (widget.value == old.value || MediaQuery.disableAnimationsOf(context)) return;
    _from = widget.value > old.value ? 40 : -40;
    _motion.forward(from: 0);
  }

  @override
  void dispose() {
    _eased.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _eased,
        builder: (_, child) => Opacity(
          // 완전히 비었다 나타나면 깜빡여 보여서 반쯤 보이는 데서 시작한다
          opacity: .5 + _eased.value / 2,
          child: Transform.translate(offset: Offset(_from * (1 - _eased.value), 0), child: child),
        ),
        child: widget.child,
      );
}

/// 톡 튀어나오는 움직임. 완료·선택을 알림 띠 대신 누른 자리에서 알린다.
/// [on]을 주면 꺼짐에서 켜짐으로 바뀔 때, 안 주면 처음 나타날 때 한 번 움직인다. 폰에서 동작 줄이기를 켰으면 움직이지 않는다
class PopIn extends StatefulWidget {
  const PopIn({super.key, this.on, required this.child});
  final bool? on;
  final Widget child;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 350), value: 1);
  late final _scale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: .6, end: 1.25).chain(CurveTween(curve: Curves.easeOut)), weight: 55),
    TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 45),
  ]).animate(_motion);
  bool _shown = false;

  void _play() {
    if (!MediaQuery.disableAnimationsOf(context)) _motion.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_shown && widget.on == null) _play();
    _shown = true;
  }

  @override
  void didUpdateWidget(PopIn old) {
    super.didUpdateWidget(old);
    if (widget.on == true && old.on == false) _play();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _scale, child: widget.child);
}

class CheckCircle extends StatelessWidget {
  const CheckCircle(this.on, {super.key});
  final bool on;

  @override
  Widget build(BuildContext context) {
    // 글씨 크기를 따라 커지고, 안 고른 테두리도 잘 보이게 (디자인 리뷰 12/02-2 #2)
    final size = scaledIcon(context, 22, max: 36);
    return PopIn(
      on: on,
      child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? AppColors.primary : null,
        border: Border.all(color: on ? AppColors.primary : AppColors.controlBorder, width: 2),
      ),
      child: on ? Icon(Icons.check, size: scaledIcon(context, 14, max: 24), color: Colors.white) : null,
      ),
    );
  }
}

/// 화면을 바꾸는 밑줄 탭 (PT 탭 [수업 예약 | 운동일지], 선생님 [수업 일정 | 회원·일지]).
/// 값을 고르는 Seg와 구분되게 카카오톡·인스타처럼 고른 칸 아래에만 청록 밑줄 (결정 d1120-1)
class ViewTabs extends StatelessWidget {
  const ViewTabs({super.key, required this.options, required this.value, required this.onChanged});
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s, bottom: AppSpace.m),
      child: DecoratedBox(
        // 전체 바닥 선 위에 고른 칸의 굵은 밑줄이 겹쳐 보인다
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final o in options)
              // 큰 글씨에서는 가장 긴 낱말만큼 폭을 나눠 단어 중간에서 끊기지 않게 (디자인 리뷰 12/30 #3)
              Expanded(flex: isLargeText(context) ? o.split(' ').map((w) => w.length).reduce((a, b) => a > b ? a : b) : 1, child: _ViewTab(label: o, selected: o == value, onTap: () => onChanged(o))),
          ]),
        ),
      ),
    );
  }
}

class _ViewTab extends StatelessWidget {
  const _ViewTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          // 손가락으로 누르기 쉽게 높이 48px 이상 (디자인 리뷰 10/30 #1과 같은 기준)
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(horizontal: isLargeText(context) ? AppSpace.xxs : AppSpace.s),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: selected ? AppColors.primary : Colors.transparent, width: 3)),
          ),
          child: Center(
            child: WordText(label, textAlign: TextAlign.center, style: selected ? AppText.bodyStrongAccent : AppText.bodySub),
          ),
        ),
      ),
    );
  }
}

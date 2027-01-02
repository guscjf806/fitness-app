/// 공용 부품: 움직임. 밀어 넘기기, 미끄러져 들어오기, 톡 튀어나오기 (디자인 리뷰 01/01 #7)
library;

import 'package:flutter/material.dart';

/// 움직이는 시간. 폰에서 '동작 줄이기'를 켰으면 0이라 바로 바뀐다
Duration motionTime(BuildContext context, int ms) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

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

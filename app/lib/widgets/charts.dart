/// 내 기록 > 통계의 그래프 (사용자 결정 2026-12-24: 몸무게 1안, 운동 1안, 부위별 세트)
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// 점을 이은 선 그래프. 누르거나 옆으로 끌면 가까운 점을 고르고, 고른 점을 다시 누르면 풀린다
class TrendLine extends StatelessWidget {
  const TrendLine({super.key, required this.days, required this.values, required this.format, required this.selected, required this.onSelect});
  final List<DateTime> days;
  final List<double> values;
  final String Function(double) format;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    // 칸 크기가 정해진 그림이라 달력처럼 글자 크기에 상한을 둔다
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Semantics(
      label: [for (var i = 0; i < days.length; i++) '${formatMonthDay(days[i])} ${format(values[i])}kg'].join(', '),
      child: LayoutBuilder(builder: (_, box) {
        final painter = _TrendPainter(days, values, format, selected, scaler, 1);
        int near(Offset at) => painter.nearest(at.dx, box.maxWidth);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          // 화면을 내리려고 손을 댄 것은 고른 것이 아니다. 손을 뗄 때 고른다 (디자인 리뷰 12/25 #1)
          onTapUp: (d) {
            final i = near(d.localPosition);
            onSelect(i == selected ? null : i);
          },
          onHorizontalDragUpdate: (d) => onSelect(near(d.localPosition)),
          // 왼쪽부터 선이 그려진다
          child: GrowIn(
            builder: (t) => CustomPaint(size: Size(box.maxWidth, 170), painter: _TrendPainter(days, values, format, selected, scaler, t)),
          ),
        );
      }),
    );
  }
}

/// 눈금: 값을 모두 담는 끝수와 간격. 눈금 줄은 많아야 여섯 개
(double low, double high, double step) chartScale(Iterable<double> values) {
  final min = values.reduce((a, b) => a < b ? a : b), max = values.reduce((a, b) => a > b ? a : b);
  for (final step in const [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0]) {
    var low = (min / step).floor() * step;
    final high = (max / step).floor() * step + step; // 맨 위 점의 숫자가 들어갈 자리
    if (low == min && low >= step) low -= step;
    if ((high - low) / step <= 5) return (low, high, step);
  }
  return (0, max, max);
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.days, this.values, this.format, this.selected, this.scaler, this.progress);
  final List<DateTime> days;
  final List<double> values;
  final String Function(double) format;
  final int? selected;
  final TextScaler scaler;

  /// 0에서 1까지. 선을 어디까지 그렸는지
  final double progress;

  double get _left => scaler.scale(30);
  double get _right => scaler.scale(18);

  /// 기록한 날 사이의 간격대로 놓는다. 한 주 거르면 그만큼 떨어져 보인다
  double _x(int i, double width) {
    final first = days.first, span = days.last.difference(first).inDays;
    return _left + 8 + (span == 0 ? 0 : days[i].difference(first).inDays / span) * (width - _left - 8 - _right);
  }

  int nearest(double dx, double width) {
    var best = 0;
    for (var i = 1; i < days.length; i++) {
      if ((_x(i, width) - dx).abs() < (_x(best, width) - dx).abs()) best = i;
    }
    return best;
  }

  TextPainter _text(String text, TextStyle style) =>
      TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final (low, high, step) = chartScale(values);
    final bottom = size.height - scaler.scale(24);
    const top = 10.0;
    double y(double v) => bottom - (v - low) / (high - low) * (bottom - top);
    final grid = Paint()..color = AppColors.line;
    for (var v = low; v <= high; v += step) {
      canvas.drawLine(Offset(_left, y(v)), Offset(size.width, y(v)), grid);
      final t = _text(format(v), AppText.smallSub);
      t.paint(canvas, Offset(_left - 6 - t.width, y(v) - t.height / 2));
    }
    final points = [for (var i = 0; i < values.length; i++) Offset(_x(i, size.width), y(values[i]))];
    if (selected case final i?) {
      canvas.drawLine(Offset(points[i].dx, top), Offset(points[i].dx, bottom), Paint()..color = AppColors.controlBorder);
    }
    final reach = _left + (size.width - _left) * progress;
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(0, 0, progress == 1 ? size.width : reach, size.height));
    canvas.drawPath(
        Path()..addPolygon(points, false),
        Paint()
          ..color = AppColors.primaryDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < points.length; i++) {
      final r = i == selected ? 6.0 : 4.0;
      canvas.drawCircle(points[i], r + 2, Paint()..color = AppColors.surface);
      canvas.drawCircle(points[i], r, Paint()..color = AppColors.primaryDark);
    }
    canvas.restore();
    // 숫자는 처음과 마지막에만. 나머지는 눌러서 본다
    for (final i in {0, points.length - 1}) {
      final t = _text(format(values[i]), AppText.small.copyWith(color: AppColors.text, fontWeight: FontWeight.w700));
      final x = (points[i].dx - t.width / 2).clamp(_left, size.width - t.width);
      t.paint(canvas, Offset(x, points[i].dy - t.height - 8));
    }
    var end = double.negativeInfinity;
    final labels = {0, points.length ~/ 2, points.length - 1};
    final lastText = _text(formatShortDay(days.last), AppText.smallSub);
    final lastX = size.width - lastText.width;
    for (final i in labels) {
      final t = i == points.length - 1 ? lastText : _text(formatShortDay(days[i]), AppText.smallSub);
      final x = i == points.length - 1 ? lastX : (points[i].dx - t.width / 2).clamp(0.0, lastX);
      if (i != points.length - 1 && (x < end + 8 || x + t.width + 8 > lastX)) continue; // 겹치면 뺀다
      t.paint(canvas, Offset(x, size.height - t.height));
      end = x + t.width;
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) => true;
}

/// 그래프 색 설명: 색 네모와 글자
class ChartLegend extends StatelessWidget {
  const ChartLegend(this.items, {super.key});
  final List<(String, Color)> items;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.m, children: [
        for (final (text, color) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.bar))),
            const SizedBox(width: AppSpace.s),
            Flexible(child: Muted(text, bottom: 0)),
          ]),
      ]);
}

/// 세트마다 앞 기록(회색)과 고른 기록(청록)의 개수를 나란히 (사용자 결정 2026-12-24: 개수 2안)
class SetCompareBars extends StatelessWidget {
  const SetCompareBars({super.key, required this.before, required this.now, required this.unit});
  final List<int> before;
  final List<int> now;
  final String unit;

  static const _height = 96.0;

  @override
  Widget build(BuildContext context) {
    final sets = before.length > now.length ? before.length : now.length;
    final most = [1, ...before, ...now].reduce((a, b) => a > b ? a : b);
    Widget bar(List<int> reps, int i, Color color, TextStyle style, double width) => SizedBox(
          width: width,
          child: i >= reps.length
              ? null
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text('${reps[i]}', style: style)),
                  GrowIn(builder: (t) => Container(
                    height: _height * reps[i] / most * t,
                    decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.bar))),
                  )),
                ]),
        );
    String side(List<int> reps, int i) => i < reps.length ? '${reps[i]}$unit' : '없음';
    // 칸 크기가 정해진 그림이라 선 그래프처럼 글자 크기에 상한을 둔다
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: LayoutBuilder(builder: (_, box) {
        // 막대 사이 2, 세트 사이 8을 남긴다. 세트가 많으면 막대를 가늘게 (디자인 리뷰 12/25 #2)
        final width = ((box.maxWidth / sets - 10) / 2).clamp(3.0, 24.0);
        return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < sets; i++)
          Expanded(
            child: Semantics(
              label: '${i + 1}세트 ${before.isEmpty ? '' : '앞 기록 ${side(before, i)}, '}이번 ${side(now, i)}',
              excludeSemantics: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (before.isNotEmpty) ...[bar(before, i, AppColors.controlBorder, AppText.smallSub, width), const SizedBox(width: AppSpace.xxs)],
                  bar(now, i, AppColors.primaryDark, AppText.smallAccent, width),
                ]),
                Container(height: 1, color: AppColors.controlBorder),
                const SizedBox(height: AppSpace.xs),
                FittedBox(fit: BoxFit.scaleDown, child: Text('${i + 1}세트', style: AppText.smallSub)),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

/// 부위별 세트 수. 위는 지난주(회색), 아래는 이번 주(청록)
class PartBars extends StatelessWidget {
  const PartBars(this.parts, {super.key});
  final Map<String, (int last, int now)> parts;

  @override
  Widget build(BuildContext context) {
    final most = [for (final (a, b) in parts.values) ...[a, b]].reduce((a, b) => a > b ? a : b);
    final scaler = MediaQuery.textScalerOf(context);
    Widget bar(int n, Color color, TextStyle style) => Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: GrowIn(builder: (t) => FractionallySizedBox(
                widthFactor: n / most * t,
                child: Container(height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.bar))),
              )),
            ),
          ),
          SizedBox(width: scaler.scale(30), child: Text('$n', textAlign: TextAlign.right, style: style)),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const ChartLegend([('지난주', AppColors.controlBorder), ('이번 주', AppColors.primaryDark)]),
      for (final e in parts.entries)
        Semantics(
          label: '${e.key} 지난주 ${e.value.$1}세트, 이번 주 ${e.value.$2}세트',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: Row(children: [
              SizedBox(width: scaler.scale(38), child: Text(e.key, softWrap: false)),
              Expanded(
                child: Column(children: [
                  bar(e.value.$1, AppColors.controlBorder, AppText.smallSub),
                  bar(e.value.$2, AppColors.primaryDark, AppText.smallAccent),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

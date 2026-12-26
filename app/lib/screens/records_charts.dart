import 'package:flutter/material.dart';

import '../logic/workout_stats.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/weight_sheet.dart';

/// 그래프에 보여 주는 최근 기록 수
const _recent = 8;

List<T> _last<T>(List<T> all) => all.length > _recent ? all.sublist(all.length - _recent) : all;

/// 늘거나 줄어도 칭찬·경고하지 않고 숫자만 말한다 (기획서 14번 원칙)
String _change(DateTime first, double diff, String more, String less) {
  final day = formatMonthDay(first);
  return diff.abs() < .05 ? '$day과 같아요' : '$day보다 ${formatKg(diff.abs())}kg ${diff > 0 ? more : less}';
}

/// 통계 카드의 제목 (디자인 리뷰 12/25 #5)
class StatTitle extends StatelessWidget {
  const StatTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: WordText(text, style: AppText.bodyStrong));
}

/// 몸무게 변화 (T3)
class WeightTrendCard extends StatefulWidget {
  const WeightTrendCard({super.key});

  @override
  State<WeightTrendCard> createState() => _WeightTrendCardState();
}

class _WeightTrendCardState extends State<WeightTrendCard> {
  int? selected;

  @override
  Widget build(BuildContext context) {
    final logs = _last(demo.shownWeightLogs);
    final at = selected != null && selected! < logs.length ? selected : null;
    // 숫자가 부담스러운 회원은 한 줄로 접어 둔다 (결정 d1225-1)
    Widget title(String action, bool hide) => Row(children: [
          const Expanded(child: StatTitle('몸무게 변화')),
          TextButton(
            onPressed: () => demo.update(() => demo.hideWeightChart = hide),
            child: Text(action, semanticsLabel: '몸무게 변화 $action'),
          ),
        ]);
    if (demo.hideWeightChart) return AppCard(child: title('보기', false));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (logs.length < 2) const StatTitle('몸무게 변화') else title('숨기기', true),
        if (logs.length < 2)
          const Muted('몸무게를 두 번 이상 기록하면 그래프로 보여드려요. 홈에서 일주일에 한 번 적을 수 있어요.', bottom: 0)
        else ...[
          BigNumber('${formatKg(logs[at ?? logs.length - 1].kg)}kg'),
          Muted(at == null ? _change(logs.first.day, logs.last.kg - logs.first.kg, '늘었어요', '줄었어요') : '${logs[at].date} 기록'),
          TrendLine(
            days: [for (final w in logs) w.day],
            values: [for (final w in logs) w.kg],
            format: formatKg,
            selected: at,
            onSelect: (i) => setState(() => selected = i),
          ),
          if (at == null || demo.isGuest)
            const Muted('점을 누르면 그날 기록이 보여요.', top: AppSpace.xs, bottom: 0)
          else
            // 잘못 적은 지난 기록을 고치거나 지운다 (리뷰 12/25 #2)
            TextButton(
              onPressed: () async {
                await showWeightSheet(context, log: logs[at]);
                if (mounted) setState(() => selected = null);
              },
              child: const Text('이 기록 고치기'),
            ),
        ],
      ]),
    );
  }
}

/// 종목별 변화 (T4): 위는 가장 무거운 무게, 아래는 앞 기록과 세트별 개수 비교
class ExerciseTrendCard extends StatefulWidget {
  const ExerciseTrendCard({super.key});

  @override
  State<ExerciseTrendCard> createState() => _ExerciseTrendCardState();
}

class _ExerciseTrendCardState extends State<ExerciseTrendCard> with AutomaticKeepAliveClientMixin {
  /// 화면을 내렸다 올려도 고른 종목이 남게
  @override
  bool get wantKeepAlive => true;

  String? picked;
  int? selected;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final names = trackedExercises(demo.shownHistory).take(_recent).toList();
    if (names.isEmpty) {
      return const AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StatTitle('종목별 변화'),
          Muted('같은 운동을 두 번 이상 기록하면 그래프로 보여드려요. [운동 시작]을 눌러 세트를 체크한 운동만 들어가요.', bottom: 0),
        ]),
      );
    }
    final name = names.contains(picked) ? picked! : names.first;
    final all = exercisePoints(demo.shownHistory, name);
    final weighted = [for (final p in all) if (p.maxKg != null) p];
    // 맨몸 운동처럼 무게가 없으면 개수만 비교한다
    final showKg = weighted.length >= 2;
    final points = _last(showKg ? weighted : all);
    final at = showKg && selected != null && selected! < points.length ? selected : null;
    final index = at ?? points.length - 1;
    final now = points[index], before = index > 0 ? points[index - 1] : null;
    final diff = before == null ? 0 : now.total - before.total;
    final than = at == null ? '지난번' : '그 전';
    String legend(ExercisePoint p) => '${formatShortDay(p.day)}${p.maxKg == null ? '' : ' (${formatKg(p.maxKg!)}kg)'}';
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const StatTitle('종목별 변화'),
        ChipWrap([
          for (final n in names)
            SelectChip(n, selected: n == name, onSelected: (_) => setState(() {
                  picked = n;
                  selected = null;
                })),
        ]),
        if (showKg) ...[
          const Muted('가장 무거운 무게', top: AppSpace.s, bottom: 0),
          BigNumber('${formatKg(now.maxKg!)}kg'),
          Muted(at == null
              ? _change(points.first.day, points.last.maxKg! - points.first.maxKg!, '무거워졌어요', '가벼워졌어요')
              : '${formatMonthDay(now.day)} 기록'),
          TrendLine(
            days: [for (final p in points) p.day],
            values: [for (final p in points) p.maxKg!],
            format: formatKg,
            selected: at,
            onSelect: (i) => setState(() => selected = i),
          ),
          const Muted('점을 누르면 그날 기록이 보여요.', top: AppSpace.xs, bottom: 0),
        ],
        Muted(now.unit == '초' ? '총시간' : '총개수', top: AppSpace.m, bottom: 0),
        BigNumber('${now.total}${now.unit}'),
        Muted(before == null
            ? '이보다 앞선 기록은 그래프에 없어요'
            : diff == 0
                ? '$than과 같아요'
                : '$than보다 ${diff.abs()}${now.unit} ${diff > 0 ? '많아요' : '적어요'}'),
        ChartLegend([
          if (before != null) (legend(before), AppColors.controlBorder),
          (legend(now), AppColors.primaryDark),
        ]),
        const SizedBox(height: AppSpace.s),
        SetCompareBars(before: before?.reps ?? const [], now: now.reps, unit: now.unit),
      ]),
    );
  }
}

/// 부위별로 끝낸 세트 수를 지난주와 나란히
class PartSetsCard extends StatelessWidget {
  /// const로 만들면 값이 바뀌어도 다시 그려지지 않아 일부러 const가 아니다
  // ignore: prefer_const_constructors_in_immutables
  PartSetsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final parts = setsByPart(demo.shownHistory, demo.today);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const StatTitle('부위별로 끝낸 세트'),
        if (parts.isEmpty)
          const Muted('[운동 시작]을 눌러 세트를 체크하면 지난주와 비교해 보여드려요.', bottom: 0)
        else
          PartBars(parts),
      ]),
    );
  }
}

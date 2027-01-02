import 'package:flutter/material.dart';

import '../config.dart';
import '../data/mock_data.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/streak_week.dart';
import 'records_charts.dart';

/// S20 내 기록 (연속 기록 · 통계)
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key, this.asTab = false});

  /// 아래 네 번째 탭으로 보일 때 (결정 d1201-3). 뒤로 가기 없이 탭 제목으로
  final bool asTab;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  String view = '연속 기록';

  @override
  Widget build(BuildContext context) {
    final children = [
      Seg(options: const ['연속 기록', '통계'], value: view, onChanged: (v) => setState(() => view = v)),
      if (view == '연속 기록') ..._streak(context) else ..._stats(),
    ];
    if (!widget.asTab) return AppPage(title: '내 기록', children: children);
    return TabBody(children: [
      const H1('내 기록'),
      if (demo.isGuest) const GuestBanner('지금은 예시 기록이에요.'),
      ...children,
    ]);
  }

  List<Widget> _streak(BuildContext context) {
    // 고정 숫자 대신 데이터에서 계산한다 (리뷰 11/03 #7)
    final today = demo.today;
    // 달력과 같은 계산으로 센다
    final monthCount = [for (var ago = 0; ago < today.day; ago++) dayMarkAgo(ago)].where((m) => m == DayMark.workout).length;
    final longest = demo.longestStreak;
    final badges = [
      // 사진을 올리지 않고 동그라미로만 기록해도 받는다
      (DemoState.firstMealBadge, demo.mealPosts.isEmpty && demo.eatenMeals.isEmpty && demo.mealRecordDays.isEmpty ? 0 : 1, 1),
      (DemoState.weekStreakBadge, demo.streak, 7),
      // 1차 일반 회원은 받을 수 없는 배지라 숨긴다. 데모의 PT 회원 화면에는 그대로 (리뷰 12/01 #1)
      if (AppConfig.trainerFeatures || demo.role == 'member') (DemoState.firstLogBadge, demo.firstLogSeen ? 1 : 0, 1),
      (DemoState.monthBadge, monthCount, 20),
    ];
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 큰 글씨에서는 '최장'에 밀려 '연속 6일'이 갈라지지 않게 아래로 (디자인 리뷰 01/01 #6)
          if (isLargeText(context)) ...[
            BigNumber('연속 ${demo.streak}일'),
            Muted('최장 $longest일', bottom: 0),
          ] else
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: BigNumber('연속 ${demo.streak}일')),
              Muted('최장 $longest일', bottom: AppSpace.xxs),
            ]),
          if (demo.restMode) const Muted('쉬기 모드 중', bottom: 0),
          const SizedBox(height: AppSpace.m),
          // 홈과 같은 동그라미를 그대로 쓴다. 계산도 그림도 한 곳 (디자인 리뷰 12/14 #1)
          StreakWeek(top: 0),
        ]),
      ),
      RestModeSwitch(),
      // 하루 빠지면 자동으로 쓰인다. 누를 버튼을 없앴다 (결정 d1103-1)
      LineRow(
        // 영어 '스트릭 프리즈' 대신 쉬운 이름 (리뷰 11/03 #5)
        left: TitleNote('기록 지키기권', '하루 빠져도 유지 · ${demo.freezesLeft}회 남음'),
      ),
      const H2('배지'),
      _BadgeGrid(badges),
    ];
  }

  List<Widget> _stats() {
    // 오늘이 든 달. 1일의 요일만큼 앞에 빈칸 (리뷰 12/10 #1)
    final today = demo.today;
    // 이번 주 월요일부터 오늘까지 운동한 날. 위 달력과 같은 계산 (리뷰 12/19 #3)
    final done = [for (var ago = 0; ago < today.weekday; ago++) dayMarkAgo(ago)].where((m) => m == DayMark.workout).length;
    final blanks = DateTime(today.year, today.month, 1).weekday - 1;
    final cells = <int?>[for (var i = 0; i < blanks; i++) null, for (var d = 1; d <= DateUtils.getDaysInMonth(today.year, today.month); d++) d];
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          StatTitle('이번 달 운동 달력 (${today.month}월)'),
          // 칸 크기가 정해진 표라서 달력만 글자 크기에 상한을 둔다 (디자인 리뷰 11/06 #1)
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              // 정사각형 칸은 줄 사이가 너무 벌어져 한 달이 한눈에 안 들어온다
              childAspectRatio: 1.2,
              children: [
                for (final d in dayLabels)
                  Center(child: Text(d, style: AppText.smallSub)),
                for (final d in cells) d == null ? const SizedBox() : _CalendarDay(d),
              ],
            ),
          ),
          // 뜻 중간에서 줄이 바뀌지 않게 짧게 (디자인 리뷰 12/19 #4)
          const Muted('불꽃\u00A0=\u00A0운동한\u00A0날 · 연한\u00A0색\u00A0=\u00A0쉬는\u00A0날', top: AppSpace.s, bottom: 0),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const StatTitle('이번 주 운동 완료율'),
          Text.rich(TextSpan(children: [
            TextSpan(text: '$done', style: AppText.number),
            TextSpan(text: ' / ${demo.workoutDaysThisWeek}일 완료'),
          ])),
          ProgressBar(done / demo.workoutDaysThisWeek),
        ]),
      ),
      // demo 값이 바뀌면 다시 그리도록 const를 붙이지 않는다
      // ignore: prefer_const_constructors
      WeightTrendCard(),
      // ignore: prefer_const_constructors
      ExerciseTrendCard(),
      PartSetsCard(),
    ];
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay(this.day);
  final int day;

  @override
  Widget build(BuildContext context) {
    final ago = demo.today.day - day;
    // 최근 7일 동그라미와 같은 계산 (결정 dd1215-restday)
    final mark = dayMarkAgo(ago);
    final done = mark == DayMark.workout, rest = mark == DayMark.rest;
    final future = ago < 0;
    return Center(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.dayDone : (rest ? AppColors.dayRest : null),
          // 오늘 테두리는 최근 7일 동그라미와 같은 청록 (디자인 리뷰 12/15 #1)
          border: ago == 0 ? Border.all(color: AppColors.dayToday, width: 2) : null,
        ),
        // 운동한 날: 청록 동그라미에 흰 숫자, 불꽃은 숫자 아래 작게 (결정 dd1030-calendar-done)
        // 폰 글씨를 크게 키워도 칸을 넘지 않게 줄여서 그린다 (리뷰 11/06 #7)
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$day',
              style: AppText.caption.copyWith(
                height: 1,
                fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                color: done
                    ? Colors.white
                    : rest
                        ? AppColors.primaryDark
                        : future
                            ? AppColors.textSub
                            : AppColors.text,
              )),
          if (done) const Icon(Icons.local_fire_department, color: AppColors.streakFireOnDark, size: 11),
          ]),
        ),
      ),
    );
  }
}

/// 배지. 얼마나 남았는지 글 대신 고리로 보인다. 큰 글씨에서는 한 줄에 하나씩
class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid(this.badges);

  /// 이름, 지금, 받는 데 필요한 수
  final List<(String, int, int)> badges;

  @override
  Widget build(BuildContext context) {
    final cells = [for (final b in badges) _cell(context, b)];
    if (isLargeText(context)) return Column(children: cells);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final c in cells) Expanded(child: c)]);
  }

  Widget _cell(BuildContext context, (String, int, int) badge) {
    final (name, now, goal) = badge;
    final earned = now >= goal || demo.hasBadge(name);
    return Semantics(
      // 세 배지가 한 덩어리로 읽히지 않게
      container: true,
      label: earned ? '$name 배지, 받았어요' : '$name 배지, $goal 중 $now',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
        child: Column(children: [
          ProgressRing(
            earned ? 1 : now / goal,
            size: scaledIcon(context, 64, max: 96),
            stroke: 5,
            child: PopIn(
              on: earned,
              child: IconBadge(earned ? Icons.check : Icons.lock_outline,
                  background: earned ? AppColors.primary : AppColors.surface, color: earned ? Colors.white : AppColors.textSub),
            ),
          ),
          const SizedBox(height: AppSpace.s),
          WordText(name, textAlign: TextAlign.center, style: AppText.bodyStrong),
          if (!earned) Text('$now / $goal', style: AppText.smallSub),
        ]),
      ),
    );
  }
}

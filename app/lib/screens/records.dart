import 'dart:math' as math;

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
      if (demo.isGuest) const GuestBanner('예시 기록이에요. 로그인하면 내 식단·운동 기록이 여기에 쌓여요.'),
      ...children,
    ]);
  }

  List<Widget> _streak(BuildContext context) {
    // 고정 숫자 대신 데이터에서 계산한다 (리뷰 11/03 #7)
    final today = demo.today;
    final extra = [for (var d = 1; d < today.day; d++) if (!recentDoneDaysAgo.contains(today.day - d) && demo.didWorkoutOn(DateTime(today.year, today.month, d))) d];
    final monthCount = recentDoneDaysAgo.where((ago) => ago < today.day).length + extra.length + (demo.workoutDone ? 1 : 0);
    final longest = math.max(pastLongestStreak, demo.streak);
    final badges = [
      ('첫 식단', demo.mealPosts.isNotEmpty, '식단을 처음 올리면 받아요'),
      ('7일 연속', demo.streak >= 7, '연속 7일을 기록하면 받아요'),
      // 1차 일반 회원은 받을 수 없는 배지라 숨긴다. 데모의 PT 회원 화면에는 그대로 (리뷰 12/01 #1)
      if (AppConfig.trainerFeatures || demo.role == 'member') ('첫 PT 일지 확인', demo.firstLogSeen, 'PT 일지를 처음 열어 보면 받아요'),
      ('한 달 운동 20회', monthCount >= 20, '이번 달 $monthCount / 20회'),
    ];
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Muted('현재 연속 기록', bottom: AppSpace.xxs),
          BigNumber('${demo.streak}일'),
          Muted('최장 기록 $longest일${demo.restMode ? ' · 쉬기 모드 중이라 기록이 유지돼요' : ''}', bottom: AppSpace.sPlus),
          // 제목처럼 줄 위에 (디자인 리뷰 11/11 #3)
          const Muted('최근 7일', bottom: AppSpace.xs),
          // 홈과 같은 동그라미를 그대로 쓴다. 계산도 그림도 한 곳 (디자인 리뷰 12/14 #1)
          const StreakWeek(top: 0),
        ]),
      ),
      const RestModeSwitch(),
      // 하루 빠지면 자동으로 쓰인다. 누를 버튼을 없앴다 (결정 d1103-1)
      LineRow(
        left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 영어 '스트릭 프리즈' 대신 쉬운 이름 (리뷰 11/03 #5)
          const Text('기록 지키기권'),
          Muted('하루 빠지면 자동으로 쓰여서 연속 기록을 지켜 줘요 · 이번 달 ${demo.freezesLeft}회 남음', bottom: 0),
        ]),
      ),
      const H2('배지'),
      // 줄마다 왼쪽 동그란 표시 + 이름·설명 (결정 dd1030-badge-look)
      for (final b in badges) _BadgeRow(b),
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
          Muted('이번 달 운동 달력 (${today.month}월)'),
          // 칸 크기가 정해진 표라서 달력만 글자 크기에 상한을 둔다 (디자인 리뷰 11/06 #1)
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              children: [
                for (final d in dayLabels)
                  Center(child: Text(d, style: AppText.smallSub)),
                for (final d in cells) d == null ? const SizedBox() : _CalendarDay(d),
              ],
            ),
          ),
          // 뜻 중간에서 줄이 바뀌지 않게 두 줄로 (디자인 리뷰 12/19 #4)
          const Muted('진한 색과 불꽃 = 운동한 날', top: AppSpace.s, bottom: AppSpace.xxs),
          const Muted('연한 색 = 쉬는 날(기록으로 인정)', bottom: 0),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Muted('이번 주 운동 완료율', bottom: AppSpace.xxs),
          Text.rich(TextSpan(children: [
            TextSpan(text: '$done', style: AppText.number),
            TextSpan(text: ' / ${demo.workoutDaysThisWeek}일 완료'),
          ])),
          ProgressBar(done / demo.workoutDaysThisWeek),
          Muted('이번 주 루틴 ${demo.workoutDaysThisWeek}일 기준이에요. 휴식일과 쉬기 모드 기간은 빼고 계산해요.', bottom: 0),
        ]),
      ),
      // demo 값이 바뀌면 다시 그리도록 const를 붙이지 않는다
      // ignore: prefer_const_constructors
      WeightTrendCard(),
      // ignore: prefer_const_constructors
      ExerciseTrendCard(),
      PartSetsCard(),
      const Muted('통계는 나에게만 보여요. 그래프의 점을 누르면 그날 기록이 보여요.'),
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

/// 배지 한 줄: 받음은 청록 체크, 아직은 회색 자물쇠
class _BadgeRow extends StatelessWidget {
  const _BadgeRow(this.badge);
  final (String, bool, String) badge;

  @override
  Widget build(BuildContext context) {
    final (name, earned, how) = badge;
    // 글씨 크기를 따라 동그라미와 아이콘도 커지게 (디자인 리뷰 12/02 #3)
    final circle = scaledIcon(context, 36, max: 56);
    return LineRow(
      left: Row(children: [
        Container(
          width: circle,
          height: circle,
          decoration: BoxDecoration(shape: BoxShape.circle, color: earned ? AppColors.primary : AppColors.track),
          child: Icon(earned ? Icons.check : Icons.lock_outline,
              size: scaledIcon(context, 20, max: 32), color: earned ? Colors.white : AppColors.textSub),
        ),
        const SizedBox(width: AppSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: AppText.bodyStrong),
            Muted(earned ? '받았어요' : how, bottom: 0),
          ]),
        ),
      ]),
    );
  }
}

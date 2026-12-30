import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const _weekdayNames = ['월', '화', '수', '목', '금', '토', '일'];

/// k일 전 칸의 요일 이름(0이면 '오늘')과 기록 여부. 홈과 내 기록이 같은 계산을 쓴다 (리뷰 12/10 #1)
String recentDayName(int k) => k == 0 ? '오늘' : _weekdayNames[demo.today.subtract(Duration(days: k)).weekday - 1];

/// 하루의 표시: 운동한 날, 쉬는 날(연속 기록은 이어짐), 안 한 날
enum DayMark { workout, rest, none }

/// [ago]일 전이 어떤 날인지. 최근 7일 동그라미와 내 기록 달력이 같은 계산을 쓴다 (결정 dd1215-restday)
DayMark dayMarkAgo(int ago) {
  final date = demo.today.subtract(Duration(days: ago));
  // 실제 회원은 폰에 남은 내 기록만. 아래의 예시 날짜는 둘러보기·데모용
  if (demo.usesRealRecords) {
    if (ago == 0 ? demo.workoutDone : ago > 0 && demo.didWorkoutOn(date)) return DayMark.workout;
    return ago > 0 && demo.isRealRestDay(date) ? DayMark.rest : DayMark.none;
  }
  // 어제 하던 운동을 나중에 기록으로 남긴 날도 운동한 날 (결정 d1211-1)
  if (recentDoneDaysAgo.contains(ago) || (ago == 0 && demo.workoutDone) || (ago > 0 && demo.didWorkoutOn(date))) {
    return DayMark.workout;
  }
  return recentRestDaysAgo.contains(ago) ? DayMark.rest : DayMark.none;
}

/// 최근 7일 칸의 표시. 식단만 올려도 연속 기록에 들어가서 채운다
DayMark recentDayMark(int k) {
  if (k == 0 && demo.recordedToday) return DayMark.workout;
  if (demo.usesRealRecords && k > 0 && demo.recordedMealAgo(k)) return DayMark.workout;
  return dayMarkAgo(k);
}

/// 홈의 연속 기록을 최근 7일 동그라미로 보여 준다 (사용자 요청 2026-12-07).
/// 운동한 날은 진한 청록에 불꽃, 쉬는 날은 달력처럼 연한 청록에 '쉼', 안 한 날은 회색, 오늘은 테두리 (결정 dd1215-restday).
/// 홈의 연속 기록 줄 안에 들어가 그 줄을 누르면 내 기록으로
class StreakWeek extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  StreakWeek({super.key, this.top = AppSpace.s});

  /// 위 여백. 내 기록에서는 '최근 7일' 글자 바로 아래라 0 (디자인 리뷰 12/14 #1)
  final double top;

  @override
  Widget build(BuildContext context) {
    final wanted = scaledIcon(context, 32, max: 48);
    final marks = [for (var k = 0; k < 7; k++) recentDayMark(k)];
    // 운동 수는 달력과 같게 센다. 식단만 올린 오늘은 불꽃은 켜지지만 운동한 날은 아니다 (디자인 리뷰 12/19 #1)
    final workouts = [for (var k = 0; k < 7; k++) dayMarkAgo(k)].where((m) => m == DayMark.workout).length;
    final mealOnly = demo.recordedToday && !demo.workoutDone;
    final rests = marks.where((m) => m == DayMark.rest).length;
    return Semantics(
      label: '최근 7일 중 운동 $workouts일, 쉼 $rests일${mealOnly ? ', 오늘 식단 기록함' : ''}',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.only(top: top),
          // 큰 글씨·좁은 폰에서 동그라미가 서로 붙지 않게 한 칸 폭보다 작게, 윗선은 나란히 (디자인 리뷰 12/19 #2)
          child: LayoutBuilder(builder: (context, box) {
            final size = math.min(wanted, box.maxWidth / 7 - AppSpace.xs);
            // 첫 동그라미와 마지막 동그라미가 글·카드의 양 끝선에 닿게
            return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var k = 6; k >= 0; k--)
                SizedBox(
                  width: size,
                  child: _Day(
                    name: recentDayName(k),
                    mark: marks[k],
                    today: k == 0,
                    size: size,
                  ),
                ),
            ]);
          }),
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.name, required this.mark, required this.today, required this.size});
  final String name;
  final DayMark mark;
  final bool today;
  final double size;

  @override
  Widget build(BuildContext context) {
    final done = mark == DayMark.workout, rest = mark == DayMark.rest;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      // 오늘 기록하면 불꽃이 톡 켜진다
      PopIn(
        on: done,
        child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // 안 한 날은 회색, 쉬는 날은 달력과 같은 연한 청록. 오늘 아직이면 채우지 않고 테두리만 (디자인 리뷰 12/15 #1, 결정 dd1215-restday)
          color: done ? AppColors.dayDone : rest ? AppColors.dayRest : (today ? null : AppColors.dayEmpty),
          border: today && !done ? Border.all(color: AppColors.dayToday, width: 2) : null,
        ),
        child: done
            ? Icon(Icons.local_fire_department, color: AppColors.streakFireOnDark, size: size * 0.6)
            : rest
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('쉼', style: AppText.caption.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
                  )
                : null,
        ),
      ),
      const SizedBox(height: AppSpace.xxs),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(name,
            style: AppText.caption.copyWith(
              color: today ? AppColors.text : AppColors.textSub,
              fontWeight: today ? FontWeight.w700 : FontWeight.w400,
            )),
      ),
    ]);
  }
}

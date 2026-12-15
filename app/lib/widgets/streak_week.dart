import 'package:flutter/material.dart';

import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const _weekdayNames = ['월', '화', '수', '목', '금', '토', '일'];

/// k일 전 칸의 요일 이름(0이면 '오늘')과 기록 여부. 홈과 내 기록이 같은 계산을 쓴다 (리뷰 12/10 #1)
String recentDayName(int k) => k == 0 ? '오늘' : _weekdayNames[demo.today.subtract(Duration(days: k)).weekday - 1];

/// 오늘 아직 안 했으면 어제까지가 연속 기록
/// 나중에 기록으로 남긴 날(어제 하던 운동)도 센다 (결정 d1211-1)
bool recentDayDone(int k) =>
    k == 0 ? demo.recordedToday : (k <= demo.streak - (demo.recordedToday ? 1 : 0) || demo.didWorkoutOn(demo.today.subtract(Duration(days: k))));

/// 홈의 연속 기록을 최근 7일 동그라미로 보여 준다 (사용자 요청 2026-12-07).
/// 기록한 날은 청록 동그라미에 불꽃, 오늘은 테두리. 홈의 연속 기록 줄 안에 들어가 그 줄을 누르면 내 기록으로
class StreakWeek extends StatelessWidget {
  const StreakWeek({super.key, this.top = AppSpace.s});

  /// 위 여백. 내 기록에서는 '최근 7일' 글자 바로 아래라 0 (디자인 리뷰 12/14 #1)
  final double top;

  @override
  Widget build(BuildContext context) {
    final size = scaledIcon(context, 32, max: 48);
    final doneCount = [for (var k = 0; k < 7; k++) recentDayDone(k)].where((d) => d).length;
    return Semantics(
      label: '최근 7일 중 $doneCount일 기록했어요',
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: Row(children: [
            for (var k = 6; k >= 0; k--)
              Expanded(
                child: _Day(
                  name: recentDayName(k),
                  done: recentDayDone(k),
                  today: k == 0,
                  size: size,
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.name, required this.done, required this.today, required this.size});
  final String name;
  final bool done;
  final bool today;
  final double size;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // 안 한 날은 회색. 연한 청록은 달력에서 '쉬는 날' 색이라 겹치지 않게. 오늘 아직이면 채우지 않고 테두리만 (디자인 리뷰 12/15 #1)
            color: done ? AppColors.dayDone : (today ? null : AppColors.dayEmpty),
            border: today && !done ? Border.all(color: AppColors.dayToday, width: 2) : null,
          ),
          child: done ? Icon(Icons.local_fire_department, color: AppColors.streakFireOnDark, size: size * 0.6) : null,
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

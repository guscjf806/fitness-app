import 'package:flutter/material.dart';

import '../routes.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const _weekdayNames = ['월', '화', '수', '목', '금', '토', '일'];

/// 홈의 연속 기록을 최근 7일 동그라미로 보여 준다 (사용자 요청 2026-12-07).
/// 기록한 날은 청록 동그라미에 불꽃, 오늘은 테두리. 누르면 내 기록(연속 기록)으로
class StreakWeek extends StatelessWidget {
  const StreakWeek({super.key});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    // 오늘 아직 안 했으면 어제까지가 연속 기록
    final pastDone = demo.streak - (demo.recordedToday ? 1 : 0);
    final size = scaledIcon(context, 32, max: 48);
    final doneCount = [for (var k = 0; k < 7; k++) k == 0 ? demo.recordedToday : k <= pastDone].where((d) => d).length;
    return Semantics(
      label: '최근 7일 중 $doneCount일 기록했어요',
      button: true,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => Navigator.pushNamed(context, Routes.records),
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.s),
            child: Row(children: [
              for (var k = 6; k >= 0; k--)
                Expanded(
                  child: _Day(
                    name: k == 0 ? '오늘' : _weekdayNames[today.subtract(Duration(days: k)).weekday - 1],
                    done: k == 0 ? demo.recordedToday : k <= pastDone,
                    today: k == 0,
                    size: size,
                  ),
                ),
            ]),
          ),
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
            color: done ? AppColors.primaryDark : AppColors.primarySoft,
            border: today && !done ? Border.all(color: AppColors.primaryDark, width: 2) : null,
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

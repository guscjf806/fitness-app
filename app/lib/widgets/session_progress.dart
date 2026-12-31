import 'package:flutter/material.dart';

import '../state/workout_session.dart';
import '../theme/app_theme.dart';

/// 종목마다 한 칸인 진행 막대. 세트를 마칠 때마다 차오르고, 누르면 그 종목으로 간다
class SessionProgress extends StatelessWidget {
  const SessionProgress({super.key, required this.session, required this.index, required this.onTap});
  final WorkoutSession session;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page - AppSpace.xxs),
        child: Row(children: [
          for (final (i, x) in session.items.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: '${i + 1}번째 ${x.name}, ${x.sets.length}세트 중 ${x.sets.where((s) => s.done).length}세트 완료',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () => onTap(i),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.bar),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: x.sets.where((s) => s.done).length / x.sets.length),
                        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        // 지금 하는 종목은 굵게
                        builder: (_, v, _) => LinearProgressIndicator(
                            value: v, minHeight: i == index ? 10 : 5, color: AppColors.primary, backgroundColor: i == index ? AppColors.primary.withValues(alpha: .3) : AppColors.track),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}

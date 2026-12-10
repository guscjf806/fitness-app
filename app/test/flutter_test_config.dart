import 'dart:async';

import 'package:fitness_app/state/demo_state.dart';

/// 모든 시험 파일 앞에서 한 번 돈다. '오늘'을 월요일 칸으로 고정해 시험 결과가 요일에 따라 바뀌지 않게 (리뷰 12/05 #2)
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  demo.todayOverride = 0;
  // 같은 월요일 날짜로. 내 기록 요일·달력이 이 날짜를 쓴다 (리뷰 12/10 #1)
  demo.dateOverride = DateTime(2026, 12, 7);
  await testMain();
}

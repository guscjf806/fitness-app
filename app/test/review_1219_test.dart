import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// 사용자 리뷰 12/19
void main() {
  final now = DateTime.now();
  final yesterday = DateTime(now.year, now.month, now.day - 1);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    demo.dateOverride = null; // 날짜가 바뀌는 시험이라 실제 오늘을 쓴다
    resetStaleSessionAsk();
  });
  tearDown(() {
    demo.logout();
    demo.stateDay = DateTime.now();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  testWidgets('#1 어제 완료한 운동은 다음 날 앱을 새로 켜도 운동한 날로 남고, 오늘은 빈 채로 시작한다', (tester) async {
    SharedPreferences.setMockInitialValues({'role': 'user', 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': true});
    await demo.load();
    expect(demo.workoutDone, isFalse);
    expect(demo.didWorkoutOn(yesterday), isTrue);
    expect(dayMarkAgo(1), DayMark.workout);
    expect(demo.didWorkoutOn(now), isFalse);
  });

  testWidgets('#1 완료를 취소했으면 다음 날 기록에 남지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({'role': 'user', 'consented': true, 'workoutDay': _key(yesterday), 'workoutDone': false});
    await demo.load();
    expect(demo.didWorkoutOn(yesterday), isFalse);
  });

  testWidgets('#1 오늘 완료한 운동은 오늘로만 세고 지난 날짜에 또 넣지 않는다', (tester) async {
    demo.update(() => demo.workoutDone = true);
    await demo.save();
    demo.workoutDone = false;
    await demo.load();
    expect(demo.workoutDone, isTrue);
    expect(demo.extraWorkoutDays, isEmpty);
  });
}

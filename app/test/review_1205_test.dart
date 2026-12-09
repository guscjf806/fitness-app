import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 사용자 리뷰 12/05
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });
  tearDown(() {
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
  });

  test('#1 먹었어요 고른 끼니와 양은 새로고침 뒤에도 남고, 날짜가 바뀌면 비운다', () async {
    demo.update(() {
      demo.eatenMeals.add('아침');
      demo.eatenAmounts['아침'] = '조금';
    });
    await demo.save();
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
    await demo.load();
    expect(demo.eatenMeals, contains('아침'));
    expect(demo.eatenAmount('아침'), '조금');
    expect(demo.mealPostedToday, isTrue);

    final p = await SharedPreferences.getInstance();
    await p.setString('workoutDay', '2000-1-1');
    demo.eatenMeals.clear();
    demo.eatenAmounts.clear();
    await demo.load();
    expect(demo.eatenMeals, isEmpty);
  });

  test('#2 오늘 칸은 실제 요일이고, 홈 오늘 루틴·식단·칼로리도 그 요일에서 가져온다', () {
    addTearDown(() => demo.todayOverride = 0);
    demo.todayOverride = null;
    expect(demo.todayIndex, DateTime.now().weekday - 1);
    demo.todayOverride = 5; // 토요일
    expect(demo.todayWorkout.title, demo.week[5].title);
    expect(demo.todayMeals, same(demo.mealsOn(5)));
    demo.eatenMeals.add('아침');
    final kcal = demo.mealsOn(5).firstWhere((m) => m.title == '아침').kcal;
    expect(demo.todayEatenKcal, kcal);
  });

  test('#3 보낸 지 7일이 지난 미션은 제목에서 이번 주를 뺀다', () {
    final sent = DateTime(2026, 12, 1);
    demo.missionSentAt['테스트'] = sent;
    addTearDown(() => demo.missionSentAt.remove('테스트'));
    expect(demo.missionTitle('테스트', sent.add(const Duration(days: 6))), '선생님이 준 이번 주 미션');
    expect(demo.missionTitle('테스트', sent.add(const Duration(days: 7))), '선생님이 준 미션');
    expect(demo.missionTitle('없는 회원', sent), '선생님이 준 이번 주 미션');
  });
}

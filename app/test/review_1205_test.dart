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
}

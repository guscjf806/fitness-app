import 'package:fitness_app/data/mock_stats.dart';
import 'package:fitness_app/logic/workout_stats.dart';
import 'package:fitness_app/screens/records.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/charts.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 통계 그래프 (사용자 결정 2026-12-24)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
  });
  tearDown(() {
    demo.logout();
    demo.dateOverride = DateTime(2026, 12, 7);
  });

  /// 그날 운동을 완료한 것으로 넣는다
  void keep(List<WorkoutRecord> records) {
    for (final r in records) {
      final day = '${r.day.year}-${r.day.month}-${r.day.day}';
      demo.workoutHistory[day] = r;
      demo.extraWorkoutDays.add(day);
    }
  }

  WorkoutSession session({String kg = '40', DateTime? at}) {
    final bench = SessionExercise('벤치프레스', '8~12개', 3);
    bench.sets[0]..kg = kg..reps = '10'..done = true;
    bench.sets[1]..kg = '42,5'..reps = '8'..done = true;
    bench.sets[2].kg = '60'; // 체크하지 않은 세트
    final push = SessionExercise('푸시업', '10개', 1)..sets.first.done = true;
    return WorkoutSession([bench, push], atHome: false, startedAt: at);
  }

  test('운동을 끝내면 체크한 세트만 그날 기록으로 남고, 완료를 취소하면 빠진다', () {
    demo.session = session();
    demo.update(demo.markWorkoutDone);
    final r = demo.workoutHistory.values.single;
    expect(r.items.first.sets, [(kg: 40.0, reps: 10), (kg: 42.5, reps: 8)]);
    expect(r.items.last.sets, [(kg: null, reps: 10)], reason: '맨몸은 무게가 없다');
    demo.update(demo.unmarkWorkoutDone);
    expect(demo.workoutHistory, isEmpty);
    expect(demo.session, isNotNull);
  });

  test('어제 운동으로 남긴 기록도 들어가고, 되돌리면 빠진다', () {
    final s = demo.session = session(at: DateTime.now().subtract(const Duration(days: 1)));
    demo.keepStaleSession();
    expect(demo.workoutHistory, hasLength(1));
    demo.undoKeepSession(s, hadRecord: false, weights: {});
    expect(demo.workoutHistory, isEmpty);
  });

  test('어제 완료를 취소하면 그래프에서 빠지고, 다시 표시하면 돌아온다 (리뷰 12/25 #1)', () {
    demo.dateOverride = DateTime(2026, 12, 8);
    keep([WorkoutRecord(DateTime(2026, 12, 7), [const ExerciseRecord('벤치프레스', [(kg: 40, reps: 10)])])]);
    expect(demo.shownHistory, hasLength(1));
    demo.markYesterday(false);
    expect(demo.shownHistory, isEmpty);
    demo.markYesterday(true);
    expect(demo.shownHistory, hasLength(1));
  });

  test('오늘 끝낸 운동은 바로 그래프에 들어간다', () {
    demo.session = session();
    demo.update(demo.markWorkoutDone);
    expect(demo.shownHistory, hasLength(1));
  });

  test('기록은 앱을 다시 켜도 남고, 로그아웃하면 지워진다', () async {
    demo.session = session();
    demo.update(demo.markWorkoutDone);
    demo.weightLogs = [WeightLog(DateTime(2026, 12, 1), 72.5)];
    await demo.save();
    demo.workoutHistory.clear();
    demo.weightLogs = [];
    await demo.load();
    expect(demo.workoutHistory.values.single.items.first.sets.last, (kg: 42.5, reps: 8));
    expect((demo.weightLogs.single.day, demo.weightLogs.single.kg), (DateTime(2026, 12, 1), 72.5));
    demo.logout();
    expect(demo.workoutHistory, isEmpty);
  });

  test('예전에 저장한 몸무게 날짜도 읽는다', () {
    final today = DateTime(2027, 1, 5);
    expect(WeightLog.parse('12월 24일|71.2', today)!.day, DateTime(2026, 12, 24));
    expect(WeightLog.parse('1월 3일|71.2', today)!.day, DateTime(2027, 1, 3));
    expect(WeightLog.parse('깨진 값', today), isNull);
  });

  test('지난주에 적은 몸무게는 고치지 않고 새로 쌓는다', () {
    demo.dateOverride = DateTime(2026, 12, 7); // 월요일
    demo.weightLogs = [WeightLog(DateTime(2026, 12, 6), 72)];
    expect(demo.weightLoggedThisWeek, isFalse);
    demo.weightLogs = [WeightLog(DateTime(2026, 12, 7), 72)];
    expect(demo.weightLoggedThisWeek, isTrue);
  });

  Future<void> openStats(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 9000);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const RecordsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(findText('통계'));
    await tester.pumpAndSettle();
  }

  testWidgets('지난 몸무게를 고치거나 지워도 지금 몸무게는 그대로다 (리뷰 12/25 #2)', (tester) async {
    demo.weightLogs = [WeightLog(DateTime(2026, 11, 23), 27.2), WeightLog(DateTime(2026, 11, 30), 72), WeightLog(DateTime(2026, 12, 7), 71)];
    demo.weight = '71';
    await openStats(tester);
    Future<void> pickFirst() async {
      await tester.tapAt(tester.getRect(find.byType(TrendLine)).centerLeft + const Offset(40, 0));
      await tester.pumpAndSettle();
      await tester.tap(findText('이 기록 고치기'));
      await tester.pumpAndSettle();
    }

    await pickFirst();
    expect(findText('11월 23일 몸무게 고치기'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '72.4');
    await tester.tap(findText('고치기'));
    await tester.pumpAndSettle();
    expect((demo.weightLogs.first.day, demo.weightLogs.first.kg), (DateTime(2026, 11, 23), 72.4));
    expect(demo.weight, '71');
    demo.weightLogs = [...demo.weightLogs];
    await pickFirst();
    await tester.tap(findText('이 기록 지우기'));
    await tester.pumpAndSettle();
    expect(demo.weightLogs, hasLength(2));
    expect(demo.weight, '71');
    await tester.tap(findText('되돌리기').last);
    await tester.pumpAndSettle();
    expect(demo.weightLogs, hasLength(3));
  });

  testWidgets('가장 최근 몸무게를 지우면 앞 기록이 지금 몸무게가 된다', (tester) async {
    demo.weightLogs = [WeightLog(DateTime(2026, 11, 23), 72), WeightLog(DateTime(2026, 11, 30), 92)];
    demo.weight = '92';
    await openStats(tester);
    await tester.tapAt(tester.getRect(find.byType(TrendLine)).centerRight - const Offset(10, 0));
    await tester.pumpAndSettle();
    await tester.tap(findText('이 기록 고치기'));
    await tester.pumpAndSettle();
    await tester.tap(findText('이 기록 지우기'));
    await tester.pumpAndSettle();
    expect(demo.weight, '72');
  });

  testWidgets('맨몸 운동은 무게 그래프 없이 개수만, 버티기는 초로 비교한다', (tester) async {
    WorkoutRecord plank(int day, List<int> sec) =>
        WorkoutRecord(DateTime(2026, 12, day), [ExerciseRecord('플랭크', [for (final s in sec) (kg: null, reps: s)], unit: '초')]);
    keep([plank(1, [30, 30, 30]), plank(4, [40, 35])]);
    await openStats(tester);
    expect(find.byType(TrendLine), findsNothing);
    expect(findText('75초'), findsOneWidget);
    expect(findText('지난번보다 15초 적어요'), findsOneWidget);
    final bars = tester.widget<SetCompareBars>(find.byType(SetCompareBars));
    expect((bars.before.length, bars.now.length), (3, 2));
  });

  testWidgets('6세트여도 세트 사이가 8 이상 떨어진다 (디자인 리뷰 12/25 #2)', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Center(child: SizedBox(width: 296, child: SetCompareBars(before: [9, 9, 9, 9, 9, 9], now: [8, 8, 8, 8, 8, 8], unit: '회')))));
    final bars = [for (final e in find.byWidgetPredicate((w) => w is Container && w.decoration != null).evaluate()) tester.getRect(find.byWidget(e.widget))];
    expect(bars, hasLength(12));
    expect(bars[2].left - bars[1].right, greaterThanOrEqualTo(7.9));
  });

  test('부위별 세트는 월요일부터 세고, 삼두·이두는 팔로 묶는다', () {
    WorkoutRecord on(int day, String name, int sets) =>
        WorkoutRecord(DateTime(2026, 12, day), [ExerciseRecord(name, [for (var i = 0; i < sets; i++) (kg: 10, reps: 10)])]);
    final parts = setsByPart([on(6, '벤치프레스', 9), on(7, '벤치프레스', 4), on(13, '트라이셉스 푸시다운', 3), on(14, '벤치프레스', 2)], DateTime(2026, 12, 16));
    expect(parts, {'가슴': (4, 2), '팔': (3, 0)});
  });

  test('예시 기록의 운동 이름은 모두 앱에 있는 이름이다', () {
    expect(setsByPart(exampleHistory(demo.today), demo.today).keys, ['가슴', '등', '하체']);
  });

  test('눈금은 값을 모두 담고 여섯 줄을 넘지 않는다', () {
    for (final v in [[71.2, 73.8], [40.0, 47.5], [50.0, 50.0], [0.0, 0.0], [20.0, 180.0], [2.5, 100.0]]) {
      final (low, high, step) = chartScale(v);
      expect(low, lessThanOrEqualTo(v.first));
      expect(high, greaterThan(v.last));
      expect((high - low) / step, lessThanOrEqualTo(5));
    }
  });

  testWidgets('기록이 없으면 그래프 대신 안내가 보인다', (tester) async {
    await openStats(tester);
    expect(find.byType(TrendLine), findsNothing);
    expect(findTextContaining('몸무게를 두 번 이상 기록하면'), findsOneWidget);
    expect(findTextContaining('점을 누르면'), findsNothing);
    expect(findTextContaining('같은 운동을 두 번 이상'), findsOneWidget);
  });

  testWidgets('종목을 고르면 그래프가 바뀌고, 점을 누르면 그날 값이 보인다', (tester) async {
    demo.weightLogs = exampleWeightLogs(demo.today);
    keep(exampleHistory(demo.today));
    await openStats(tester);
    expect(find.byType(TrendLine), findsNWidgets(2));
    expect(findText('10월 19일보다 2.6kg 줄었어요'), findsOneWidget);
    expect(findText('10월 19일보다 7.5kg 무거워졌어요'), findsOneWidget);
    // 개수 2안: 지난번과 세트별로 비교
    final last = exercisePoints(exampleHistory(demo.today), '벤치프레스');
    expect(findText('${last.last.total}회'), findsOneWidget);
    expect(tester.widget<SetCompareBars>(find.byType(SetCompareBars)).before, last[6].reps);
    await tester.tap(findText('랫 풀다운'));
    await tester.pumpAndSettle();
    expect(findText('10월 19일보다 10kg 무거워졌어요'), findsOneWidget);
    final box = tester.getRect(find.byType(TrendLine).first);
    await tester.tapAt(box.centerLeft + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(findText('73.8kg'), findsOneWidget);
    expect(findText('10월 19일 기록'), findsOneWidget);
    // 같은 점을 다시 누르면 풀린다 (디자인 리뷰 12/25 #1)
    await tester.tapAt(box.centerLeft + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(findText('10월 19일 기록'), findsNothing);
    // 화면을 내리려고 댄 손은 고르지 않고, 옆으로 끌면 고른다
    final finger = await tester.startGesture(box.center);
    await tester.pump(const Duration(milliseconds: 200));
    await finger.moveBy(const Offset(0, -60));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.widget<TrendLine>(find.byType(TrendLine).first).selected, isNull);
    await tester.drag(find.byType(TrendLine).first, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<TrendLine>(find.byType(TrendLine).first).selected, isNotNull);
  });
}

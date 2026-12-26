/// 둘러보기에서 보여 주는 예시 통계. 로그인하면 내 기록만 보인다
library;

import '../state/demo_state.dart';
import '../state/workout_session.dart';

DateTime _ago(DateTime today, int days) => DateTime(today.year, today.month, today.day - days);

List<WeightLog> exampleWeightLogs(DateTime today) => [
      for (final (i, kg) in const [73.8, 73.5, 73.1, 72.6, 72.7, 72.0, 71.5, 71.2].indexed) WeightLog(_ago(today, (7 - i) * 7), kg),
    ];

List<WorkoutRecord> exampleHistory(DateTime today) => [
      for (var i = 0; i < 8; i++)
        WorkoutRecord(_ago(today, (7 - i) * 7), [
          for (final (name, kgs, sets) in const [
            ('벤치프레스', [40.0, 40.0, 42.5, 42.5, 45.0, 45.0, 45.0, 47.5], 4),
            ('바벨 스쿼트', [50.0, 55.0, 55.0, 60.0, 60.0, 60.0, 65.0, 65.0], 4),
            ('랫 풀다운', [35.0, 35.0, 35.0, 40.0, 40.0, 40.0, 40.0, 45.0], 3),
          ])
            ExerciseRecord(name, [for (var s = 0; s < sets - (i == 6 ? 1 : 0); s++) (kg: kgs[i], reps: i.isEven ? 10 : 10 - (s + 1) ~/ 2)]),
        ]),
    ];

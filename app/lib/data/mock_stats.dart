/// 둘러보기에서 보여 주는 예시 통계. 로그인하면 내 기록만 보인다
library;

import '../state/demo_state.dart';
import '../state/workout_session.dart';

DateTime _ago(DateTime today, int days) => DateTime(today.year, today.month, today.day - days);

/// 마지막 값은 예시 몸 정보의 몸무게(72kg)와 같다 (디자인 리뷰 12/26 #2)
List<WeightLog> exampleWeightLogs(DateTime today) => [
      for (final (i, kg) in const [74.6, 74.3, 73.9, 73.4, 73.5, 72.8, 72.3, 72.0].indexed) WeightLog(_ago(today, (7 - i) * 7), kg),
    ];

/// 달력의 운동한 날(recentDoneDaysAgo의 4·11·18·25일 전)과 맞춘다 (디자인 리뷰 12/26 #2)
List<WorkoutRecord> exampleHistory(DateTime today) => [
      for (var i = 0; i < 8; i++)
        WorkoutRecord(_ago(today, (7 - i) * 7 + 4), [
          for (final (name, kgs, sets) in const [
            ('벤치프레스', [40.0, 40.0, 42.5, 42.5, 45.0, 45.0, 45.0, 47.5], 4),
            ('바벨 스쿼트', [50.0, 55.0, 55.0, 60.0, 60.0, 60.0, 65.0, 65.0], 4),
            ('랫 풀다운', [35.0, 35.0, 35.0, 40.0, 40.0, 40.0, 40.0, 45.0], 3),
          ])
            ExerciseRecord(name, [for (var s = 0; s < sets - (i == 6 ? 1 : 0); s++) (kg: kgs[i], reps: i.isEven ? 10 : 10 - (s + 1) ~/ 2)]),
        ]),
    ];

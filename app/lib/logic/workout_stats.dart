/// 내 기록 > 통계의 그래프에 쓰는 계산. 그림은 widgets/charts.dart
library;

import '../data/exercise_lookup.dart';
import '../state/workout_session.dart';

/// 한 종목을 한 날에 한 기록
class ExercisePoint {
  const ExercisePoint(this.day, this.maxKg, this.reps, this.unit);
  final DateTime day;

  /// 그날 가장 무거운 무게. 무게를 적지 않았으면 null
  final double? maxKg;

  /// 세트마다 한 개수(버티기는 초)
  final List<int> reps;
  final String unit;
  int get total => reps.fold(0, (a, b) => a + b);
}

/// [name] 종목의 기록. 오래된 날부터
List<ExercisePoint> exercisePoints(List<WorkoutRecord> history, String name) {
  final out = <ExercisePoint>[];
  for (final r in [...history]..sort((a, b) => a.day.compareTo(b.day))) {
    final same = r.items.where((x) => x.name == name);
    final sets = [for (final x in same) ...x.sets];
    if (sets.isEmpty) continue;
    final kgs = [for (final s in sets) ?s.kg];
    out.add(ExercisePoint(r.day, kgs.isEmpty ? null : kgs.reduce((a, b) => a > b ? a : b), [for (final s in sets) s.reps], same.first.unit));
  }
  return out;
}

/// 두 번 이상 기록해 비교할 수 있는 종목. 많이 한 것부터
List<String> trackedExercises(List<WorkoutRecord> history) {
  final count = <String, int>{};
  for (final name in {for (final r in history) for (final x in r.items) x.name}) {
    final n = exercisePoints(history, name).length;
    if (n >= 2) count[name] = n;
  }
  return count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
}

const statParts = ['가슴', '등', '하체', '어깨', '팔', '코어', '전신'];

/// 부위별로 끝낸 세트 수 (지난주, 이번 주). 한 주는 월요일부터. 둘 다 0인 부위는 뺀다
Map<String, (int last, int now)> setsByPart(List<WorkoutRecord> history, DateTime today) {
  final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
  final lastMonday = DateTime(monday.year, monday.month, monday.day - 7);
  final last = <String, int>{}, now = <String, int>{};
  for (final r in history) {
    if (r.day.isBefore(lastMonday)) continue;
    final week = r.day.isBefore(monday) ? last : now;
    for (final x in r.items) {
      final part = exerciseByName(x.name)?.part;
      if (part == null) continue;
      final key = part == '삼두' || part == '이두' ? '팔' : part;
      week[key] = (week[key] ?? 0) + x.sets.length;
    }
  }
  return {
    for (final p in statParts)
      if (last.containsKey(p) || now.containsKey(p)) p: (last[p] ?? 0, now[p] ?? 0),
  };
}

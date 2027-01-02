/// PT 회원의 일주일 개인운동 루틴 (사용자 요청 2026-12-29, docs/AI_일지_설계.md 5번).
/// 배운 운동·최고 기록·운동할 날은 앱이 계산하고, AI는 고르고 나누기만 한다. 받은 답은 앱이 다시 검사한다
library;

import '../data/exercise_match.dart';
import '../data/mock_data.dart';
import 'log_memo.dart';
import 'pt_records.dart';

/// 개인운동은 종목마다 늘 4세트 (선생님 작업 방식)
const routineSets = 4;

/// 수업에서 배운 종목 하나
class Learned {
  const Learned({required this.key, required this.name, required this.part, required this.best, required this.helped, required this.daysAgo, required this.isNew, required this.avoidFor});
  final String key;
  final String name;

  /// 앱에 없는 종목이면 비어 있다
  final String part;
  final LogSet best;

  /// 혼자 한 기록 없이 선생님이 도와준 세트뿐인지
  final bool helped;
  final int daysAgo;

  /// 최근 7일 수업에서 처음 배웠는지
  final bool isNew;

  /// 이 부위가 아프면 뺀다. 앱에 없는 종목이면 알 수 없어 null
  final List<String>? avoidFor;

  LogItem toItem({bool linked = false}) => LogItem.of(name, [
        LogSet(
            kg: best.kg, reps: best.reps, sets: routineSets, seconds: best.seconds, bar: best.bar, perSide: best.perSide,
            // '한쪽'(한 팔·한 다리씩)만 남기고 '보조', '최고'는 그날의 말이라 뺀다
            note: best.note.contains('한쪽') ? '한쪽' : ''),
      ], linked: linked);
}

/// 일지에서 배운 종목을 모은다. [logs]는 최근 일지가 앞
List<Learned> learnedFrom(List<WorkoutLog> logs) {
  final sets = <String, List<LogSet>>{};
  final names = <String, String>{};
  final first = <String, DateTime>{}, last = <String, DateTime>{};
  for (final log in logs) {
    final day = logDateOf(log.date);
    for (final x in log.items) {
      final key = exerciseKey(x.name);
      names.putIfAbsent(key, () => x.name.replaceAll('(직접 추가)', '').trim());
      (sets[key] ??= []).addAll(x.records);
      last.putIfAbsent(key, () => day);
      first[key] = day;
    }
  }
  final weekAgo = DateTime(todayDate.year, todayDate.month, todayDate.day - 7);
  // 첫 수업만 받은 회원은 모두 새 종목이라 따로 표시하지 않는다
  final hasOlder = first.values.any((d) => d.isBefore(weekAgo));
  return [
    for (final MapEntry(:key, value: name) in names.entries)
      if (bestRecord(name, sets[key]!) case final best?)
        Learned(
          key: key,
          name: name,
          part: matchExercise(name)?.part ?? '',
          best: best.set,
          helped: best.helped,
          daysAgo: (todayDate.difference(last[key]!).inHours / 24).round(),
          isNew: hasOlder && !first[key]!.isBefore(weekAgo),
          avoidFor: matchExercise(name)?.avoidFor,
        ),
  ];
}

String comboKey(Iterable<String> keys) => (keys.toList()..sort()).join('+');

/// 수업에서 묶어서 해 본 조합 (종목 열쇠의 묶음)
Map<String, List<String>> learnedCombos(List<WorkoutLog> logs) => {
      for (final log in logs)
        for (final (at, size) in groupsOf(log.items.length, (i) => log.items[i].linked))
          if ({for (final x in log.items.sublist(at, at + size)) exerciseKey(x.name)} case final keys when keys.length > 1) comboKey(keys): keys.toList(),
    };

/// 수업 요일 (1=월 … 6=토)과, 아직 안 정해졌는지
typedef ClassDays = ({Set<int> days, bool undecided});

/// 회원마다 정해 두는 것. 불편한 부위는 앱에서만 쓰고 AI로 보내지 않는다
class RoutinePrefs {
  /// 손으로 고친 주(월요일)의 수업 요일. 다른 주는 예약에서 가져온다 (리뷰 12/31 #2)
  final Map<DateTime, ClassDays> classDays = {};

  /// 그 주의 수업 요일. 고치지 않았으면 예약([booked])대로, 예약이 없으면 아직 모르는 것으로 본다
  ClassDays classDaysOf(DateTime week, Set<int> booked) => classDays[week] ?? (days: booked, undecided: booked.isEmpty);

  bool split = true;
  bool superset = false;
  String goal = routineGoals.first;
  final Set<String> pains = {};
  String note = '';

  Map<String, Object?> toJson() =>
      {
        'weekDays': [for (final e in classDays.entries) {'week': e.key.toIso8601String(), 'days': e.value.days.toList(), 'undecided': e.value.undecided}],
        'split': split, 'superset': superset, 'goal': goal, 'pains': pains.toList(), 'note': note,
      };

  /// 지난 주의 요일은 버린다. 예전에 저장한, 주가 없는 요일도 이어 쓰지 않는다
  static RoutinePrefs fromJson(Map<String, dynamic> j) => RoutinePrefs()
    ..classDays.addAll({
      for (final w in (j['weekDays'] as List? ?? const []).cast<Map<String, dynamic>>())
        if (DateTime.parse(w['week'] as String) case final week when !week.isBefore(routineWeek(next: false)))
          week: (days: (w['days'] as List).cast<int>().toSet(), undecided: w['undecided'] as bool),
    })
    ..split = j['split'] as bool
    ..superset = j['superset'] as bool
    ..goal = routineGoals.contains(j['goal']) ? j['goal'] as String : routineGoals.first
    ..pains.addAll((j['pains'] as List).cast<String>().where(routinePains.contains))
    ..note = j['note'] as String;
}

const routineGoals = ['근육', '감량', '체력'];
const routinePains = ['목', '어깨', '팔꿈치', '손목', '허리', '무릎', '발목'];

/// 그 주 월요일. [next]면 다음 주
DateTime routineWeek({required bool next}) => DateTime(todayDate.year, todayDate.month, todayDate.day - todayDate.weekday + 1 + (next ? 7 : 0));

/// 개인운동을 할 날: 수업 날·일요일·지난 날을 뺀다. 수업이 안 정해졌으면 주 3일
List<DateTime> routineDays(DateTime monday, Set<int> classDays, {required bool undecided}) {
  final open = [
    for (var i = 0; i < 6; i++)
      if (DateTime(monday.year, monday.month, monday.day + i) case final d when !d.isBefore(todayDate) && (undecided || !classDays.contains(d.weekday))) d,
  ];
  return !undecided || open.length <= 3 ? open : [for (var i = 0; i < 3; i++) open[i * open.length ~/ 3]];
}

/// 3분할의 돌아가는 순서. AI에게 맡기면 부위가 섞여서 앱이 날짜마다 정한다
const routineSplit = [
  ['등', '어깨'],
  ['가슴', '이두', '삼두'],
  ['하체', '어깨'],
];

/// 마지막 수업 다음 부위부터, 수업 날까지 넣어 차례로 돌린다. 그래서 수업 부위와 앞뒤 날이 겹치지 않는다
Map<DateTime, List<String>> splitDays(List<DateTime> dates, List<WorkoutLog> logs, Set<String> learnedParts) {
  // 어깨는 두 부위에 있어 큰 부위로만 센다. 배운 운동이 없는 부위는 건너뛴다
  final turns = [for (final t in routineSplit) if (t.any((p) => p != '어깨' && learnedParts.contains(p))) t];
  if (turns.isEmpty) return const {};
  final counts = [for (final _ in turns) 0];
  for (final x in logs.firstOrNull?.items ?? const <LogItem>[]) {
    final part = matchExercise(x.name)?.part;
    final at = part == '어깨' ? -1 : turns.indexWhere((t) => t.contains(part));
    if (at >= 0) counts[at]++;
  }
  var last = 0;
  for (var i = 1; i < counts.length; i++) {
    if (counts[i] > counts[last]) last = i;
  }
  return {for (final (i, d) in ([...dates]..sort()).indexed) d: turns[(last + 1 + i) % turns.length]};
}

/// 짤 때 쓴 설정과 지금 설정이 달라졌으면 알리는 말. 같으면 빈 글 (리뷰 12/30 #1)
String changedNote(Map<String, String> made, Map<String, String> now) {
  // 지금 설정에 없는 것은 견줄 수 없으니 넘어간다
  final names = [for (final e in made.entries) if (now[e.key] case final v? when v != e.value) e.key];
  if (names.isEmpty) return '';
  // 둘이면 '부위와 요일이', 더 많으면 쉼표로
  final text = names.length == 2 ? '${names.first}${_endsOpen(names.first) ? '와' : '과'} ${names.last}' : names.join(', ');
  return '$text${_endsOpen(names.last) ? '가' : '이'} 바뀌었어요. 다시 짜 주세요';
}

/// 받침 없이 끝나는 한글인지
bool _endsOpen(String s) => (s.runes.last - 0xAC00) % 28 == 0;

const basisPains = '불편한 부위';
const basisDays = '수업 요일';

/// 고른 순서가 달라도 같은 값이 되게 정해진 순서로 적는다
String painsKey(Set<String> pains) => routinePains.where(pains.contains).join('·');

class RoutineDay {
  const RoutineDay(this.date, this.items, {this.aiPart = ''});
  final DateTime date;
  final List<LogItem> items;

  /// 앱에 없는 종목만 있는 날에 쓰는 부위 이름
  final String aiPart;

  /// 종목을 바꾸면 부위 이름도 따라 바뀌게 종목에서 만든다
  String get part {
    final parts = {for (final x in items) ?matchExercise(x.name)?.part};
    return parts.isEmpty ? aiPart : parts.join(' + ');
  }

  /// '월요일 (12/28) 등 + 어깨'
  String get title => '${dayLabels[date.weekday - 1]}요일 (${date.month}/${date.day})${part.isEmpty ? '' : ' $part'}';

  /// 종목을 바꾸거나([item]) 뺀다(null). 묶음이 배우지 않은 조합이 되지 않게 묶음은 푼다
  RoutineDay replace(int at, LogItem? item) {
    final (start, size) = groupsOf(items.length, (i) => items[i].linked).firstWhere((g) => at >= g.$1 && at < g.$1 + g.$2);
    final keep = item != null && exerciseKey(item.name) == exerciseKey(items[at].name);
    LogItem free(LogItem x) => keep ? x : LogItem.of(x.name, x.records);
    return RoutineDay(date, [
      for (final (i, x) in items.indexed)
        if (i != at)
          i >= start && i < start + size ? free(x) : x
        else if (item != null)
          LogItem.of(item.name, item.records, linked: keep && x.linked),
    ], aiPart: aiPart);
  }

  Map<String, Object?> toJson() => {'date': date.toIso8601String(), 'items': [for (final x in items) x.toJson()], 'aiPart': aiPart};

  factory RoutineDay.fromJson(Map<String, dynamic> j) =>
      RoutineDay(DateTime.parse(j['date'] as String), [for (final x in j['items'] as List) LogItem.fromJson(x as Map<String, dynamic>)], aiPart: j['aiPart'] as String);

  RoutineDay add(LogItem item) => RoutineDay(date, [...items, item], aiPart: aiPart);
}

/// '확인해 주세요'를 지금 목록으로 다시 계산할 때 쓰는, 짤 때의 사실 (디자인 리뷰 12/30 #2)
class RoutineFacts {
  const RoutineFacts({this.hasCombos = false, this.fresh = const {}, this.helped = const {}, this.lastDays = const [], this.notes = const []});

  /// 배운 슈퍼세트가 있어 넣어 달라고 했는지
  final bool hasCombos;

  /// 새로 배운 종목과 보조한 기록뿐인 종목 (열쇠 → 이름)
  final Map<String, String> fresh;
  final Map<String, String> helped;

  /// 지난 루틴의 날마다 종목 열쇠
  final List<Set<String>> lastDays;

  /// 목록을 고쳐도 바뀌지 않는 말
  final List<String> notes;

  Map<String, Object?> toJson() => {'hasCombos': hasCombos, 'fresh': fresh, 'helped': helped, 'lastDays': [for (final d in lastDays) d.toList()], 'notes': notes};

  factory RoutineFacts.fromJson(Map<String, dynamic> j) => RoutineFacts(
        hasCombos: j['hasCombos'] as bool, fresh: (j['fresh'] as Map).cast<String, String>(), helped: (j['helped'] as Map).cast<String, String>(),
        lastDays: [for (final d in j['lastDays'] as List) (d as List).cast<String>().toSet()], notes: (j['notes'] as List).cast<String>(),
      );
}

class PtRoutine {
  const PtRoutine({required this.week, required this.days, this.notice = '', this.caution = '', this.reason = '', this.facts = const RoutineFacts(), this.classParts = const {}, this.basis = const {}});

  /// 그 주 월요일
  final DateTime week;
  final List<RoutineDay> days;

  /// 맨 끝 공지 멘트. 선생님이 적은 그대로
  final String notice;

  /// 불편한 부위가 있을 때의 주의 멘트
  final String caution;

  /// 선생님만 보는 설명
  final String reason;
  final RoutineFacts facts;

  /// 선생님이 확인할 점. 운동을 고치면 따라 바뀐다
  List<String> get checks {
    Set<String> keys(RoutineDay d) => {for (final x in d.items) exerciseKey(x.name)};
    final all = {for (final d in days) ...keys(d)};
    final missed = [for (final e in facts.fresh.entries) if (!all.contains(e.key)) e.value];
    final helped = [for (final e in facts.helped.entries) if (all.contains(e.key)) e.value];
    return [
      for (final d in days)
        if (d.items.isEmpty) '${dayLabels[d.date.weekday - 1]}요일에 넣은 운동이 없어요' else if (d.items.length < 4) '${dayLabels[d.date.weekday - 1]}요일은 ${d.items.length}종목뿐이에요',
      if (facts.hasCombos && !days.any((d) => d.items.any((x) => x.linked))) '배운 슈퍼세트가 하나도 안 들어갔어요',
      if (missed.isNotEmpty) '새로 배웠는데 빠진 운동: ${missed.join(', ')}',
      if (helped.isNotEmpty) '${helped.join(', ')}: 보조한 기록뿐이에요. 혼자 할 수 있는 무게인지 봐 주세요',
      for (final d in days)
        if (d.items.isNotEmpty && facts.lastDays.any((o) => o.length == keys(d).length && o.containsAll(keys(d)))) '${dayLabels[d.date.weekday - 1]}요일은 지난 루틴과 종목이 같아요',
      ...facts.notes,
    ];
  }

  /// 짤 때 짐작한 수업 날의 부위. 수업루틴이 이어서 쓴다
  final Map<DateTime, List<String>> classParts;

  /// 짤 때 쓴 설정. 그 뒤에 바뀌었는지 본다
  final Map<String, String> basis;

  PtRoutine copyWith({List<RoutineDay>? days, String? notice}) =>
      PtRoutine(week: week, days: days ?? this.days, notice: notice ?? this.notice, caution: caution, reason: reason, facts: facts, classParts: classParts, basis: basis);

  Map<String, Object?> toJson() => {
        'week': week.toIso8601String(), 'days': [for (final d in days) d.toJson()], 'notice': notice, 'caution': caution, 'reason': reason,
        'facts': facts.toJson(), 'classParts': {for (final e in classParts.entries) e.key.toIso8601String(): e.value}, 'basis': basis,
      };

  factory PtRoutine.fromJson(Map<String, dynamic> j) => PtRoutine(
        week: DateTime.parse(j['week'] as String),
        days: [for (final d in j['days'] as List) RoutineDay.fromJson(d as Map<String, dynamic>)],
        notice: j['notice'] as String, caution: j['caution'] as String, reason: j['reason'] as String,
        facts: RoutineFacts.fromJson(j['facts'] as Map<String, dynamic>),
        classParts: {for (final e in (j['classParts'] as Map<String, dynamic>).entries) DateTime.parse(e.key): (e.value as List).cast<String>()},
        basis: (j['basis'] as Map).cast<String, String>(),
      );
}

/// AI를 부르기 전에 앱이 정리한 재료
class RoutineInput {
  RoutineInput._(this.learned, this.usable, this.combos, this.days, this.request, this.week, this.prefs, this.last, this.guess, this.classParts, this.basis);

  /// [logs]는 최근이 앞. [last]는 지난번에 짠 루틴
  factory RoutineInput.of({required String member, required List<WorkoutLog> logs, required RoutinePrefs prefs, required DateTime week, required Set<int> classDays, required bool undecided, PtRoutine? last}) {
    final learned = learnedFrom(logs);
    // 불편한 부위에 부담이 가거나, 앱에 없어 알 수 없는 종목은 뺀다
    final usable = prefs.pains.isEmpty ? learned : [for (final x in learned) if (x.avoidFor != null && !x.avoidFor!.any(prefs.pains.contains)) x];
    final id = {for (final (i, x) in usable.indexed) x.key: i};
    final combos = [
      if (prefs.superset)
        for (final keys in learnedCombos(logs).values)
          if (keys.every(id.containsKey)) keys,
    ];
    final days = routineDays(week, classDays, undecided: undecided);
    // 앞으로 있을 수업 날도 순서에 넣는다
    final classes = [
      if (!undecided)
        for (final w in classDays.toList()..sort())
          if (DateTime(week.year, week.month, week.day + w - 1) case final d when !d.isBefore(todayDate)) d,
    ];
    final parts = prefs.split ? splitDays([...days, ...classes], logs, {for (final x in usable) x.part}) : const <DateTime, List<String>>{};
    String partsOf(DateTime d) => (parts[d] ?? const []).join('+').replaceAll('이두+삼두', '팔');
    final lastKeys = {for (final d in last?.days ?? const <RoutineDay>[]) for (final x in d.items) exerciseKey(x.name)};
    String clean(String s, int max) {
      final t = s.replaceAll(member, '회원');
      return t.length <= max ? t : t.substring(0, max);
    }

    return RoutineInput._(learned, usable, {for (final c in combos) comboKey(c)}, days, {
      'goal': prefs.goal,
      'split': prefs.split,
      'note': clean(prefs.note.trim(), 300),
      'days': [for (final (i, d) in days.indexed) {'id': i, 'weekday': dayLabels[d.weekday - 1], 'parts': parts[d] ?? const <String>[]}],
      'classDays': [for (final d in classes) dayLabels[d.weekday - 1]],
      'lastClasses': [
        for (final log in logs.take(2)) {for (final x in log.items) ?matchExercise(x.name)?.part}.join(' + '),
      ],
      'exercises': [
        for (final (i, x) in usable.indexed)
          {'id': i, 'name': clean(x.name, 60), 'part': x.part, 'isNew': x.isNew, 'lastWeek': lastKeys.contains(x.key), 'daysAgo': x.daysAgo},
      ],
      'combos': [for (final c in combos) [for (final k in c) id[k]!]],
      'lastDays': [
        for (final d in last?.days ?? const <RoutineDay>[])
          if ([for (final x in d.items) ?id[exerciseKey(x.name)]] case final ids when ids.isNotEmpty) ids,
      ],
    }, week, prefs, last,
        classes.isEmpty || parts.isEmpty ? '' : '수업 부위는 순서로 짐작했어요: ${[for (final d in classes) '${dayLabels[d.weekday - 1]} ${partsOf(d)}'].join(', ')}',
        {for (final d in classes) d: ?parts[d]},
        {basisPains: painsKey(prefs.pains), basisDays: undecided ? '아직 몰라요' : (classDays.toList()..sort()).join('·')});
  }

  /// 배운 종목 전부와, 불편한 부위를 빼고 쓸 수 있는 종목
  final List<Learned> learned;
  final List<Learned> usable;
  final Set<String> combos;
  final List<DateTime> days;

  /// 서버로 보내는 값. 회원 이름, 무게·횟수, 불편한 부위는 넣지 않는다
  final Map<String, Object> request;
  final DateTime week;
  final RoutinePrefs prefs;
  final PtRoutine? last;

  /// 수업 부위를 짐작했으면 선생님께 알리는 말
  final String guess;
  final Map<DateTime, List<String>> classParts;

  /// 짠 뒤에 바뀌면 다시 짜야 하는 설정
  final Map<String, String> basis;

  /// 짤 수 없는 이유. 짤 수 있으면 null
  String? get blocked => learned.isEmpty
      ? '배운 운동이 아직 없어요. 운동일지를 먼저 보내 주세요'
      : usable.isEmpty
          ? '불편한 부위를 빼면 남는 운동이 없어요'
          : days.isEmpty
              ? '이 주에는 개인운동을 할 날이 없어요'
              : null;

  /// AI의 답을 루틴으로 바꾼다. 배우지 않은 종목은 버리고, 배우지 않은 묶음은 풀고, 무게와 횟수는 앱의 기록으로 채운다
  PtRoutine build(Map<String, dynamic> plan, {String notice = ''}) {
    final answers = {for (final d in plan['days'] as List) d['id'] as int: d as Map};
    final out = <RoutineDay>[];
    for (final (i, date) in days.indexed) {
      final used = <int>{};
      final items = <LogItem>[];
      var supersets = 0;
      for (final g in (answers[i]?['groups'] as List?) ?? const []) {
        final ids = [for (final n in g as List) if (n is int && n >= 0 && n < usable.length && used.add(n)) n];
        final link = ids.length > 1 && supersets < 2 && combos.contains(comboKey(ids.map((n) => usable[n].key)));
        if (link) supersets++;
        items.addAll([for (final (k, n) in ids.indexed) usable[n].toItem(linked: link && k > 0)]);
      }
      out.add(RoutineDay(date, items, aiPart: (answers[i]?['part'] as String? ?? '').trim()));
    }
    final gone = [for (final x in learned) if (!usable.contains(x)) x.name];
    return PtRoutine(
      week: week,
      days: out,
      notice: notice.trim(),
      caution: prefs.pains.isEmpty ? '' : '${prefs.pains.join(', ')} 쪽이 불편하시면 바로 멈추고 저한테 말씀해 주세요 !',
      reason: (plan['reason'] as String? ?? '').trim(),
      facts: RoutineFacts(
        hasCombos: combos.isNotEmpty,
        fresh: {for (final x in usable) if (x.isNew) x.key: x.name},
        helped: {for (final x in usable) if (x.helped) x.key: x.name},
        lastDays: [for (final d in last?.days ?? const <RoutineDay>[]) {for (final x in d.items) exerciseKey(x.name)}],
        notes: [
          if (gone.isNotEmpty) '불편한 부위(${prefs.pains.join('·')}) 때문에 뺀 운동: ${gone.join(', ')}',
          if (guess.isNotEmpty) guess,
        ],
      ),
      classParts: classParts,
      basis: basis,
    );
  }
}

/// '시티드 로우 40키로 20개 4세트'. 묶음이면 '+'로 잇고 뒤에 '(슈퍼세트)'
List<String> routineLines(RoutineDay day) => [
      for (final (at, size) in groupsOf(day.items.length, (i) => day.items[i].linked))
        [for (final x in day.items.sublist(at, at + size)) '${x.name} ${doseLines(x.records, kakao: true).join(', ')}'].join(' + ') +
            (size > 1 ? ' (${superSetLabel(size)})' : ''),
    ];

/// 카톡에 바로 붙여 넣는 글. 형식은 선생님이 쓰던 카드 그대로
String kakaoRoutineText(String member, PtRoutine r) => [
      '$member님 이번주 개인운동 루틴입니다 !',
      for (final d in r.days)
        if (d.items.isNotEmpty) [d.title, for (final (i, line) in routineLines(d).indexed) '${i + 1}. $line'].join('\n'),
      if (r.caution.isNotEmpty) r.caution,
      if (r.notice.isNotEmpty) r.notice,
    ].join('\n\n');

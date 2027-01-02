/// 선생님만 보는 수업루틴 (사용자 요청 2026-12-29, docs/AI_일지_설계.md 5번).
/// 처음 하는 종목·최고 기록·겹치는 종목은 앱이 계산하고, AI는 고르고 묶고 이유를 쓴다. 받은 답은 앱이 다시 검사한다
library;

import '../data/exercise_match.dart';
import '../data/exercise_models.dart';
import '../data/exercises.dart';
import '../data/mock_data.dart';
import 'log_memo.dart';
import 'pt_records.dart';
import 'pt_routine.dart';

/// 수업 횟수에 따라 짜는 방법이 다르다 (사용자 지침 2026-12-29)
enum ClassStage {
  first('새로운 운동을 되도록 많이'),
  mix('배운 운동의 슈퍼세트와 새로운 운동을 섞어요'),
  grow('큰 운동 기록 올리기 + 배운 슈퍼세트 + 오래 안 한 운동이나 새 운동'),
  rehab('재활운동이라 횟수와 상관없이 배운 운동 위주로');

  const ClassStage(this.label);
  final String label;

  static ClassStage of(int nth, {required bool rehab}) => rehab
      ? ClassStage.rehab
      : nth <= 10
          ? ClassStage.first
          : nth <= 20
              ? ClassStage.mix
              : ClassStage.grow;
}

/// 회원마다 정해 두는 것. 목적과 불편한 부위는 개인운동 루틴([RoutinePrefs])과 같이 쓴다
class ClassPrefs {
  /// 앱에 일지가 없는 예전 수업 횟수
  int before = 0;
  bool rehab = false;

  /// 슈퍼세트·트라이세트로 묶어 달라고 했는지. 안 배운 조합도 선생님이 옆에 있어 괜찮다
  bool tie = false;

  /// 고른 수업 부위([classParts]의 열쇠)와 그 수업 날짜. 다른 날 수업은 3분할 순서로 돌아간다 (리뷰 12/31 #3)
  ({DateTime day, String name})? part;
  String? partOn(DateTime day) => part?.day == day ? part!.name : null;
  String note = '';

  /// 고른 수업 날짜. 없거나 지났으면 null이고 다음 예약을 쓴다
  DateTime? get date => _date == null || _date!.isBefore(todayDate) ? null : _date;
  set date(DateTime? v) => _date = v;
  DateTime? _date;

  Map<String, Object?> toJson() => {
        'before': before, 'rehab': rehab, 'tie': tie, 'note': note, 'date': date?.toIso8601String(),
        if (part case final p?) 'partOn': {'day': p.day.toIso8601String(), 'name': p.name},
      };

  /// 예전에 저장한, 날짜가 없는 부위는 이어 쓰지 않는다
  static ClassPrefs fromJson(Map<String, dynamic> j) {
    final part = j['partOn'] as Map<String, dynamic>?;
    return ClassPrefs()
      ..before = j['before'] as int
      ..rehab = j['rehab'] as bool
      ..tie = j['tie'] as bool
      ..part = part == null || !classParts.containsKey(part['name']) ? null : (day: DateTime.parse(part['day'] as String), name: part['name'] as String)
      ..note = j['note'] as String
      ..date = DateTime.tryParse(j['date'] as String? ?? '');
  }
}

/// 수업 부위로 고를 수 있는 것
const classParts = <String, List<String>>{
  '고루': [],
  '등+어깨': ['등', '어깨'],
  '가슴+팔': ['가슴', '이두', '삼두'],
  '하체+어깨': ['하체', '어깨'],
};

String _partName(List<String> parts) => classParts.entries.firstWhere((e) => e.value.join() == parts.join(), orElse: () => classParts.entries.first).key;

/// 헬스장 수업에서 새로 가르치지 않는 집 운동
const _homeOnly = {'floorpress', 'wallpushup', 'chairdip', 'stepjack'};

class ClassItem {
  const ClassItem(this.name, {this.best, this.isNew = false, this.linked = false, this.push = false});
  final String name;

  /// 최대 무게와 최대 개수. 처음 하는 종목이면 없다
  final LogSet? best;
  final bool isNew;
  final bool linked;

  /// 오늘 최고 기록 올리기를 해 볼 종목
  final bool push;

  /// '한쪽 7.5키로 10개'. 세트 수는 적지 않는다
  String get dose => best == null ? '' : doseLines([best!], kakao: true).join(', ');

  Map<String, Object?> toJson() => {'name': name, 'best': best?.toJson(), 'isNew': isNew, 'linked': linked, 'push': push};

  factory ClassItem.fromJson(Map<String, dynamic> j) => ClassItem(j['name'] as String,
      best: j['best'] == null ? null : LogSet.fromJson(j['best'] as Map<String, dynamic>), isNew: j['isNew'] as bool, linked: j['linked'] as bool, push: j['push'] as bool);

  ClassItem link(bool v) => ClassItem(name, best: best, isNew: isNew, linked: v, push: push);
}

LogSet _noSets(LogSet s) => LogSet(kg: s.kg, reps: s.reps, seconds: s.seconds, bar: s.bar, perSide: s.perSide, note: s.note.contains('한쪽') ? '한쪽' : '');

/// '확인해 주세요'를 지금 목록으로 다시 계산할 때 쓰는, 짤 때의 사실 (디자인 리뷰 12/30 #2)
class ClassFacts {
  const ClassFacts({this.newMin = 0, this.newMax = 99, this.last = const {}, this.weekly = const {}, this.helped = const {}, this.combos = const {}, this.before = const [], this.after = const []});
  final int newMin;
  final int newMax;

  /// 지난 수업, 이번 주 개인운동, 보조한 기록뿐인 종목의 열쇠와 배운 조합
  final Set<String> last;
  final Set<String> weekly;
  final Set<String> helped;
  final Set<String> combos;

  /// 목록을 고쳐도 바뀌지 않는 말. 맨 앞과 맨 뒤에 둔다
  final List<String> before;
  final List<String> after;

  Map<String, Object?> toJson() => {
        'newMin': newMin, 'newMax': newMax, 'last': last.toList(), 'weekly': weekly.toList(), 'helped': helped.toList(), 'combos': combos.toList(), 'before': before, 'after': after,
      };

  factory ClassFacts.fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => (j[k] as List).cast<String>();
    return ClassFacts(
        newMin: j['newMin'] as int, newMax: j['newMax'] as int, last: list('last').toSet(), weekly: list('weekly').toSet(), helped: list('helped').toSet(), combos: list('combos').toSet(),
        before: list('before'), after: list('after'));
  }
}

class ClassRoutine {
  const ClassRoutine({required this.date, required this.nth, required this.items, this.reason = '', this.facts = const ClassFacts(), this.basis = const {}});
  final DateTime date;

  /// 몇 회째 수업인지
  final int nth;
  final List<ClassItem> items;
  final String reason;
  final ClassFacts facts;

  /// 선생님이 확인할 점. 운동을 고치면 따라 바뀐다
  List<String> get checks {
    String names(Set<String> keys) => [for (final x in items) if (keys.contains(exerciseKey(x.name))) x.name].join(', ');
    final (again, both, helped) = (names(facts.last), names(facts.weekly), names(facts.helped));
    final news = items.where((x) => x.isNew).length;
    return [
      ...facts.before,
      if (items.length < 4) '운동이 ${items.length}개뿐이에요',
      if (news > facts.newMax) '새 운동이 $news개로 많아요',
      if (news < facts.newMin) news == 0 ? '새 운동이 없어요' : '새 운동이 $news개뿐이에요',
      if (again.isNotEmpty) '지난 수업에서도 한 운동: $again',
      if (both.isNotEmpty) '이번 주 개인운동에도 있는 운동: $both',
      for (final (at, size) in groupsOf(items.length, (i) => items[i].linked))
        if (items.sublist(at, at + size) case final g when size > 1 && !facts.combos.contains(comboKey({for (final x in g) exerciseKey(x.name)})))
          '처음 묶는 조합이에요. 기구 사이가 가까운지 봐 주세요: ${[for (final x in g) x.name].join(' + ')}',
      if (helped.isNotEmpty) '보조한 기록뿐인 운동: $helped',
      ...facts.after,
    ];
  }

  /// 짤 때 쓴 설정. 그 뒤에 바뀌었는지 본다 (리뷰 12/30 #1)
  final Map<String, String> basis;

  ClassRoutine copyWith(List<ClassItem> items) => ClassRoutine(date: date, nth: nth, items: items, reason: reason, facts: facts, basis: basis);

  /// 종목을 바꾸거나 뺀다(null). 빼면 남은 묶음이 앞 종목에 잘못 붙지 않게 한다
  ClassRoutine replace(int at, ClassItem? item) {
    if (item != null) return copyWith([for (final (i, x) in items.indexed) i == at ? item.link(x.linked) : x]);
    final head = !items[at].linked;
    return copyWith([
      for (final (i, x) in items.indexed)
        if (i != at) i == at + 1 && head ? x.link(false) : x,
    ]);
  }

  Map<String, Object?> toJson() =>
      {'date': date.toIso8601String(), 'nth': nth, 'items': [for (final x in items) x.toJson()], 'reason': reason, 'facts': facts.toJson(), 'basis': basis};

  factory ClassRoutine.fromJson(Map<String, dynamic> j) => ClassRoutine(
        date: DateTime.parse(j['date'] as String), nth: j['nth'] as int,
        items: [for (final x in j['items'] as List) ClassItem.fromJson(x as Map<String, dynamic>)],
        reason: j['reason'] as String, facts: ClassFacts.fromJson(j['facts'] as Map<String, dynamic>), basis: (j['basis'] as Map).cast<String, String>(),
      );

  ClassRoutine add(ClassItem item) => copyWith([...items, item]);
}

/// AI를 부르기 전에 앱이 정리한 재료
class ClassInput {
  ClassInput._(this.learned, this.pool, this.request, this.date, this.nth, this.stage, this.partName, this.autoPart, this._combos, this._last, this._weekly, this._prefs, this._pains, this.basis);

  /// [logs]는 최근이 앞. [weekly]는 수업이 있는 주의 개인운동 루틴
  factory ClassInput.of({required String member, required List<WorkoutLog> logs, required RoutinePrefs prefs, required ClassPrefs mine, required DateTime date, PtRoutine? weekly}) {
    final learned = learnedFrom(logs);
    final nth = mine.before + logs.length + 1;
    final stage = ClassStage.of(nth, rehab: mine.rehab);
    // 개인운동 루틴을 짤 때 정한 수업 부위가 있으면 그대로 써서 앞뒤 날과 겹치지 않게 한다
    final auto = !prefs.split
        ? const <String>[]
        : weekly?.classParts[date] ?? splitDays([date], logs, const {'등', '가슴', '이두', '삼두', '하체'})[date] ?? const <String>[];
    final picked = mine.partOn(date);
    final parts = classParts[picked] ?? auto;
    bool inPart(String p) => parts.isEmpty || parts.contains(p);

    final last = {for (final x in logs.firstOrNull?.items ?? const <LogItem>[]) exerciseKey(x.name)};
    final second = {for (final x in logs.elementAtOrNull(1)?.items ?? const <LogItem>[]) exerciseKey(x.name)};
    final weeklyKeys = {for (final d in weekly?.days ?? const <RoutineDay>[]) for (final x in d.items) exerciseKey(x.name)};

    // 불편한 부위에 부담이 가거나, 앱에 없어 알 수 없는 종목은 뺀다
    final pains = prefs.pains;
    final usable = pains.isEmpty ? learned : [for (final x in learned) if (x.avoidFor != null && !x.avoidFor!.any(pains.contains)) x];
    final free = [for (final x in usable) if (!last.contains(x.key) && !weeklyKeys.contains(x.key)) x];
    final known = {for (final x in learned) ?matchExercise(x.name)?.id};
    final fresh = [
      for (final e in exercises)
        if (!known.contains(e.id) && _canTeach(e, nth: nth, rehab: mine.rehab) && !e.avoidFor.any(pains.contains)) e,
    ];
    final freshHere = fresh.where((e) => inPart(e.part)).length;
    var newMax = switch (stage) { ClassStage.first => 6, ClassStage.mix => 3, _ => 1 };
    int here() => free.where((x) => inPart(x.part)).length;
    // 겹치지 않는 종목이 모자랄 때만 지난 수업·개인운동에 있는 것을 다시 넣는다. 오래된 것부터
    final again = [for (final x in usable) if (!free.contains(x) && inPart(x.part)) x]..sort((a, b) => b.daysAgo.compareTo(a.daysAgo));
    for (final x in again) {
      if (here() + (freshHere < newMax ? freshHere : newMax) >= 5) break;
      free.add(x);
    }
    if (here() + newMax < 4) newMax = 4 - here();
    final newMin = switch (stage) { ClassStage.first => 4, ClassStage.mix => 2, _ => 0 };

    final id = {for (final (i, x) in free.indexed) x.key: i};
    final combos = [
      if (stage == ClassStage.mix || stage == ClassStage.grow || mine.tie)
        for (final keys in learnedCombos(logs).values)
          if (keys.length <= 3 && keys.every(id.containsKey)) keys,
    ];
    String clean(String s, int max) {
      final t = s.replaceAll(member, '회원');
      return t.length <= max ? t : t.substring(0, max);
    }

    String kind(ExerciseInfo? e) => e == null ? '' : (e.kind == 'compound' ? '큰 운동' : '작은 운동');
    final pool = [
      for (final x in free) ClassItem(x.name, best: _noSets(x.best)),
      for (final e in fresh) ClassItem(e.name, isNew: true),
    ];
    return ClassInput._(learned, pool, {
      'kind': 'class',
      'nth': nth,
      'stage': stage.name,
      'goal': prefs.goal,
      'parts': parts,
      'tie': mine.tie,
      'note': clean(mine.note.trim(), 300),
      'newMin': [newMin, newMax, freshHere].reduce((a, b) => a < b ? a : b),
      'newMax': newMax,
      'exercises': [
        for (final (i, x) in free.indexed)
          {
            'id': i, 'name': clean(x.name, 60), 'part': x.part, 'type': kind(matchExercise(x.name)), 'gear': matchExercise(x.name)?.equipment ?? '', 'isNew': false, 'daysAgo': x.daysAgo,
            'again': last.contains(x.key) ? '지난 수업에서 함' : weeklyKeys.contains(x.key) ? '이번 주 개인운동에 있음' : second.contains(x.key) ? '지지난 수업에서 함' : '',
          },
        for (final (i, e) in fresh.indexed)
          {'id': free.length + i, 'name': e.name, 'part': e.part, 'type': kind(e), 'gear': e.equipment, 'isNew': true, 'daysAgo': 0, 'again': ''},
      ],
      'combos': [for (final c in combos) [for (final k in c) id[k]!]],
      'lastClasses': [
        for (final log in logs.take(2)) {'date': clean(log.date, 20), 'names': [for (final x in log.items.take(20)) clean(x.name, 60)]},
      ],
      'weekly': {for (final d in weekly?.days ?? const <RoutineDay>[]) for (final x in d.items) clean(x.name, 60)}.toList(),
    }, date, nth, stage, _partName(parts), picked == null, {for (final c in learnedCombos(logs).keys) c}, last, weeklyKeys, mine, {...pains}, {
      basisPains: painsKey(pains),
      '수업 날짜': date.toIso8601String(),
      '수업 부위': _partName(parts),
      '재활 여부': '${mine.rehab}',
      '슈퍼세트 묶기': '${mine.tie}',
      // 재활은 횟수와 상관없이 짠다
      if (!mine.rehab) '수업 횟수': stage.name,
    });
  }

  static bool _canTeach(ExerciseInfo e, {required int nth, required bool rehab}) =>
      e.equipment != '밴드' && e.impact == 'low' && !_homeOnly.contains(e.id) && e.level <= (rehab ? 1 : nth <= 3 ? 2 : 3);

  /// 배운 종목 전부
  final List<Learned> learned;

  /// 고를 수 있는 종목. 순서가 보낸 id
  final List<ClassItem> pool;

  /// 서버로 보내는 값. 회원 이름, 무게·횟수, 불편한 부위는 넣지 않는다
  final Map<String, Object> request;
  final DateTime date;
  final int nth;
  final ClassStage stage;

  /// 수업 부위 이름과, 앱이 정한 것인지
  final String partName;
  final bool autoPart;
  final Set<String> _combos;
  final Set<String> _last;
  final Set<String> _weekly;
  final ClassPrefs _prefs;
  final Set<String> _pains;

  /// 짤 때 쓴 설정. 나중에 바뀌면 다시 짜라고 알린다 (리뷰 01/02 #3)
  final Map<String, String> basis;

  /// 이름으로 종목을 만든다. 배운 종목이면 최고 기록을 채우고, 아니면 (신규)
  ClassItem itemOf(String name, {LogSet? best}) {
    final x = learned.where((x) => x.key == exerciseKey(name)).firstOrNull;
    return ClassItem(name, best: best ?? (x == null ? null : _noSets(x.best)), isNew: x == null);
  }

  /// AI의 답을 수업루틴으로 바꾼다. 없는 종목과 겹친 종목은 버리고, 허락하지 않은 묶음은 푼다
  ClassRoutine build(Map<String, dynamic> plan) {
    final items = <ClassItem>[];
    final used = <int>{};
    final push = stage == ClassStage.grow ? {for (final n in ((plan['push'] as List?) ?? const []).take(2)) n} : const <Object?>{};
    for (final g in plan['groups'] as List) {
      final ids = [for (final n in g as List) if (n is int && n >= 0 && n < pool.length && used.add(n)) n];
      final tried = _combos.contains(comboKey({for (final n in ids) exerciseKey(pool[n].name)}));
      final link = ids.length > 1 && ids.length <= 3 && (tried ? stage != ClassStage.first || _prefs.tie : _prefs.tie);
      items.addAll([
        for (final (k, n) in ids.indexed) ClassItem(pool[n].name, best: pool[n].best, isNew: pool[n].isNew, linked: link && k > 0, push: !pool[n].isNew && push.contains(n)),
      ]);
    }
    if (items.isEmpty) throw const FormatException('empty');
    final gone = [
      for (final x in learned)
        if (_pains.isNotEmpty && (x.avoidFor == null || x.avoidFor!.any(_pains.contains))) x.name,
    ];
    return ClassRoutine(
      date: date, nth: nth, items: items, reason: (plan['reason'] as String? ?? '').trim(), basis: basis,
      facts: ClassFacts(
        newMin: request['newMin'] as int, newMax: request['newMax'] as int, last: _last, weekly: _weekly, combos: _combos,
        helped: {for (final x in learned) if (x.helped) x.key},
        before: [
          if (stage == ClassStage.rehab) '재활운동 회원이에요. 종목과 무게가 괜찮은지 꼭 봐 주세요',
          if (autoPart && partName != classParts.keys.first) '수업 부위: $partName (3분할 순서로 골랐어요)',
        ],
        after: [
          if (_pains.isNotEmpty) '불편한 부위(${_pains.join('·')})에 부담이 가는 운동은 뺐어요${gone.isEmpty ? '' : ': ${gone.join(', ')}'}',
        ],
      ),
    );
  }
}

/// '벤치프레스 한쪽 7.5키로 10개 + 덤벨 컬 5키로 15개 (슈퍼세트)', '레그 익스텐션 (신규)'
List<String> classLines(List<ClassItem> items) => [
      for (final (at, size) in groupsOf(items.length, (i) => items[i].linked))
        [
              for (final x in items.sublist(at, at + size)) [x.name, if (x.dose.isNotEmpty) x.dose, if (x.isNew) '(신규)'].join(' '),
            ].join(' + ') +
            (size > 1 ? ' (${superSetLabel(size)})' : ''),
    ];

/// 선생님이 다른 곳에 옮겨 적을 글
String classText(String member, ClassRoutine r) =>
    ['$member님 수업루틴 (${r.date.month}/${r.date.day} ${dayLabels[r.date.weekday - 1]})', for (final (i, line) in classLines(r.items).indexed) '${i + 1}. $line'].join('\n');

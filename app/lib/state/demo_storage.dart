part of 'demo_state.dart';

/// 앱 상태를 이 기기에 저장하고 불러온다 (디자인 리뷰 01/02 #7에서 demo_state.dart에서 옮김)
extension DemoStorage on DemoState {
  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('role', role);
    await p.setBool('entered', entered);
    await p.setBool('trainerSeesMember', trainerSeesMember);
    await p.setBool('consented', consented);
    if (consentedAt == null) {
      await p.remove('consentedAt');
    } else {
      await p.setString('consentedAt', consentedAt!.toIso8601String());
    }
    await p.setBool('planOutdated', planOutdated);
    await p.setBool('planMade', planMade);
    await p.setString('planPeriod', planPeriod);
    if (planPeriodFrom == null) {
      await p.remove('planPeriodFrom');
    } else {
      await p.setString('planPeriodFrom', planPeriodFrom!.toIso8601String());
    }
    if (planStartedOn == null) {
      await p.remove('planStartedOn');
    } else {
      await p.setString('planStartedOn', planStartedOn!.toIso8601String());
    }
    await p.setStringList('consentedAccounts', consentedAccounts.toList());
    await p.setBool('marketingOptIn', marketingOptIn);
    await p.setStringList('marketingAccounts', marketingAccounts.toList());
    await p.setBool('continueToGenerate', continueToGenerate);
    await p.setBool('continueToPtCode', continueToPtCode);
    await p.setStringList('profile', [
      sex, height, age, weight, muscle, '$muscleUnknown', bodyFat, '$bodyFatUnknown', goal,
      '$calorieCalculated', currentIntensity, desiredIntensity, place, '', noise, minutes,
      daysPerWeek, allergyNote,
    ]);
    await p.setStringList('homeGear', homeGear);
    await p.setString('bodyFatUnit', bodyFatUnit);
    if (weeklyBudget == null) {
      await p.remove('weeklyBudget');
    } else {
      await p.setInt('weeklyBudget', weeklyBudget!);
    }
    await p.remove('budgetEating'); // 이제 묻지 않는 값은 폰에도 남기지 않는다 (결정 d1223-2)
    await p.setBool('budgetSnack', budgetSnack);
    await p.setBool('restSound', restSound);
    await p.setBool('hideWeightChart', hideWeightChart);
    // 쉬기 모드와 매일 알림도 앱을 다시 열었을 때 그대로 (리뷰 12/27 #2)
    await p.setBool('restMode', restMode);
    await p.setBool('restModeExpired', restModeExpired);
    if (restModeFrom == null) {
      await p.remove('restModeFrom');
    } else {
      await p.setString('restModeFrom', restModeFrom!.toIso8601String());
    }
    await p.setBool('pushOn', pushOn);
    await p.setInt('pushMinutes', pushTime.hour * 60 + pushTime.minute);
    await p.setBool('ptEnded', ptEnded);
    // 선생님이 넣은 횟수가 앱을 다시 켜도 남게. PT 끝난 날과 함께 저장해야 화면이 어긋나지 않는다 (리뷰 11/22 #2)
    await p.setStringList('ptLeft', [for (final e in ptLeft.entries) '${e.key}|${e.value}']);
    // 앱을 다시 켜도 무료 유예와 영상 남은 날이 이어지게 (리뷰 11/21 #2)
    if (ptFinishedAt == null) {
      await p.remove('ptFinishedAt');
    } else {
      await p.setString('ptFinishedAt', ptFinishedAt!.toIso8601String());
    }
    if (lastLoginProvider != null) await p.setString('lastLoginProvider', lastLoginProvider!);
    await p.setStringList('favorites', favorites.toList());
    await p.setStringList('lastWeights', [for (final e in lastWeights.entries) '${e.key}|${e.value}']);
    await p.setStringList('allergies', allergies);
    await p.setStringList('painAreas', painAreas);
    await p.setStringList('weightLogs', [for (final w in weightLogs) '${w.day.toIso8601String()}|${w.kg}']);
    await p.setStringList('extraWorkoutDays', extraWorkoutDays.toList());
    await p.setStringList('mealRecordDays', mealRecordDays.toList());
    await p.setStringList('restModeDays', restModeDays.toList());
    _keepBadges();
    await p.setStringList('earnedBadges', earnedBadges.toList());
    await p.setBool('firstLogSeen', firstLogSeen);
    if (dataOwner == null) {
      await p.remove('dataOwner');
    } else {
      await p.setString('dataOwner', dataOwner!);
    }
    // 선생님이 쓰던 일지와 보낸 일지. 서버에 저장하기 전까지 새로고침해도 사라지지 않게
    await p.setString('logDrafts', jsonEncode({for (final e in logDrafts.entries) e.key: e.value.toJson()}));
    await p.setString('sentLogs', jsonEncode({for (final e in sentLogs.entries) e.key: [for (final l in e.value) l.toJson()]}));
    // 짠 루틴과 회원별 설정도 이 기기에만 (리뷰 12/30 #2)
    await p.setString('ptRoutines', jsonEncode(_routinesJson()));
    await p.setStringList('workoutHistory', [for (final r in workoutHistory.values) jsonEncode(r.toJson())]);
    // 이번 달 AI 사용 횟수는 달과 함께. 새로고침해도 이어지고, 달이 바뀌면 0부터 (리뷰 12/10 #4)
    await p.setString('aiUsedMonth', DemoState._month(DateTime.now()));
    await p.setInt('aiUsed', aiUsed);
    await saveWorkout();
  }

  /// 오늘 운동(체크·추가한 운동·완료)·먹은 끼니와 진행 중인 운동을 폰에 저장한다. 새로고침·앱 종료에도 남게 (리뷰 12/06 #1)
  /// 둘러보기(게스트)는 저장하지 않는다는 안내대로 지운다
  Future<void> saveWorkout() async {
    final p = await SharedPreferences.getInstance();
    if (isGuest) {
      for (final k in const ['workoutDay', 'workoutDone', 'checked', 'checkedAdded', 'addedExercises', 'session', 'finishedSession', 'eatenMeals', 'eatenFoods', 'mealPostsToday']) {
        await p.remove(k);
      }
      return;
    }
    await p.setString('workoutDay', DemoState._day(stateDay));
    await p.setBool('workoutDone', workoutDone);
    await p.setStringList('checked', checked.toList());
    await p.setStringList('checkedAdded', checkedAdded.toList());
    await p.setStringList('addedExercises', addedExercises);
    // 오늘 '먹었어요'를 누른 끼니와 양. 새로고침해도 오늘 칼로리·목표 체크가 풀리지 않게 (리뷰 12/05 #1)
    await p.setStringList('eatenMeals', [for (final m in eatenMeals) '$m|${eatenAmount(m)}']);
    await p.setString('eatenFoods', jsonEncode({for (final e in eatenFoods.entries) e.key: [for (final f in e.value) f.toJson()]}));
    // 오늘 올린 식단 글(기록만 한 글 포함). 새로고침해도 목록·끼니 체크·연속 기록이 풀리지 않게 (리뷰 12/10 #4)
    await p.setString('mealPostsToday', jsonEncode([for (final m in mealPosts) if (m.isToday) m.toJson()]));
    if (session == null) {
      await p.remove('session');
    } else {
      await p.setString('session', jsonEncode(session!.toJson()));
    }
    if (finishedSession == null) {
      await p.remove('finishedSession');
    } else {
      await p.setString('finishedSession', jsonEncode(finishedSession!.toJson()));
    }
  }

  Map<String, Object?> _routinesJson() {
    Map<String, Object?> weeks(Map<String, Map<DateTime, PtRoutine>> all) =>
        {for (final e in all.entries) e.key: [for (final r in e.value.values) r.toJson()]};
    return {
      'drafts': weeks(routineDrafts),
      'sent': weeks(sentRoutines),
      'prefs': {for (final e in _routinePrefs.entries) e.key: e.value.toJson()},
      'class': {for (final e in classRoutines.entries) e.key: e.value.toJson()},
      'classPrefs': {for (final e in _classPrefs.entries) e.key: e.value.toJson()},
      'notice': routineNotice,
      'noticeWeek': routineNoticeWeek?.toIso8601String(),
    };
  }

  /// 저장한 값이 깨졌으면 루틴만 비워 둔다
  void _loadRoutines(SharedPreferences p) {
    final s = p.getString('ptRoutines');
    if (s == null) return;
    resetRoutines();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      Map<String, T> each<T>(String key, T Function(Map<String, dynamic>) read) =>
          {for (final e in (j[key] as Map<String, dynamic>).entries) e.key: read(e.value as Map<String, dynamic>)};
      Map<String, Map<DateTime, PtRoutine>> weeks(String key) => {
            for (final e in (j[key] as Map<String, dynamic>).entries)
              e.key: {for (final r in (e.value as List).map((r) => PtRoutine.fromJson(r as Map<String, dynamic>))) r.week: r},
          };
      sentRoutines.addAll(weeks('sent'));
      routineDrafts.addAll(weeks('drafts'));
      // 보낸 뒤 고치지 않은 루틴은 보낸 것과 같은 것으로 본다
      for (final MapEntry(key: m, value: mine) in routineDrafts.entries) {
        mine.updateAll((week, r) {
          final sent = sentRoutines[m]?[week];
          return sent != null && jsonEncode(sent.toJson()) == jsonEncode(r.toJson()) ? sent : r;
        });
      }
      _routinePrefs.addAll(each('prefs', RoutinePrefs.fromJson));
      classRoutines.addAll(each('class', ClassRoutine.fromJson));
      _classPrefs.addAll(each('classPrefs', ClassPrefs.fromJson));
      routineNotice = j['notice'] as String;
      routineNoticeWeek = DateTime.tryParse(j['noticeWeek'] as String? ?? '');
    } catch (_) {
      resetRoutines();
    }
  }

  /// 폰에 저장한 임시 저장 일지와 보낸 일지를 읽는다. 저장한 값이 깨졌으면 그것만 건너뛴다
  void _loadLogs(SharedPreferences p) {
    try {
      if (p.getString('logDrafts') case final s?) {
        final saved = jsonDecode(s) as Map<String, dynamic>;
        logDrafts
          ..clear()
          ..addAll({for (final e in saved.entries) e.key: LogDraft.fromJson(e.value as Map<String, dynamic>)});
      }
    } catch (_) {}
    try {
      if (p.getString('sentLogs') case final s?) {
        final saved = jsonDecode(s) as Map<String, dynamic>;
        sentLogs
          ..clear()
          ..addAll({
            for (final e in saved.entries) e.key: [for (final l in e.value as List) WorkoutLog.fromJson(l as Map<String, dynamic>)],
          });
      }
    } catch (_) {}
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    role = p.getString('role') ?? role;
    entered = p.getBool('entered') ?? entered;
    trainerSeesMember = p.getBool('trainerSeesMember') ?? false;
    consented = p.getBool('consented') ?? consented;
    consentedAt = DateTime.tryParse(p.getString('consentedAt') ?? '');
    planOutdated = p.getBool('planOutdated') ?? planOutdated;
    planMade = p.getBool('planMade') ?? planMade;
    planStartedOn = DateTime.tryParse(p.getString('planStartedOn') ?? '');
    planPeriod = p.getString('planPeriod') ?? planPeriod;
    // 기간을 적어 두지 않던 예전 버전에서 만든 것은 오늘부터 센다
    planPeriodFrom = DateTime.tryParse(p.getString('planPeriodFrom') ?? '') ?? (planMade ? today : null);
    consentedAccounts
      ..clear()
      ..addAll(p.getStringList('consentedAccounts') ?? const []);
    marketingOptIn = p.getBool('marketingOptIn') ?? marketingOptIn;
    marketingAccounts
      ..clear()
      ..addAll(p.getStringList('marketingAccounts') ?? const []);
    // 로그인 창에 나간 사이 앱이 닫혀도 만들던 식단·루틴으로 이어 간다 (리뷰 11/05 #6)
    continueToGenerate = p.getBool('continueToGenerate') ?? continueToGenerate;
    continueToPtCode = p.getBool('continueToPtCode') ?? continueToPtCode;
    // 동의를 마치지 않은 채 앱이 꺼졌으면 로그인하지 않은 상태로 본다 (리뷰 10/29 #1)
    if (role != 'guest' && !consented) role = 'guest';
    final f = p.getStringList('profile');
    if (f != null && f.length == 18) {
      sex = f[0];
      height = f[1];
      age = f[2];
      weight = f[3];
      muscle = f[4];
      muscleUnknown = f[5] == 'true';
      bodyFat = f[6];
      bodyFatUnknown = f[7] == 'true';
      goal = f[8];
      calorieCalculated = f[9] == 'true';
      currentIntensity = f[10];
      desiredIntensity = f[11];
      place = f[12];
      // 예전 저장값(맨몸 / 밴드·덤벨)도 이어 받는다
      if (f[13] == '밴드·덤벨') homeGear = ['덤벨', '밴드'];
      noise = f[14];
      minutes = f[15];
      daysPerWeek = f[16];
      allergyNote = f[17];
      // 예전 버전이 적지도 않은 예시 값을 저장해 둔 것은 빈칸으로 되돌린다 (리뷰 12/26 #3)
      if (!calorieCalculated && !planMade && (sex: sex, height: height, age: age, weight: weight) == DemoState.exampleBody) {
        sex = height = age = weight = '';
      }
    }
    homeGear = p.getStringList('homeGear') ?? homeGear;
    bodyFatUnit = p.getString('bodyFatUnit') ?? bodyFatUnit;
    weeklyBudget = p.getInt('weeklyBudget');
    budgetSnack = p.getBool('budgetSnack') ?? budgetSnack;
    restSound = p.getBool('restSound') ?? restSound;
    hideWeightChart = p.getBool('hideWeightChart') ?? hideWeightChart;
    restMode = p.getBool('restMode') ?? restMode;
    restModeExpired = p.getBool('restModeExpired') ?? restModeExpired;
    restModeFrom = DateTime.tryParse(p.getString('restModeFrom') ?? '');
    _expireRestMode();
    pushOn = p.getBool('pushOn') ?? pushOn;
    if (p.getInt('pushMinutes') case final m?) pushTime = TimeOfDay(hour: m ~/ 60, minute: m % 60);
    ptEnded = p.getBool('ptEnded') ?? ptEnded;
    ptFinishedAt = DateTime.tryParse(p.getString('ptFinishedAt') ?? '') ?? ptFinishedAt;
    for (final e in p.getStringList('ptLeft') ?? const <String>[]) {
      final at = e.lastIndexOf('|');
      final n = at > 0 ? int.tryParse(e.substring(at + 1)) : null;
      if (n != null) ptLeft[e.substring(0, at)] = n;
    }
    lastLoginProvider = p.getString('lastLoginProvider') ?? lastLoginProvider;
    favorites.addAll(p.getStringList('favorites') ?? const []);
    for (final s in p.getStringList('lastWeights') ?? const <String>[]) {
      final at = s.lastIndexOf('|');
      if (at > 0) lastWeights[s.substring(0, at)] = s.substring(at + 1);
    }
    allergies = p.getStringList('allergies') ?? allergies;
    painAreas = p.getStringList('painAreas') ?? painAreas;
    extraWorkoutDays
      ..clear()
      ..addAll(p.getStringList('extraWorkoutDays') ?? const []);
    mealRecordDays
      ..clear()
      ..addAll(p.getStringList('mealRecordDays') ?? const []);
    // 바로 위에서 쉬기 모드가 끝나며 더한 날이 있을 수 있어 비우지 않는다
    restModeDays.addAll(p.getStringList('restModeDays') ?? const []);
    earnedBadges
      ..clear()
      ..addAll(p.getStringList('earnedBadges') ?? const []);
    firstLogSeen = p.getBool('firstLogSeen') ?? firstLogSeen;
    dataOwner = p.getString('dataOwner');
    _loadLogs(p);
    _loadRoutines(p);
    weightLogs = [
      for (final s in p.getStringList('weightLogs') ?? <String>[])
        ?WeightLog.parse(s, today),
    ];
    workoutHistory.clear();
    for (final s in p.getStringList('workoutHistory') ?? const <String>[]) {
      try {
        if (WorkoutRecord.fromJson(jsonDecode(s)) case final r?) workoutHistory[DemoState._day(r.day)] = r;
      } catch (_) {} // 한 줄이 깨져도 나머지는 살린다
    }
    // 오늘 체크·완료·먹은 끼니는 같은 날에만 이어 받는다. 날짜가 바뀌면 빈 채로 시작하고, 완료한 운동은 그 날짜의 기록으로 남긴다 (리뷰 12/19 #1)
    stateDay = DateTime.now();
    final savedDay = p.getString('workoutDay');
    if (savedDay != null && savedDay != DemoState._day(stateDay) && (p.getBool('workoutDone') ?? false)) extraWorkoutDays.add(savedDay);
    // 식단을 기록한 채 앱을 닫고 다음 날 열어도 그날이 연속 기록에 남게
    if (savedDay != null && savedDay != DemoState._day(stateDay)) {
      final posted = (p.getString('mealPostsToday') ?? '[]') != '[]';
      if (posted || (p.getStringList('eatenMeals') ?? const <String>[]).isNotEmpty) mealRecordDays.add(savedDay);
    }
    if (savedDay == DemoState._day(stateDay)) {
      workoutDone = p.getBool('workoutDone') ?? workoutDone;
      // 예전 버전은 순서(번호)로 저장했다. 지금 루틴의 이름으로 바꿔 읽는다
      final items = todayWorkout.items;
      for (final s in p.getStringList('checked') ?? const <String>[]) {
        final i = int.tryParse(s);
        if (i == null) {
          checked.add(s);
        } else if (i >= 0 && i < items.length) {
          checked.add(items[i].name);
        }
      }
      checkedAdded.addAll(p.getStringList('checkedAdded') ?? const []);
      addedExercises.addAll((p.getStringList('addedExercises') ?? const <String>[]).where((n) => !addedExercises.contains(n)));
      for (final e in p.getStringList('eatenMeals') ?? const <String>[]) {
        final at = e.lastIndexOf('|');
        if (at <= 0) continue;
        eatenMeals.add(e.substring(0, at));
        eatenAmounts[e.substring(0, at)] = e.substring(at + 1);
      }
      try {
        final saved = jsonDecode(p.getString('eatenFoods') ?? '{}') as Map<String, dynamic>;
        eatenFoods.addAll({
          for (final e in saved.entries) e.key: [for (final f in e.value as List) EatenFood.fromJson(f as Map<String, dynamic>)],
        });
      } catch (_) {}
      try {
        final today = [for (final j in jsonDecode(p.getString('mealPostsToday') ?? '[]') as List) MealPost.fromJson(j as Map<String, dynamic>)];
        if (today.isNotEmpty) {
          mealPosts
            ..removeWhere((m) => m.isToday)
            ..insertAll(0, today);
        }
      } catch (_) {}
    }
    final usedMonth = p.getString('aiUsedMonth');
    if (usedMonth != null) aiUsed = usedMonth == DemoState._month(DateTime.now()) ? p.getInt('aiUsed') ?? aiUsed : 0;
    // 진행 중인 운동은 날짜와 상관없이 이어 받는다. 다음 날이면 앱을 열 때 기록할지 묻는다 (결정 d1206-1, staleSession)
    final saved = p.getString('session');
    if (saved != null) {
      try {
        session = WorkoutSession.fromJson(jsonDecode(saved));
      } catch (_) {
        session = null;
      }
    }
    finishedSession = null;
    if (savedDay == DemoState._day(stateDay)) {
      try {
        finishedSession = WorkoutSession.fromJson(jsonDecode(p.getString('finishedSession') ?? 'null'));
      } catch (_) {}
    }
    // 예전 버전은 완료한 운동도 '진행 중'으로 저장했다. 같은 규칙으로 닫는다 (리뷰 12/20 #1)
    if (session != null && (p.getBool('workoutDone') ?? false) && DemoState._day(session!.startedAt) == savedDay) {
      if (savedDay == DemoState._day(stateDay)) finishedSession = session;
      session = null;
    }
  }
}

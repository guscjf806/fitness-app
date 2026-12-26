/// 화면 확인용 더미 데이터. Supabase를 붙이면 실제 데이터로 바뀐다.
library;

class Food {
  const Food(this.name, this.grams, this.altName, this.altGrams, {this.cheaper = false});
  final String name;
  final int grams;
  final String altName;
  final int altGrams;

  /// 식비 예산에 맞추려고 바꿔 넣은 음식인지
  final bool cheaper;
}

class Meal {
  const Meal(this.title, this.kcal, this.foods);
  final String title;
  final int kcal;
  final List<Food> foods;
}

const mealDays = <List<Meal>>[
  [
    Meal('아침', 570, [
      Food('오트밀', 60, '현미 시리얼', 60),
      Food('달걀', 100, '두부', 150),
      Food('바나나', 120, '사과', 150),
      Food('아몬드', 15, '호두', 15),
    ]),
    Meal('점심', 650, [
      Food('닭가슴살', 170, '소고기 우둔살', 130),
      Food('현미밥', 200, '고구마', 220),
      Food('샐러드 채소', 100, '쌈채소', 100),
      Food('올리브오일', 10, '아보카도', 50),
    ]),
    Meal('간식', 310, [
      Food('그릭요거트', 200, '무가당 플레인 요거트', 200),
      Food('블루베리', 50, '딸기', 100),
      Food('호두', 20, '아몬드', 20),
    ]),
    Meal('저녁', 530, [
      Food('연어구이', 150, '고등어구이', 150),
      Food('고구마', 200, '현미밥', 140),
      Food('브로콜리', 100, '아스파라거스', 100),
    ]),
  ],
  [
    Meal('아침', 580, [
      Food('통밀빵', 100, '호밀빵', 100),
      Food('아보카도', 70, '땅콩버터', 15),
      Food('달걀', 150, '닭가슴살', 100),
    ]),
    Meal('점심', 650, [
      Food('소고기 우둔살', 150, '닭안심', 170),
      Food('잡곡밥', 200, '고구마', 250),
      Food('비빔 채소', 150, '쌈채소', 150),
      Food('참기름', 5, '들기름', 5),
    ]),
    Meal('간식', 310, [
      Food('단백질 분말', 30, '그릭요거트', 200),
      Food('사과', 200, '배', 200),
      Food('아몬드', 15, '호두', 15),
    ]),
    Meal('저녁', 540, [
      Food('두부', 250, '닭가슴살', 150),
      Food('잡곡밥', 200, '귀리밥', 200),
      Food('나물', 150, '구운 채소', 150),
      Food('참기름', 5, '들기름', 5),
    ]),
  ],
];

class Exercise {
  const Exercise(this.name, this.amount, this.sets, {this.loudAlt});
  final String name;

  /// 층간소음 걱정이 없을 때 바꿔 쓰는 점프 동작 (프로토타입 규칙)
  final String? loudAlt;

  /// '8개' 또는 '40초'
  final String amount;
  final int sets;
}

class WorkoutDay {
  const WorkoutDay(this.title, this.items, {this.atHome = false, this.removed = 0});
  final String title;
  final List<Exercise> items;

  /// 집에서 하는 날인지 (장소 '둘 다'면 헬스장 날과 집 날이 섞인다)
  final bool atHome;

  /// 조건(장소·장비·소음·통증)에 맞지 않아 뺀 종목 수
  final int removed;
  bool get isRest => items.isEmpty;
}

const dayLabels = ['월', '화', '수', '목', '금', '토', '일'];

/// 헬스장 운동 세션. 운동하는 날 수만큼 이 순서대로 돌아가며 쓴다 (이어지는 날에 같은 부위가 겹치지 않는 순서)
const gymSessions = [
  WorkoutDay('가슴 · 삼두', [
    Exercise('벤치프레스', '8개', 4),
    Exercise('인클라인 덤벨 프레스', '10개', 3),
    Exercise('케이블 크로스오버', '12개', 3),
    Exercise('트라이셉스 푸시다운', '12개', 3),
  ]),
  WorkoutDay('등 · 이두', [
    Exercise('랫 풀다운', '10개', 4),
    Exercise('바벨 로우', '8개', 4),
    Exercise('시티드 로우', '12개', 3),
    Exercise('덤벨 컬', '12개', 3),
  ]),
  WorkoutDay('하체', [
    Exercise('바벨 스쿼트', '8개', 4),
    Exercise('루마니안 데드리프트', '10개', 3),
    Exercise('레그 프레스', '12개', 3),
    Exercise('레그 컬', '12개', 3),
  ]),
  WorkoutDay('어깨 · 복부', [
    Exercise('오버헤드 프레스', '8개', 4),
    Exercise('사이드 레터럴 레이즈', '15개', 3),
    Exercise('페이스 풀', '15개', 3),
    Exercise('플랭크', '40초', 3),
  ]),
  WorkoutDay('전신', [
    Exercise('데드리프트', '6개', 4),
    Exercise('인클라인 덤벨 프레스', '10개', 3),
    Exercise('시티드 로우', '12개', 3),
    Exercise('레그 프레스', '12개', 3),
  ]),
];

/// 집 · 맨몸 세션 (loudAlt는 층간소음 걱정이 '아니오'일 때 쓰는 점프 동작)
const homeBodyweightSessions = [
  WorkoutDay('하체 · 코어', [
    Exercise('맨몸 스쿼트', '12개', 3, loudAlt: '점프 스쿼트'),
    Exercise('제자리 런지', '10개', 3, loudAlt: '점프 런지'),
    Exercise('힙 브릿지', '15개', 3),
    Exercise('데드버그', '10개', 3),
  ]),
  WorkoutDay('상체 · 코어', [
    Exercise('무릎 푸시업', '10개', 3, loudAlt: '푸시업'),
    Exercise('슈퍼맨', '10개', 3),
    Exercise('사이드 플랭크', '20초', 3),
    Exercise('버드독', '10개', 3),
  ]),
  WorkoutDay('전신 서킷', [
    Exercise('맨몸 스쿼트', '12개', 3, loudAlt: '버피'),
    Exercise('무릎 푸시업', '8개', 3, loudAlt: '푸시업'),
    Exercise('버드독', '10개', 3, loudAlt: '마운틴 클라이머'),
    Exercise('플랭크', '30초', 3),
  ]),
  WorkoutDay('하체 · 상체', [
    Exercise('글루트 브릿지', '15개', 3),
    Exercise('제자리 런지', '10개', 3, loudAlt: '점프 런지'),
    Exercise('벽 푸시업', '12개', 3, loudAlt: '푸시업'),
    Exercise('데드버그', '10개', 3),
  ]),
];

/// 집 · 밴드·덤벨 세션
const homeDumbbellSessions = [
  WorkoutDay('상체 (밴드·덤벨)', [
    Exercise('바닥 덤벨 프레스', '10개', 4),
    Exercise('밴드 로우', '12개', 4),
    Exercise('덤벨 숄더 프레스', '10개', 3),
    Exercise('덤벨 컬', '12개', 3),
  ]),
  WorkoutDay('하체 (덤벨)', [
    Exercise('고블릿 스쿼트', '10개', 4),
    Exercise('덤벨 루마니안 데드리프트', '10개', 3),
    Exercise('한 다리 스플릿 스쿼트', '8개', 3),
    Exercise('힙 쓰러스트', '12개', 3),
  ]),
  WorkoutDay('상체 (밴드·덤벨)', [
    Exercise('덤벨 로우', '10개', 4),
    Exercise('밴드 페이스 풀', '15개', 3),
    Exercise('바닥 덤벨 프레스', '10개', 3),
    Exercise('트라이셉스 킥백', '12개', 3),
  ]),
  WorkoutDay('하체 · 코어', [
    Exercise('고블릿 스쿼트', '10개', 4),
    Exercise('힙 쓰러스트', '12개', 3),
    Exercise('카프 레이즈', '15개', 3),
    Exercise('플랭크', '40초', 3),
  ]),
];

class MealPost {
  const MealPost(this.date, this.note, this.reply,
      {this.isToday = false, this.hasPhoto = true, this.kcal, this.kcalEdited = false, this.replied = true, this.seen = true, this.recordOnly = false});
  final String date;
  final String note;
  final String reply;
  final bool isToday;

  /// 글만 올린 식단이면 false (결정 d1101-2)
  final bool hasPhoto;

  /// AI가 추정한 칼로리. 같은 끼니의 '먹었어요'보다 먼저 쓴다 (결정 d1107-2)
  final int? kcal;

  /// 회원이 칼로리를 고친 글 (결정 d1111-2)
  MealPost withKcal(int value) =>
      MealPost(date, note, reply, isToday: isToday, hasPhoto: hasPhoto, kcal: value, kcalEdited: true, replied: replied, seen: seen);

  /// AI 답변을 받은 글. 칼로리는 답변을 받은 뒤에만 채운다 (리뷰 11/13 #1)
  /// 화면을 나가 있는 동안 받은 답변은 아직 안 본 것으로 둔다 (결정 d1116-1)
  MealPost withReply(int value, {bool seen = true}) =>
      MealPost(date, note, reply, isToday: isToday, hasPhoto: hasPhoto, kcal: value, replied: true, seen: seen);

  /// 날짜가 바뀌어 지난 글이 된 글. '오늘 점심' → '12월 18일 점심' (리뷰 12/19 #2)
  MealPost asPast(String day) => MealPost(date.replaceFirst('오늘', day), note, reply,
      hasPhoto: hasPhoto, kcal: kcal, kcalEdited: kcalEdited, replied: replied, seen: seen, recordOnly: recordOnly);

  /// 회원이 답변 화면을 열어 본 글
  MealPost withSeen() =>
      MealPost(date, note, reply, isToday: isToday, hasPhoto: hasPhoto, kcal: kcal, kcalEdited: kcalEdited, replied: replied);

  /// AI 답변을 받았는지. 실패한 글은 다시 열어도 답변이 온 것처럼 보이지 않게 한다
  final bool replied;

  /// 회원이 칼로리를 고쳤는지. 고친 값을 AI 추정처럼 보이지 않게 (리뷰 11/12 #1)
  final bool kcalEdited;

  /// 받은 답변을 회원이 봤는지. false면 목록에 '답변 왔어요'로 보인다 (결정 d1116-1)
  final bool seen;

  /// AI 무료 횟수를 다 써서 답변 없이 사진·메모만 남긴 글 (결정 d1201-1). AI를 부르지 않고 횟수도 쓰지 않는다
  final bool recordOnly;

  /// 오늘 올린 글을 폰에 저장할 때 (리뷰 12/10 #4). 사진 자체는 넣지 않는다
  Map<String, Object?> toJson() => {
        'date': date, 'note': note, 'reply': reply, 'isToday': isToday, 'hasPhoto': hasPhoto, 'kcal': kcal,
        'kcalEdited': kcalEdited, 'replied': replied, 'seen': seen, 'recordOnly': recordOnly,
      };

  factory MealPost.fromJson(Map<String, dynamic> j) => MealPost(j['date'] as String, j['note'] as String, j['reply'] as String,
      isToday: j['isToday'] == true, hasPhoto: j['hasPhoto'] != false, kcal: j['kcal'] as int?, kcalEdited: j['kcalEdited'] == true,
      replied: j['replied'] != false, seen: j['seen'] != false, recordOnly: j['recordOnly'] == true);
}

/// 의료 조언 안내는 답변 화면 아래(Disclaimer)에 따로 있어 답변 글에는 넣지 않는다. 실제 AI 답변도 같게 (디자인 리뷰 11/30 #4)
const sampleMealReply =
    '단백질은 충분해요. 탄수화물은 밥 1공기로 적당합니다. 채소가 조금 부족하니 샐러드나 나물을 한 접시 더해 보세요.';

const initialMealPosts = [
  MealPost('어제 점심', '제육덮밥 1공기, 샐러드',
      '단백질은 충분해요. 밥 양이 많아서 절반만 드시면 목표 칼로리에 더 가까워요.'),
];

class LogItem {
  const LogItem(this.name, this.weight, this.reps, this.sets);
  final String name;
  final String weight;
  final String reps;
  final int sets;

  /// 기획서 순서(무게 → 횟수 → 세트)대로 한 곳에서 만든다. 예: '60kg · 8개 × 4세트' (리뷰 11/02 #6)
  String get dose => '$weight · $reps × $sets세트';
}

class LogVideo {
  const LogVideo(this.name, this.daysLeft, {this.row});
  final String name;
  final int daysLeft;

  /// 일지의 몇 번째 줄(0부터)에 붙은 영상인지. 같은 종목을 두 줄로 적어도 제자리에 붙게 (리뷰 11/29 #2)
  final int? row;
}

class WorkoutLog {
  const WorkoutLog(this.date, this.title, this.items, this.videos, this.comment,
      this.stamp, {this.edited = false});
  final String date;
  final String title;
  final List<LogItem> items;
  final List<LogVideo> videos;
  final String comment;
  final String stamp;

  /// 보낸 뒤 선생님이 고쳤는지 (결정 d1104-3)
  final bool edited;
}

const workoutLogs = [
  WorkoutLog(
    '10월 6일',
    '하체',
    [
      LogItem('바벨 스쿼트', '60kg', '8개', 4),
      LogItem('루마니안 데드리프트', '50kg', '10개', 3),
      LogItem('레그 프레스', '100kg', '12개', 3),
      LogItem('TRX 로우 (직접 추가)', '체중', '12개', 3),
    ],
    [LogVideo('바벨 스쿼트 영상 · 0:12', 23), LogVideo('루마니안 데드리프트 영상 · 0:09', 23)],
    '스쿼트 자세가 안정됐어요. 올라올 때 무릎이 안쪽으로 모이지 않게만 신경 써 주세요.',
    '참 잘했어요',
  ),
  WorkoutLog(
    '10월 3일',
    '가슴 · 삼두',
    [
      LogItem('벤치프레스', '45kg', '8개', 4),
      LogItem('인클라인 덤벨 프레스', '16kg', '10개', 3),
      LogItem('트라이셉스 푸시다운', '20kg', '12개', 3),
    ],
    [LogVideo('벤치프레스 영상 · 0:14', 20)],
    '벤치프레스 무게를 2.5kg 올려도 좋아요. 어깨가 말리지 않게 가슴을 열어 주세요.',
    '꾸준해요',
  ),
  WorkoutLog(
    '9월 30일',
    '등 · 이두',
    [
      LogItem('랫 풀다운', '35kg', '10개', 4),
      LogItem('시티드 로우', '30kg', '12개', 3),
      LogItem('덤벨 컬', '8kg', '12개', 3),
    ],
    [],
    '등 근육 느낌이 좋아졌어요. 당길 때 팔보다 등으로 당긴다는 느낌을 유지하세요.',
    '자세 좋아요',
  ),
];

/// 회원 한 명에게 준 초대 코드 (결정 d1102-3). 1회용, 7일 유효
class InviteCode {
  const InviteCode(this.memo, this.code, {this.daysLeft = 7});
  final String memo;
  final String code;
  final int daysLeft;
}

const members = ['김지아', '이도현', '박서연'];

/// 일지 날짜('10월 6일')를 비교할 수 있는 숫자로 바꾼다. 목업이라 연도는 보지 않는다
int logDateKey(String date) {
  final m = RegExp(r'(\d+)월 (\d+)일').firstMatch(date);
  return m == null ? 0 : int.parse(m[1]!) * 100 + int.parse(m[2]!);
}

/// 회원별 마지막 일지 날짜 (목업). 없으면 아직 일지가 없는 회원
const lastLogDates = {'김지아': '10월 6일', '이도현': '10월 2일'};
const exerciseNames = ['벤치프레스', '바벨 스쿼트', '랫 풀다운', '오버헤드 프레스', '데드리프트', '레그 프레스'];
const stamps = ['참 잘했어요', '꾸준해요', '자세 좋아요'];

/// 데모 일지 날짜: 2026년 10월 12일(월)로 가정
const demoToday = 12;
final demoTodayDate = DateTime(2026, 10, demoToday);

/// 내 기록 달력의 예시 기록: 오늘부터 며칠 전에 운동했는지·쉬었는지. 이번 달 안의 날만 보인다 (리뷰 12/10 #1)
// 7일 전은 비워 둬서 '현재 연속 기록 6일'과 맞춘다 (디자인 리뷰 12/15 #2)
// 18·25일 전은 예시 그래프의 운동 기록과 맞춘 날 (디자인 리뷰 12/26 #2)
const recentDoneDaysAgo = [3, 4, 6, 9, 10, 11, 18, 25];
const recentRestDaysAgo = [1, 2, 5, 8];

/// 지난달까지의 최장 연속 기록 (목업)
const pastLongestStreak = 12;

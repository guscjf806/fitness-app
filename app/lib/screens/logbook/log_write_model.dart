/// 일지 작성 화면의 값: 종목 한 줄(LogRow)과 임시 저장(LogDraft) (디자인 리뷰 11/28 #3)
library;

import '../../data/exercise_lookup.dart';
import '../../data/mock_data.dart';

/// 회원에게 아직 보내지 않은 일지 (결정 d1102-2). 목업이라 메모리에만 둔다
class LogDraft {
  const LogDraft(this.date, this.rows, this.stamp, this.comment);
  final DateTime date;
  final List<LogRow> rows;
  final String stamp;
  final String comment;
}

final Map<String, LogDraft> logDrafts = {};
bool hasLogDraft(String member) => logDrafts.containsKey(member);
void clearLogDraft(String member) => logDrafts.remove(member);
void clearLogDrafts() => logDrafts.clear();

/// 일지의 종목 한 줄 (결정 dd1101-logwrite: '+ 종목 추가'로 줄을 늘린다)
class LogRow {
  /// 고른 종목. 미리 채워 두면 다른 운동을 그대로 저장하기 쉬워서 비워 둔다 (리뷰 11/06 #1)
  String? exercise;
  bool custom = false;

  // 적은 값을 상태에 남긴다 (리뷰 11/02 #2). 직접 입력한 종목 이름은 칩을 껐다 켜도 남는다 (#7)
  String customName = '';
  String kg = '';
  String reps = '';
  String sets = '';

  /// 보낸 일지의 한 줄에서 만든다 (지난 수업 불러오기, 일지 고치기)
  LogRow.fromItem(LogItem item) {
    if (exerciseByName(item.name) != null) {
      exercise = item.name;
    } else {
      custom = true;
      customName = item.name;
    }
    kg = item.weight == '체중' ? '' : item.weight.replaceAll('kg', '');
    reps = item.reps.replaceAll(RegExp(r'[^0-9]'), '');
    sets = '${item.sets}';
  }
  LogRow();

  /// 임시 저장과 화면이 같은 줄을 쓰지 않게 복사한다 (리뷰 11/07 #4)
  LogRow copy() => LogRow()
    ..exercise = exercise
    ..custom = custom
    ..customName = customName
    ..kg = kg
    ..reps = reps
    ..sets = sets
    ..videos.addAll(videos);

  /// 바뀌었는지 비교할 값
  String get fingerprint => [exercise, custom, customName, kg, reps, sets, ...videos].join('|');

  /// 종목을 바꾸면 영상 이름도 따라 바뀐다 (리뷰 11/07 #7)
  String videoLabel(String v) {
    final at = v.indexOf(' 영상');
    // 종목 이름이 비었으면 ' 영상 · 0:11'처럼 보이지 않게 원래 이름 그대로 (리뷰 11/29 #3)
    return at < 0 || name.isEmpty ? v : '$name${v.substring(at)}';
  }

  /// 영상 이름에서 종목 이름만 ('바벨 스쿼트 영상 · 0:12' → '바벨 스쿼트'). ' 영상'이 없는 이름도 맞게 (디자인 리뷰 11/28 #1)
  static String videoExercise(String v) {
    final at = v.indexOf(' 영상');
    if (at >= 0) return v.substring(0, at);
    final dot = v.indexOf(' · ');
    return dot < 0 ? v : v.substring(0, dot);
  }

  /// 이 종목에 붙인 영상 (결정 d1106-1)
  final List<String> videos = [];

  String get name => custom ? customName.trim() : (exercise ?? '');

  /// 플랭크처럼 시간으로 하는 운동이면 칸 이름과 단위가 바뀐다 (결정 d1106-2)
  bool get isHold => !custom && exercise != null && exerciseByName(exercise!)?.kind == 'hold';
  bool get hasInput => exercise != null || videos.isNotEmpty || [customName, kg, reps, sets].any((v) => v.trim().isNotEmpty);
}

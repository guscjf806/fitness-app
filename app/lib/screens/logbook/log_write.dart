import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config.dart';
import '../../data/exercise_match.dart';
import '../../data/mock_data.dart';
import '../../logic/log_ai.dart';
import '../../logic/log_memo.dart';
import '../../logic/pt_records.dart';
import '../../services/pt_writer_service.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'log_memo_card.dart';
import 'log_row_card.dart';
import 'log_write_model.dart';
import 'routine_days.dart' show savedHereNote;

export 'log_write_model.dart' show hasLogDraft, clearLogDraft, clearLogDrafts;

/// 보낸 일지를 고칠 때 일지 작성 화면에 넘기는 값
class LogEditArgs {
  const LogEditArgs(this.member, this.log);
  final String member;
  final WorkoutLog log;
}

/// S19 일지 작성 (선생님)
class LogWriteScreen extends StatefulWidget {
  const LogWriteScreen({super.key});

  @override
  State<LogWriteScreen> createState() => _LogWriteScreenState();
}

class _LogWriteScreenState extends State<LogWriteScreen> {
  String? member;

  /// 수업 날짜. 다음 날 몰아서 써도 그날 일지·출석 도장이 되게 고른다 (리뷰 11/04 #4)
  DateTime date = todayDate;
  final List<LogRow> rows = [LogRow()];
  String stamp = stamps.first;
  String comment = '';

  /// 카톡 메모처럼 적는 칸과, 정리한 결과. 정리하기 전이면 null (사용자 요청 2026-12-28)
  String memo = '';
  MemoResult? memoRead;

  /// 마지막으로 정리한 메모 글. 그 뒤에 고쳤는지 비교한다
  String memoReadText = '';

  /// [메모 고치기]로 메모 칸을 다시 펼쳤는지. 정리 결과(다른 회원 이름)는 잊지 않는다 (리뷰 12/29 #1)
  bool memoOpen = false;

  /// 메모의 이름과 받는 회원이 달라도 맞다고 확인한 회원
  String? nameOkFor;
  final _memoKey = GlobalKey();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// 보낸 일지를 고치는 중이면 그 일지 (결정 d1104-3)
  WorkoutLog? editing;

  /// 고친 일지를 회원에게 다시 알릴지. 처음엔 꺼짐 (결정 d1108-1)
  bool notifyAgain = false;

  /// 내용을 통째로 바꿀 때 코멘트 칸을 새로 그리게 올린다
  int formVersion = 0;

  /// 빈 일지로 새로 시작한다 (리뷰 11/08 #2)
  void _startBlank() {
    date = todayDate;
    rows
      ..clear()
      ..add(LogRow());
    stamp = stamps.first;
    comment = '';
    memo = '';
    memoRead = null;
    memoReadText = '';
    memoOpen = false;
    nameOkFor = null;
    formVersion++;
    baseFingerprint = fingerprint;
  }

  int get videoCount => rows.fold(0, (n, r) => n + r.videos.length);

  /// 적은 게 있는지 (뒤로 갈 때 버릴지 묻는 기준)
  /// 처음 열었을 때(또는 임시 저장을 불러왔을 때)에서 바뀌었는지
  String get fingerprint => [date, stamp, comment.trim(), memo.trim(), ...rows.map((r) => r.fingerprint)].join('//');
  String? baseFingerprint;
  bool get dirty => baseFingerprint != null && fingerprint != baseFingerprint;
  bool get hasOwnDraft => member != null && hasLogDraft(member!);

  /// 적은 내용이 다른 회원 일지가 되지 않게 묻고, 그 회원의 임시 저장이 있으면 연다 (리뷰 11/07 #5)
  Future<void> _changeMember(String? next) async {
    if (next == null || next == member) return;
    if (dirty) {
      final hasDraft = hasLogDraft(next);
      final ok = await confirmDialog(context,
          title: '$next 회원 일지로 바꿀까요?',
          body: hasDraft ? '$next 회원의 임시 저장을 열어요. 지금 적은 내용은 사라져요.' : '지금 적은 내용이 $next 회원 일지가 돼요.',
          keepLabel: '그대로 두기',
          okLabel: '바꾸기');
      if (!ok || !mounted) {
        setState(() {}); // 고르는 칸을 원래 회원으로 되돌린다
        return;
      }
    }
    setState(() {
      member = next;
      final draft = logDrafts[next];
      if (draft != null) {
        _openDraft(draft);
        formVersion++;
        baseFingerprint = fingerprint;
      } else if (!dirty) {
        // 임시 저장에서 불러온 그대로면 다른 회원 일지로 남기지 않는다 (리뷰 11/08 #2)
        _startBlank();
      }
    });
  }

  void _openDraft(LogDraft draft) {
    date = draft.date;
    rows
      ..clear()
      ..addAll(draft.rows.map((r) => r.copy()));
    stamp = draft.stamp;
    comment = draft.comment;
    memo = draft.memo;
    memoRead = draft.memoRead;
    memoReadText = draft.memoReadText;
    // 정리한 뒤 메모를 고쳤으면 고친 메모가 보이게 펼쳐 둔다
    memoOpen = memo.trim() != memoReadText.trim();
    nameOkFor = null;
  }

  /// 임시 저장을 지운다 (리뷰 11/07 #4)
  Future<void> _deleteDraft() async {
    final ok = await confirmDialog(context,
        title: '임시 저장을 지울까요?', body: '지우면 되돌릴 수 없어요.', keepLabel: '그대로 두기', okLabel: '지우기', danger: true);
    if (!ok || !mounted) return;
    demo.update(() => logDrafts.remove(member));
    // 바로 새로 쓸 수 있게 화면은 닫지 않는다 (리뷰 11/08 #6)
    setState(_startBlank);
    toast(context, '임시 저장을 지웠어요');
  }

  String get dateLabel => logDateLabel(date);

  Future<void> _pickDate() async {
    final today = todayDate;
    final first = DateTime(today.year, today.month, today.day - 30);
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      // 30일보다 오래된 일지를 고칠 때도 달력이 열리게
      firstDate: date.isBefore(first) ? date : first,
      lastDate: today,
      helpText: '수업 날짜',
    );
    if (picked != null) setState(() => date = picked);
  }

  /// 지난 수업의 종목·무게·횟수를 불러온다. 코멘트와 영상은 가져오지 않는다 (결정 d1106-3)
  Future<void> _loadLast() async {
    final logs = demo.logsOf(member!);
    if (logs.isEmpty) return;
    if (rows.any((r) => r.hasInput)) {
      final ok = await confirmDialog(context,
          title: '지난 수업을 불러올까요?', body: videoCount > 0 ? '지금 적은 종목은 지난 수업 내용으로 바뀌고, 붙여 둔 영상도 빠져요.' : '지금 적은 종목은 지난 수업 내용으로 바뀌어요.', keepLabel: '그대로 두기', okLabel: '불러오기');
      if (!ok || !mounted) return;
    }
    setState(() {
      rows
        ..clear()
        // '최고'는 그날의 표시라 가져오지 않는다
        ..addAll([for (final x in logs.first.items) LogRow.fromItem(x)..markBest(null)]);
      // 종목이 메모에서 온 것처럼 보이지 않게 정리 결과는 닫는다. 적은 메모는 남는다 (디자인 리뷰 12/29 #1)
      memoRead = null;
    });
    toast(context, '${logs.first.date} 수업을 불러왔어요. 오늘 값으로 고쳐 주세요');
  }

  /// 임시 저장: 회원에게 알림이 가지 않는다 (결정 d1102-2)
  void _saveDraft() {
    if (!dirty) {
      toast(context, '적은 내용이 없어요');
      return;
    }
    demo.update(() => logDrafts[member!] = LogDraft(date, [for (final r in rows) r.copy()], stamp, comment, memo: memo, memoRead: memoRead, memoReadText: memoReadText));
    toast(context, '임시 저장했어요');
    Navigator.pop(context);
  }

  /// 카드에 붙는 번호. 묶은 종목은 카톡 글처럼 한 번호로 세고 '3-1', '3-2'로 나눈다 (디자인 리뷰 12/29 #2)
  List<String> get _numbers => [
        for (final (g, (_, size)) in groupsOf(rows.length, (i) => rows[i].linked).indexed)
          for (var k = 0; k < size; k++) size > 1 ? '${g + 1}-${k + 1}' : '${g + 1}',
      ];

  /// 빠진 값이 있으면 알리고 그 종목을 펼친다. 다 채웠으면 true
  bool _check() {
    for (var i = 0; i < rows.length; i++) {
      final problem = rows[i].problem;
      if (problem == null) continue;
      if (rows[i].folded) setState(() => rows[i].folded = false);
      // 종목이 여러 개면 몇 번 종목인지 함께 알린다
      toast(context, '${rows.length > 1 ? '${_numbers[i]}번 종목의 ' : ''}$problem');
      return false;
    }
    return true;
  }

  /// 메모를 고치고 정리하지 않은 채 옛 내용이 나가지 않게 묻는다 (리뷰 12/29 #2)
  Future<bool> _checkMemo(String action) async {
    if (memo.trim().isEmpty || memo.trim() == memoReadText.trim()) return true;
    // 메모만 적고 바로 누르면 '종목을 골라 주세요' 대신 할 일을 알려 준다 (리뷰 12/29 #4)
    if (!rows.any((r) => r.hasInput)) {
      _showMemoCard();
      toast(context, '먼저 [종목으로 정리하기]를 눌러 주세요');
      return false;
    }
    final tidy = await choiceDialog(context,
        title: memoReadText.isEmpty ? '메모를 아직 정리하지 않았어요' : '메모를 고쳤는데 아직 정리하지 않았어요',
        body: '정리하지 않으면 메모에 적은 내용은 빠지고, 아래 종목만 들어가요.',
        keepLabel: '이대로 $action',
        okLabel: '정리하기');
    if (!mounted || tidy == null) return false;
    if (tidy) _readMemo();
    return !tidy;
  }

  /// 메모에 적힌 이름과 받는 회원이 다르면 한 번 묻는다. 맞다고 하면 다시 묻지 않는다 (리뷰 12/29 #1)
  Future<bool> _checkName(String action) async {
    final name = memoRead?.member;
    if (name == null || name == member || nameOkFor == member) return true;
    final ok = await confirmDialog(context,
        title: "메모에는 '$name'님이라고 적혀 있어요", body: '$member 회원님 일지가 맞나요?', keepLabel: '돌아가기', okLabel: '맞아요, $action');
    if (!ok || !mounted) return false;
    nameOkFor = member;
    return true;
  }

  List<LogItem> get _items => [for (var i = 0; i < rows.length; i++) rows[i].toItem()];

  /// 카톡에 바로 붙여 넣을 수 있게 복사한다 (사용자 요청 2026-12-28)
  Future<void> _copyForKakao() async {
    if (!await _checkMemo('복사하기') || !_check() || !await _checkName('복사하기')) return;
    final text = kakaoLogText(_items, comment.trim(), day: date == todayDate ? '오늘' : '$dateLabel에');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, '복사했어요. 카톡에 붙여 넣으세요');
  }

  /// 메모 칸이 보이게 올라간다. 멀리 내려와 메모 칸이 화면에서 치워졌으면 맨 위로 먼저 간다
  void _showMemoCard() {
    if (_memoKey.currentContext == null) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final card = _memoKey.currentContext;
      if (card != null) Scrollable.ensureVisible(card);
    });
  }

  /// 메모를 종목으로 정리한다. 붙여 둔 영상은 이름이 같은 종목에 그대로 둔다
  bool _readMemo() {
    FocusManager.instance.primaryFocus?.unfocus();
    final read = parseLogMemo(memo);
    if (read.items.isEmpty) {
      toast(context, memo.trim().isEmpty ? '오늘 한 운동을 적어 주세요' : '운동을 찾지 못했어요. 예시처럼 적어 주세요');
      return false;
    }
    final before = [...rows];
    final (readBefore, textBefore) = (memoRead, memoReadText);
    final made = read.items.map(LogRow.fromMemo).toList();
    for (final old in before.where((r) => r.videos.isNotEmpty)) {
      final same = made.where((r) => r.name == old.name).firstOrNull;
      // 메모에 없는 종목이라도 영상이 붙어 있으면 지우지 않는다
      same == null ? made.add(old) : same.videos.addAll(old.videos);
    }
    setState(() {
      rows
        ..clear()
        ..addAll(made);
      memoRead = read;
      memoReadText = memo;
      memoOpen = false;
      nameOkFor = null;
    });
    // 메모 칸이 접히면서 결과와 주의 안내가 화면 위로 숨지 않게 그 자리로 간다
    _showMemoCard();
    final had = before.any((r) => r.hasInput);
    toast(context, '${read.items.length}종목으로 정리했어요. 맞는지 확인해 주세요',
        actionLabel: had ? '되돌리기' : null,
        onAction: had
            ? () {
                if (!mounted) return;
                setState(() {
                  rows
                    ..clear()
                    ..addAll(before);
                  // 종목과 함께 그때의 정리 결과로 돌아가고, 지금 메모는 고칠 수 있게 펼친다
                  memoRead = readBefore;
                  memoReadText = textBefore;
                  memoOpen = true;
                });
              }
            : null);
    return true;
  }

  /// AI가 쓰는 중인지. 그동안 보내기·복사를 막는다
  bool writing = false;

  /// 메모를 정리하고 바로 설명까지 쓴다
  Future<void> _writeFromMemo() async {
    if (_readMemo()) await _writeWithAi();
  }

  /// 비어 있는 종목 설명을 AI가 쓴다. 보내는 것은 늘 선생님이 누른다 (결정 d1118-ai1, 사용자 요청 2026-12-29)
  Future<void> _writeWithAi() async {
    if (writing || !await _checkMemo('쓰기') || !mounted || !_check()) return;
    var targets = [for (final r in rows) if (r.desc.trim().isEmpty) r];
    if (targets.isEmpty) {
      final ok = await confirmDialog(context,
          title: '설명을 모두 새로 쓸까요?', body: '지금 적힌 자세 설명이 AI가 쓴 글로 바뀌어요.', keepLabel: '그대로 두기', okLabel: '새로 쓰기');
      if (!ok || !mounted) return;
      targets = [...rows];
    }
    // 고치는 중인 일지는 지난 기록에서 빼야 자기 자신과 견주지 않는다
    final past = [for (final log in demo.logsOf(member!)) if (!identical(log, editing)) log];
    final (writer, items) = (member, _items);
    final request = logAiRequest(items, past, member!);
    final picked = [for (final r in targets) rows.indexOf(r)];
    final records = {for (final i in picked) rows[i]: checkRecord(items[i], past)};
    final asked = {for (final r in targets) r: r.fingerprint};
    setState(() => writing = true);
    final Map<int, String> descs;
    try {
      descs = await writeLogDescs([for (final i in picked) request[i]]);
    } on PtWriterException catch (e) {
      if (mounted) toast(context, e.message);
      return;
    } finally {
      if (mounted) setState(() => writing = false);
    }
    // 기다리는 동안 회원을 바꿨으면 앞 회원의 기록으로 쓴 글을 넣지 않는다
    if (!mounted || member != writer) return;
    final before = <LogRow, LogRow>{};
    setState(() {
      for (final (n, r) in targets.indexed) {
        final desc = descs[n]?.trim() ?? '';
        // 기다리는 동안 빼거나 고친 종목에는 옛 기록으로 쓴 글을 넣지 않는다
        if (desc.isEmpty || !rows.contains(r) || r.fingerprint != asked[r]) continue;
        before[r] = r.copy();
        r
          ..desc = desc
          ..aiWritten = true
          ..folded = true
          ..markBest(records[r]?.improved);
      }
    });
    if (before.isEmpty) {
      toast(context, 'AI가 글을 쓰지 못했어요. 다시 눌러 주세요');
      return;
    }
    final left = targets.length - before.length;
    toast(context, left == 0 ? '${before.length}종목 설명을 썼어요. 읽어 보고 보내 주세요' : '${before.length}종목만 썼어요. 나머지 $left종목은 다시 눌러 주세요',
        actionLabel: '되돌리기', onAction: () {
      if (!mounted) return;
      setState(() => before.forEach((r, old) => r.restoreText(old)));
    });
  }

  Future<void> _save() async {
    if (!await _checkMemo('보내기') || !_check() || !await _checkName('보내기') || !mounted) return;
    // 저장한 일지를 남겨서 회원 관리의 '마지막 일지'와 회원의 일지 목록에 바로 보이게 한다 (리뷰 11/04 #1)
    final log = WorkoutLog(
      dateLabel,
      // 앱에 없는 종목은 부위를 몰라서 뺀다. 다 모르면 '수업'
      _title,
      _items,
      // 영상별 남은 날(목업 값). 실제 보관은 PT 중 계속, PT가 끝난 날부터 30일 (demo.videoDaysLeft, 2026-11-19).
      // 고친 일지에 원래 있던 영상은 처음 값 그대로 (결정 d1108-3)
      [
        for (var i = 0; i < rows.length; i++)
          for (final v in rows[i].videos)
            LogVideo(rows[i].videoLabel(v), editing?.videos.where((x) => x.name == v).firstOrNull?.daysLeft ?? AppConfig.videoKeepDays, row: i),
      ],
      comment.trim(),
      stamp,
      edited: editing != null,
    );
    demo.update(() {
      if (editing == null) logDrafts.remove(member);
      final sent = demo.sentLogs[member!] ??= [];
      if (editing != null) {
        // 알리지 않으면 '새 일지'로 다시 띄우지 않는다. 아직 안 본 일지였다면 그대로 둔다
        final wasUnseen = demo.unseenLogs.remove(editing);
        sent.remove(editing);
        sent.add(log);
        if (wasUnseen || notifyAgain) demo.unseenLogs.add(log);
      } else {
        sent.add(log);
        demo.unseenLogs.add(log);
      }
    });
    // 고친 일지는 처음 보낼 때와 구분하고 출석 도장 말은 뺀다 (리뷰 11/08 #5)
    if (editing != null) {
      final note = demo.sendsStayHere ? '고쳤어요. 아직 회원 폰으로는 가지 않아요' : notifyAgain ? '고치고 다시 알렸어요' : '고쳤어요. 알림은 보내지 않았어요';
      // 날짜를 바꾸면 출석 도장도 옮긴다 (결정 d1108-2)
      final moved = editing!.date == dateLabel ? '' : ' 출석 도장도 $dateLabel로 옮겼어요.';
      toast(context, '$member 회원님 일지를 $note.$moved');
      Navigator.pop(context);
      return;
    }
    toast(context, demo.sendsStayHere ? savedHereNote : '$member 회원님께 일지${videoCount == 0 ? '' : '와 영상 $videoCount개'}를 보내고 알림을 보냈어요 ($dateLabel 출석 도장 완료)');
    Navigator.pop(context);
  }

  String get _title {
    final parts = {for (final r in rows) ?matchExercise(r.name)?.part};
    return parts.isEmpty ? '수업' : parts.join(' · ');
  }

  /// 영상은 어느 종목인지 알 수 있게 줄마다 올린다 (결정 d1106-1)
  void _addVideo(LogRow r, String source) {
    if (videoCount >= 5) {
      toast(context, '영상은 일지당 최대 5개까지 올릴 수 있어요');
      return;
    }
    if (r.name.isEmpty) {
      toast(context, '종목을 먼저 골라 주세요');
      return;
    }
    setState(() => r.videos.add('${r.name} 영상 · 0:1${videoCount + 1}'));
    toast(context, source == '촬영' ? '15초가 되면 촬영이 자동으로 끝나요' : '15초보다 긴 영상은 앞 15초만 올라가요');
  }

  void _chooseVideo(LogRow r) {
    showAppSheet<void>(
      context,
      builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetTitle('영상 추가'),
        // 누르기 전에 보이게 같은 안내를 시트에도 (문구는 약관 검토 대기라 그대로)
        const WordText('회원님 촬영 동의 후 올려 주세요', style: AppText.bodyStrong),
        const Muted('영상당 15초 이내 · 회원님 본인에게만 보여요'),
        LineRow(left: const Text('촬영하기'), showArrow: true, onTap: () {
          Navigator.pop(sheet);
          _addVideo(r, '촬영');
        }),
        LineRow(left: const Text('앨범에서 선택'), showArrow: true, onTap: () {
          Navigator.pop(sheet);
          _addVideo(r, '앨범');
        }),
      ]),
    );
  }

  /// 줄을 빼고 되돌릴 수 있게 한다
  void _removeRow(int i) {
    final removed = rows[i];
    final number = _numbers[i];
    // 묶음의 첫 종목을 빼면 다음 종목이 앞의 다른 종목에 붙지 않게 푼다
    final next = i + 1 < rows.length ? rows[i + 1] : null;
    final unlink = next != null && next.linked && !removed.linked;
    setState(() {
      rows.removeAt(i);
      if (unlink) next.linked = false;
    });
    toast(context, '$number번 종목을 뺐어요', actionLabel: '되돌리기', onAction: () {
      if (!mounted) return;
      setState(() {
        rows.insert(i.clamp(0, rows.length), removed);
        if (unlink) next.linked = true;
      });
    });
  }

  /// 영상을 빼고, 지운 자리에 되돌릴 수 있게 한다 (디자인 리뷰 11/01 #3)
  void _removeVideo(LogRow r, int i) {
    final removed = r.videos[i];
    setState(() => r.videos.removeAt(i));
    toast(context, '영상을 뺐어요', actionLabel: '되돌리기', onAction: () {
      if (mounted) setState(() => r.videos.insert(i.clamp(0, r.videos.length), removed));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (member == null) {
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is LogEditArgs) {
        member = arg.member;
        editing = arg.log;
        // 12월 일지를 1월에 고쳐도 다음 해 날짜가 되지 않게 (리뷰 11/08 #6)
        date = logDateOf(arg.log.date);
        rows
          ..clear()
          ..addAll(arg.log.items.map(LogRow.fromItem));
        for (final v in arg.log.videos) {
          // 저장할 때 남긴 줄 순서가 있으면 그 줄에, 없으면 이름이 같은 줄에 (리뷰 11/29 #2)
          final at = v.row;
          (at != null && at < rows.length
                  ? rows[at]
                  : rows.firstWhere((r) => LogRow.videoExercise(v.name) == r.name, orElse: () => rows.first))
              .videos
              .add(v.name);
        }
        stamp = arg.log.stamp;
        comment = arg.log.comment;
      } else {
        member = arg as String? ?? members.first;
      }
      // 임시 저장한 일지가 있으면 이어서 쓴다. 보낸 일지를 고칠 때는 건드리지 않는다 (리뷰 11/08 #1)
      final draft = editing == null ? logDrafts[member] : null;
      if (draft != null) {
        _openDraft(draft);
      }
      baseFingerprint = fingerprint;
    }
    // 수업 뒤 길게 적은 일지가 뒤로 가기로 사라지지 않게 먼저 묻는다 (리뷰 11/02 #3)
    return DiscardGuard(
      dirty: dirty,
      title: '작성 중인 일지를 버릴까요?',
      body: editing != null
          ? '고친 내용은 사라지고 보낸 일지는 그대로예요.'
          : (hasOwnDraft ? '고친 내용만 사라지고 임시 저장은 남아요.' : '나가면 적은 내용과 영상이 사라져요.'),
      keepLabel: '계속 쓰기',
      okLabel: '버리고 나가기',
      child: AppPage(title: editing != null ? '일지 고치기' : '일지 작성', controller: _scroll, children: [
      DropdownButtonFormField<String>(
        initialValue: member,
        decoration: const InputDecoration(labelText: '회원'),
        key: ValueKey('member-$member'),
        items: [for (final m in {...demo.activeMembers, member!}) DropdownMenuItem(value: m, child: Text(m))],
        onChanged: editing != null ? null : (v) => _changeMember(v),
      ),
      const SizedBox(height: AppSpace.m),
      PickerField(
        label: '수업 날짜',
        // 글씨 크기를 따라 아이콘도 커지게 (디자인 리뷰 11/28 #2)
        icon: Icon(Icons.calendar_today_outlined, size: scaledIcon(context, 18, max: 32), color: AppColors.textSub),
        onTap: _pickDate,
        child: Text('$dateLabel (${dayLabels[date.weekday - 1]})${date == todayDate ? ' · 오늘' : ''}'),
      ),
      // 고칠 때 새 일지를 쓰는 것처럼 보이지 않게 (디자인 리뷰 01/02 #3)
      Muted(editing != null ? '날짜를 바꾸면 출석 도장도 옮겨져요' : '이 날짜에 출석 도장이 찍혀요', top: AppSpace.xs, bottom: AppSpace.m),
      // 보낸 일지를 고칠 때는 종목이 이미 있어서 메모 칸을 보이지 않는다
      if (editing == null)
        KeyedSubtree(
          key: _memoKey,
          child: LogMemoCard(
            key: ValueKey('memo-$formVersion'),
            memo: memo,
            read: memoOpen ? null : memoRead,
            member: member!,
            onChanged: (v) => setState(() => memo = v),
            onRead: _readMemo,
            onReopen: () => setState(() => memoOpen = true),
            onWrite: _writeFromMemo,
            writing: writing,
          ),
        ),
      // 영상은 종목 칸에서 올리니 동의 안내를 첫 종목 위에 둔다. 문구는 그대로 (디자인 리뷰 11/07 #5)
      const WordText('회원님 촬영 동의 후 올려 주세요', style: AppText.bodyStrong),
      const Muted('영상당 15초 이내 · 회원님 본인에게만 보여요. 종목 칸의 영상 추가로 올려요.'),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(child: Muted('영상 $videoCount/5', bottom: 0)),
          if (demo.logsOf(member!).isNotEmpty) EndTextButton('지난 수업 불러오기', onPressed: _loadLast),
        ]),
      ),
      for (final (start, size) in groupsOf(rows.length, (i) => rows[i].linked))
        for (var i = start; i < start + size; i++)
          LogRowCard(
            key: ObjectKey(rows[i]),
            row: rows[i],
            index: i,
            number: _numbers[i],
            showHeader: rows.length > 1,
            group: superSetLabel(size),
            onChanged: () => setState(() {}),
            onRemove: () => _removeRow(i),
            onAddVideo: () => _chooseVideo(rows[i]),
            onRemoveVideo: (j) => _removeVideo(rows[i], j),
          ),
      AppButton('+ 종목 추가', kind: ButtonKind.soft, top: 0, onPressed: () => setState(() => rows.add(LogRow()))),
      // 메모를 정리한 뒤나 손으로 고른 종목에도 설명을 쓸 수 있게
      if (rows.any((r) => r.hasInput) && (editing != null || memoRead == null || !memoOpen))
        AppButton(writing ? 'AI가 쓰고 있어요' : 'AI로 자세 설명 쓰기',
            kind: ButtonKind.soft, top: AppSpace.s, onPressed: writing ? null : _writeWithAi),
      const SizedBox(height: AppSpace.m),
      TextFormField(
        key: ValueKey('comment-$formVersion'),
        initialValue: comment,
        // 카톡 일지처럼 길게 쓸 수 있게 글자 수 제한 없이, 쓰는 만큼 칸이 늘어난다 (사용자 요청 2026-12-28)
        minLines: 6,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(
            labelText: '코멘트', hintText: '자세, 다음 목표 등\n길게 써도 괜찮아요', hintMaxLines: 3,
            // 누르기 전에도 예시가 보이게 (디자인 리뷰 12/29 #6)
            floatingLabelBehavior: FloatingLabelBehavior.always, alignLabelWithHint: true),
        onChanged: (v) => setState(() => comment = v),
      ),
      const SizedBox(height: AppSpace.m),
      const FieldLabel('응원 스탬프'),
      Seg(options: stamps, value: stamp, onChanged: (v) => setState(() => stamp = v)),
      // 저장과 보내기를 나눠, 다 쓰기 전에 회원에게 알림이 가지 않게 (결정 d1102-2)
      // 오타는 조용히, 중요한 수정은 알림으로 (결정 d1108-1)
      if (editing != null)
        // 다른 켜고 끄기와 같은 스위치 모양 (디자인 리뷰 11/10 #2)
        SwitchRow(
          title: '회원님께 다시 알리기',
          subtitle: "끄면 알림 없이 '수정됨' 표시만 붙어요",
          value: notifyAgain,
          onChanged: (v) => setState(() => notifyAgain = v),
        ),
      // 회원 이름이 들어가 길어진 보내기 버튼이 줄바꿈되지 않게 세로로 쌓는다 (디자인 리뷰 11/08 #1)
      // 알림을 꺼 두면 '보낸다'로 읽히지 않게 스위치에 따라 문구를 바꾼다 (디자인 리뷰 11/10 #2)
      AppButton(
          editing == null ? '$member 회원님께 보내기' : (notifyAgain ? '고치고 $member 회원님께 다시 알리기' : '고친 내용 저장'),
          onPressed: writing ? null : _save),
      AppButton('카톡용으로 복사', kind: ButtonKind.soft, top: AppSpace.s, onPressed: writing ? null : _copyForKakao),
      if (editing == null) AppButton('임시 저장', kind: ButtonKind.soft, top: AppSpace.s, onPressed: _saveDraft),
      if (editing == null && hasOwnDraft)
        Center(
          child: DangerTextButton('임시 저장 지우기', onPressed: _deleteDraft),
        ),
    ]),
    );
  }
}

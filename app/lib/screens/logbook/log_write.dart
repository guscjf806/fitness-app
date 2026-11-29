import 'package:flutter/material.dart';

import '../../config.dart';
import '../../data/exercise_lookup.dart';
import '../../data/mock_data.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'log_row_card.dart';
import 'log_write_model.dart';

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
  DateTime date = demoTodayDate;
  final List<LogRow> rows = [LogRow()];
  String stamp = stamps.first;
  String comment = '';

  /// 보낸 일지를 고치는 중이면 그 일지 (결정 d1104-3)
  WorkoutLog? editing;

  /// 고친 일지를 회원에게 다시 알릴지. 처음엔 꺼짐 (결정 d1108-1)
  bool notifyAgain = false;

  /// 내용을 통째로 바꿀 때 코멘트 칸을 새로 그리게 올린다
  int formVersion = 0;

  /// 빈 일지로 새로 시작한다 (리뷰 11/08 #2)
  void _startBlank() {
    date = demoTodayDate;
    rows
      ..clear()
      ..add(LogRow());
    stamp = stamps.first;
    comment = '';
    formVersion++;
    baseFingerprint = fingerprint;
  }

  int get videoCount => rows.fold(0, (n, r) => n + r.videos.length);

  /// 적은 게 있는지 (뒤로 갈 때 버릴지 묻는 기준)
  /// 처음 열었을 때(또는 임시 저장을 불러왔을 때)에서 바뀌었는지
  String get fingerprint => [date, stamp, comment.trim(), ...rows.map((r) => r.fingerprint)].join('//');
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
        date = draft.date;
        rows
          ..clear()
          ..addAll(draft.rows.map((r) => r.copy()));
        stamp = draft.stamp;
        comment = draft.comment;
        formVersion++;
        baseFingerprint = fingerprint;
      } else if (!dirty) {
        // 임시 저장에서 불러온 그대로면 다른 회원 일지로 남기지 않는다 (리뷰 11/08 #2)
        _startBlank();
      }
    });
  }

  /// 임시 저장을 지운다 (리뷰 11/07 #4)
  Future<void> _deleteDraft() async {
    final ok = await confirmDialog(context,
        title: '임시 저장을 지울까요?', body: '지우면 되돌릴 수 없어요.', keepLabel: '그대로 두기', okLabel: '지우기', danger: true);
    if (!ok || !mounted) return;
    demo.update(() => logDrafts.remove(member));
    // 바로 새로 쓸 수 있게 화면은 닫지 않는다 (리뷰 11/08 #6)
    setState(_startBlank);
    toast(context, '임시 저장을 지웠어요. 새로 쓸 수 있어요');
  }

  String get dateLabel => '${date.month}월 ${date.day}일';

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: demoTodayDate.subtract(const Duration(days: 30)),
      lastDate: demoTodayDate,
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
        ..addAll(logs.first.items.map(LogRow.fromItem));
    });
    toast(context, '${logs.first.date} 수업을 불러왔어요. 오늘 값으로 고쳐 주세요');
  }

  /// 임시 저장: 회원에게 알림이 가지 않는다 (결정 d1102-2)
  void _saveDraft() {
    if (!dirty) {
      toast(context, '적은 내용이 없어요');
      return;
    }
    demo.update(() => logDrafts[member!] = LogDraft(date, [for (final r in rows) r.copy()], stamp, comment));
    toast(context, '임시 저장했어요. 회원님께는 아직 가지 않았어요');
    Navigator.pop(context);
  }

  void _save() {
    // 줄이 여러 개면 몇 번째 줄인지 함께 알린다
    for (var i = 0; i < rows.length; i++) {
      final where = rows.length > 1 ? '${i + 1}번째 줄의 ' : '';
      if (rows[i].name.isEmpty) {
        toast(context, rows[i].custom ? '$where종목 이름을 적어 주세요' : '$where종목을 골라 주세요');
        return;
      }
      // 횟수·세트는 1 이상의 정수만. 비었거나 0이면 말없이 저장하지 않는다 (리뷰 11/06 #2)
      final reps = int.tryParse(rows[i].reps.trim());
      if (reps == null || reps < 1) {
        final hold = rows[i].isHold;
        toast(context, rows[i].reps.trim().isEmpty ? '$where${hold ? '시간을' : '횟수를'} 적어 주세요' : '$where${hold ? '시간은' : '횟수는'} 1 이상으로 적어 주세요');
        return;
      }
      final sets = int.tryParse(rows[i].sets.trim());
      if (sets == null || sets < 1) {
        toast(context, rows[i].sets.trim().isEmpty ? '$where세트를 적어 주세요' : '$where세트는 1 이상으로 적어 주세요');
        return;
      }
    }
    // 저장한 일지를 남겨서 회원 관리의 '마지막 일지'와 회원의 일지 목록에 바로 보이게 한다 (리뷰 11/04 #1)
    final log = WorkoutLog(
      dateLabel,
      {for (final r in rows) exerciseByName(r.name)?.part ?? '수업'}.join(' · '),
      [
        for (final r in rows)
          LogItem(r.name, r.kg.trim().isEmpty ? '체중' : '${r.kg.trim()}kg', '${int.parse(r.reps.trim())}${r.isHold ? '초' : '개'}', int.parse(r.sets.trim())),
      ],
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
      final note = notifyAgain ? '고치고 다시 알렸어요' : '고쳤어요. 알림은 보내지 않았어요';
      // 날짜를 바꾸면 출석 도장도 옮긴다 (결정 d1108-2)
      final moved = editing!.date == dateLabel ? '' : ' 출석 도장도 $dateLabel로 옮겼어요.';
      toast(context, '$member 회원님 일지를 $note.$moved');
      Navigator.pop(context);
      return;
    }
    toast(context, '$member 회원님께 일지${videoCount == 0 ? '' : '와 영상 $videoCount개'}를 보내고 알림을 보냈어요 ($dateLabel 출석 도장 완료)');
    Navigator.pop(context);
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
    setState(() => rows.removeAt(i));
    toast(context, '${i + 1}번째 종목을 뺐어요', actionLabel: '되돌리기', onAction: () {
      if (mounted) setState(() => rows.insert(i.clamp(0, rows.length), removed));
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
        final m = RegExp(r'(\d+)월 (\d+)일').firstMatch(arg.log.date);
        if (m != null) {
          // 12월 일지를 1월에 고쳐도 다음 해 날짜가 되지 않게 (리뷰 11/08 #6)
          final d = DateTime(demoTodayDate.year, int.parse(m[1]!), int.parse(m[2]!));
          date = d.isAfter(demoTodayDate) ? DateTime(d.year - 1, d.month, d.day) : d;
        }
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
        date = draft.date;
        rows
          ..clear()
          ..addAll(draft.rows.map((r) => r.copy()));
        stamp = draft.stamp;
        comment = draft.comment;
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
      child: AppPage(title: '일지 작성', children: [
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
        child: Text('$dateLabel (${dayLabels[date.weekday - 1]})${date == demoTodayDate ? ' · 오늘' : ''}'),
      ),
      const Muted('이 날짜에 출석 도장이 찍혀요', top: AppSpace.xs, bottom: AppSpace.m),
      // 영상은 종목 칸에서 올리니 동의 안내를 첫 종목 위에 둔다. 문구는 그대로 (디자인 리뷰 11/07 #5)
      const WordText('회원님 촬영 동의 후 올려 주세요', style: AppText.bodyStrong),
      const Muted('영상당 15초 이내 · 회원님 본인에게만 보여요. 종목 칸의 영상 추가로 올려요.'),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(child: Muted('영상 $videoCount/5', bottom: 0)),
          if (demo.logsOf(member!).isNotEmpty) TextButton(onPressed: _loadLast, child: const Text('지난 수업 불러오기')),
        ]),
      ),
      for (var i = 0; i < rows.length; i++)
        LogRowCard(
          key: ObjectKey(rows[i]),
          row: rows[i],
          index: i,
          showHeader: rows.length > 1,
          onChanged: () => setState(() {}),
          onRemove: () => _removeRow(i),
          onAddVideo: () => _chooseVideo(rows[i]),
          onRemoveVideo: (j) => _removeVideo(rows[i], j),
        ),
      AppButton('+ 종목 추가', kind: ButtonKind.soft, top: 0, onPressed: () => setState(() => rows.add(LogRow()))),
      const SizedBox(height: AppSpace.m),
      TextFormField(
        key: ValueKey('comment-$formVersion'),
        initialValue: comment,
        maxLines: 3,
        decoration: const InputDecoration(labelText: '코멘트', hintText: '자세, 다음 목표 등', alignLabelWithHint: true),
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
          onPressed: _save),
      if (editing == null) AppButton('임시 저장', kind: ButtonKind.soft, top: AppSpace.s, onPressed: _saveDraft),
      if (editing == null && hasOwnDraft)
        Center(
          child: DangerTextButton('임시 저장 지우기', onPressed: _deleteDraft),
        ),
    ]),
    );
  }
}

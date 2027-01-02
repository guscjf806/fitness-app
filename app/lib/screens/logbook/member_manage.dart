import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/pt_cards.dart';
import 'log_write.dart';
import 'pt_left.dart';
import 'class_write.dart';
import 'routine_days.dart';
import '../pt_booking.dart';

/// 회원 한 줄: 마지막 일지 날짜와 일지 작성 버튼. 회원 관리와 선생님 홈이 같이 쓴다
class MemberLogRow extends StatelessWidget {
  const MemberLogRow(this.member, {super.key});
  final String member;

  @override
  Widget build(BuildContext context) => LineRow(
        left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(member, style: AppText.bodyStrong),
          Muted(demo.lastLogOf(member) == null ? '아직 쓴 일지가 없어요' : '마지막 일지 ${demo.lastLogOf(member)}', bottom: 0),
          // 회원 줄만 봐도 남은 횟수를 알게. 0회·곧 끝남은 주의 색 (리뷰 11/30 #4)
          if ((demo.ptLeft[member] ?? 0) <= 0 || demo.ptLowOf(member))
            WordText('PT ${demo.ptLeft[member] ?? 0}회 남음', style: AppText.captionCaution)
          else
            Muted('PT ${demo.ptLeft[member]}회 남음', bottom: 0),
          if (hasLogDraft(member)) const Muted('임시 저장한 일지가 있어요', bottom: 0),
        ]),
        // 큰 글씨에서는 버튼 줄을 이름 아래로 내려 날짜·남은 횟수가 쪼개지지 않게, 내려가도 오른쪽에 붙게 (디자인 리뷰 12/08 #2)
        rightBelowOnLargeText: true,
        right: Align(
          alignment: Alignment.centerRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            FilledButton.tonal(
              // 회원 이름과 날짜가 먼저 읽히게 연한 버튼으로 (결정 dd1107-logbtn)
              style: AppButtonStyle.soft(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.pushNamed(context, Routes.logWrite, arguments: member),
              child: Text(hasLogDraft(member) ? '이어 쓰기' : '일지 작성'),
            ),
            IconButton(
              tooltip: '$member 회원 더 보기',
              padding: EdgeInsets.zero,
              alignment: Alignment.centerRight,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 48),
              icon: const Icon(Icons.more_vert),
              onPressed: () => showMemberSheet(context, member),
            ),
          ]),
        ),
      );
}

/// 회원 더 보기: 보낸 일지와 연결 끊기
void showMemberSheet(BuildContext context, String member) {
  showAppSheet<void>(
    context,
    builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetTitle('$member 회원'),
      // 보낸 일지를 다시 보고 고치거나 지운다 (결정 d1104-3)
      const H2('보낸 일지', top: 0),
      // 목록의 '마지막 일지'가 예시 일지일 때 헷갈리지 않게 (리뷰 11/08 #6)
      if ((demo.sentLogs[member] ?? const []).isEmpty)
        Muted(demo.lastLogOf(member) == null ? '앱에서 보낸 일지가 아직 없어요.' : '예시 일지는 고치거나 지울 수 없어요. 앱에서 보낸 일지만 여기 보여요.'),
      _SentLogs(member, sheet: sheet),
      // PT 회원의 식단 기록을 선생님도 본다 (결정 d1129-1). 목업은 데모 회원 것만 있다
      const H2('식단 기록'),
      if (member != demo.memberName || demo.mealPosts.isEmpty) const Muted('아직 올린 식단이 없어요.'),
      if (member == demo.memberName)
        for (final p in demo.mealPosts)
          LineRow(
            left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              WordText('${p.date} · ${p.note}'),
              if (p.replied) Muted(p.reply, bottom: 0),
            ]),
            right: p.kcal == null ? null : Text('${kcalText(p.kcal!)}${p.kcalEdited ? ' (회원이 고침)' : ''}', style: AppText.smallSub),
          ),
      const SizedBox(height: AppSpace.m),
      LineRow(
        left: const Text('연결 끊기', style: TextStyle(color: AppColors.warningText)),
        onTap: () async {
          // 회원과 선생님 모두 끊을 수 있고 상대에게 알린다 (결정 d1104-2)
          final ok = await confirmDialog(sheet,
              title: '$member 회원과 연결을 끊을까요?',
              body: '${demo.ptDisconnectLine(member, DateTime.now())}\n\n더 이상 이 회원의 일지를 볼 수 없어요. 회원님께 알림이 가요. 보낸 미션, 짜 둔 루틴, 임시 저장한 일지도 함께 지워져요. 다시 이으려면 새 PT 코드를 만들어 회원님께 드려야 해요.',
              keepLabel: '그대로 두기',
              okLabel: '연결 끊기',
              danger: true);
          if (!ok || !sheet.mounted) return;
          demo.update(() {
            demo.removedMembers.add(member);
            demo.missions.remove(member);
            demo.missionSentAt.remove(member);
            demo.missionDrafts.remove(member);
            // 다시 이어졌을 때 옛 임시 저장이 뜨지 않게 (리뷰 11/08 #4)
            clearLogDraft(member);
            demo.clearRoutines(member);
          });
          Navigator.pop(sheet);
        },
      ),
    ]),
  );
}

/// 보낸 일지 목록. 방금 보낸 것을 바로 고치게 회원 화면처럼 최신이 위, 처음에는 몇 개만 (디자인 리뷰 01/02 #1)
class _SentLogs extends StatefulWidget {
  const _SentLogs(this.member, {required this.sheet});
  final String member;
  final BuildContext sheet;

  @override
  State<_SentLogs> createState() => _SentLogsState();
}

class _SentLogsState extends State<_SentLogs> {
  static const _first = 5;
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final member = widget.member, sheet = widget.sheet;
    // 같은 날이면 나중에 보낸 것이 위
    final logs = [...(demo.sentLogs[member] ?? const <WorkoutLog>[]).reversed]..sort((a, b) => logDateOf(b.date).compareTo(logDateOf(a.date)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final log in all ? logs : logs.take(_first))
        LineRow(
          left: Row(children: [
            Flexible(child: WordText('${log.date} · ${log.title}')),
            if (log.edited) ...[
              const SizedBox(width: AppSpace.s),
              const LogStatusLabels(edited: true),
            ],
          ]),
          // 큰 글씨에서는 버튼을 제목 아래 오른쪽 끝으로 (디자인 리뷰 01/02 #2)
          rightBelowOnLargeText: true,
          right: Align(alignment: Alignment.centerRight, child: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(
              onPressed: () {
                Navigator.pop(sheet);
                Navigator.pushNamed(context, Routes.logWrite, arguments: LogEditArgs(member, log));
              },
              child: const Text('고치기'),
            ),
            DangerTextButton(
              '지우기',
              onPressed: () async {
                final ok = await confirmDialog(sheet,
                    title: '${log.date} 일지를 지울까요?',
                    // 출석 도장은 일지를 따라간다 (결정 d1108-2)
                    body: '회원님 화면에서도 사라지고 되돌릴 수 없어요. 그날 출석 도장도 함께 지워져요.',
                    keepLabel: '그대로 두기',
                    okLabel: '지우기',
                    danger: true);
                if (!ok || !sheet.mounted) return;
                demo.update(() {
                  demo.sentLogs[member]?.remove(log);
                  demo.unseenLogs.remove(log);
                });
                Navigator.pop(sheet);
              },
            ),
          ])),
        ),
      if (!all && logs.length > _first)
        Align(alignment: Alignment.centerRight, child: EndTextButton('이전 일지 더 보기', onPressed: () => setState(() => all = true))),
    ]);
  }
}

/// S18 회원 관리 (선생님)
class MemberManageTab extends StatefulWidget {
  const MemberManageTab({super.key});

  @override
  State<MemberManageTab> createState() => _MemberManageTabState();
}

class _MemberManageTabState extends State<MemberManageTab> {
  /// 미션 받을 회원. 연결을 끊은 회원은 고를 수 없다
  String? get member {
    final active = demo.activeMembers;
    if (active.contains(demo.missionMember)) return demo.missionMember;
    return active.isEmpty ? null : active.first;
  }
  final inviteMemoController = TextEditingController(text: demo.inviteDraft);

  /// 미션을 보낼 때마다 늘려 칸을 비운다
  int _sent = 0;
  final _missionCard = GlobalKey();

  @override
  void dispose() {
    inviteMemoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final member = this.member;
    // 홈의 미션 줄에서 왔으면 미션 카드로 바로 내린다 (리뷰 11/30 #3)
    if (demo.missionScroll && demo.trainerView == '회원·일지') {
      demo.missionScroll = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _missionCard.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300));
      });
    }
    // 일정과 회원·일지를 한 화면에 섞지 않고 위에서 골라 본다 (PT 탭 나누기, 결정 A)
    final seg = ViewTabs(
        options: const ['수업 일정', '회원·일지'],
        value: demo.trainerView,
        onChanged: (v) => demo.update(() => demo.trainerView = v));
    if (demo.trainerView == '수업 일정') {
      return TabBody(children: [const H1('회원 관리'), seg, PtScheduleScreen(embedded: true)]);
    }
    return TabBody(children: [
      const H1('회원 관리'),
      seg,
      // 다른 칸을 보는 동안에도 답할 신청은 놓치지 않게. 홈과 같은 카드 (디자인 리뷰 11/21 #1)
      PtWaitingCard(onTap: () => demo.update(() => demo.trainerView = '수업 일정')),
      // 수업 끝나고 가장 자주 쓰는 회원 목록을 맨 위로, 가끔 쓰는 초대 코드는 맨 아래로 (리뷰 11/04 #3)
      if (demo.activeMembers.isEmpty) const Muted('연결된 회원이 없어요. 아래에서 초대 코드를 만들어 보세요.'),
      for (final m in demo.activeMembers) MemberLogRow(m),
      const SizedBox(height: AppSpace.l),
      if (member != null) AppCard(
        key: _missionCard,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 아래 '새 회원 초대' 카드와 같은 제목 모양 (디자인 리뷰 11/08 #3)
          const FieldLabel('이번 주 미션'),
          const SizedBox(height: AppSpace.s),
          DropdownButtonFormField<String>(
            key: ValueKey(member),
            initialValue: member,
            decoration: const InputDecoration(labelText: '회원'),
            items: [for (final m in demo.activeMembers) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => demo.missionMember = v),
          ),
          // 고른 회원에게 지금 보낸 미션을 보여 준다 (리뷰 11/02 #4)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: Muted(
                demo.missions[member] == null
                    ? '아직 보낸 미션이 없어요'
                    : ['지금 미션: ${demo.missions[member]}', ?demo.missionSentText(member)].join(' · '),
                bottom: 0),
          ),
          // 지난 미션을 지울 수 있게. 잘못 눌러도 되돌릴 수 있다 (리뷰 11/30 #2)
          if (demo.missions[member] case final old?)
            Align(
              alignment: Alignment.centerRight,
              child: EndTextButton('미션 지우기', danger: true, onPressed: () async {
                final ok = await confirmDialog(context,
                    title: '$member 회원님 미션을 지울까요?', body: '지금 미션: $old', keepLabel: '그대로 두기', okLabel: '지우기', danger: true);
                if (!ok || !context.mounted) return;
                final sentAt = demo.missionSentAt[member];
                demo.update(() {
                  demo.missions.remove(member);
                  demo.missionSentAt.remove(member);
                });
                toast(context, '$member 회원님 미션을 지웠어요', actionLabel: '되돌리기', onAction: () {
                  demo.update(() {
                    demo.missions[member] = old;
                    if (sentAt != null) demo.missionSentAt[member] = sentAt;
                  });
                });
              }),
            ),
          const SizedBox(height: AppSpace.s),
          TextFormField(
            // 회원마다 쓰던 글이 따로 있다
            key: ValueKey('mission-$member-$_sent'),
            initialValue: demo.missionDrafts[member],
            onChanged: (v) => demo.missionDrafts[member] = v,
            decoration: const InputDecoration(hintText: '예: 이번 주 운동 3회 + 단백질 챙기기'),
          ),
          // 다른 회원에게 보내지 않게 버튼에 이름을 쓰고, 있던 미션은 말없이 덮어쓰지 않는다 (리뷰 11/04 #2)
          AppButton(demo.missions[member] == null ? '$member 회원님께 보내기' : '$member 회원님 미션 바꾸기', kind: ButtonKind.soft,
              onPressed: () async {
            final text = (demo.missionDrafts[member] ?? '').trim();
            // 빈칸이면 회색 예시 문구가 그대로 보내지지 않게 막는다
            if (text.isEmpty) {
              toast(context, '미션 내용을 적어 주세요');
              return;
            }
            final old = demo.missions[member];
            if (old != null) {
              final ok = await confirmDialog(context,
                  title: '$member 회원님 미션을 바꿀까요?',
                  body: '지금 미션: $old',
                  keepLabel: '그대로 두기',
                  okLabel: '바꾸기');
              if (!ok || !context.mounted) return;
            }
            demo.update(() {
              demo.missions[member] = text;
              demo.missionSentAt[member] = DateTime.now();
              demo.missionDrafts.remove(member);
            });
            setState(() => _sent++);
            toast(context, demo.sendsStayHere ? '앱에 저장했어요. 아직 회원 폰으로는 가지 않아요' : '미션을 보냈어요');
          }),
        ]),
      ),
      const SizedBox(height: AppSpace.s),
      // 미션 카드 위에 두면 홈에서 미션으로 바로 내려갈 때 카드가 아직 안 그려진다
      if (member != null) ...const [ClassEntryCard(), RoutineEntryCard()],
      // 재등록 때만 쓰니 매일 쓰는 일지·미션 아래, 가끔 쓰는 초대 위에
      PtLeftList(),
      // 회원 이름(또는 메모)을 먼저 적고 만든다. 어느 코드가 누구 것인지 헷갈리지 않게 (결정 d1102-3)
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FieldLabel('새 회원 초대'),
          const SizedBox(height: AppSpace.s),
          TextField(
            controller: inviteMemoController,
            onChanged: (v) => demo.inviteDraft = v,
            decoration: const InputDecoration(hintText: '예: 김지아 회원님'),
          ),
          AppButton('초대 코드 만들기', kind: ButtonKind.soft, onPressed: () {
            final memo = inviteMemoController.text.trim();
            if (memo.isEmpty) {
              toast(context, '회원 이름이나 메모를 적어 주세요');
              return;
            }
            demo.update(() => demo.inviteCodes.insert(0, InviteCode(memo, '${100000 + Random().nextInt(900000)}')));
            inviteMemoController.clear();
            demo.inviteDraft = '';
            // 바로 아래에 코드 카드가 나타난다. 키보드가 가리지 않게 내린다
            FocusScope.of(context).unfocus();
          }),
        ]),
      ),
      // 만들기 카드와 만든 코드를 나눈다 (디자인 리뷰 11/08 #4)
      if (demo.inviteCodes.isNotEmpty) H2('만든 초대 코드 ${demo.inviteCodes.length}개'),
      for (final c in demo.inviteCodes)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: WordText(c.memo, style: AppText.bodyStrong)),
              // 잘못 만들었거나 안 쓴 코드를 지운다 (리뷰 11/08 #3)
              EndTextButton('지우기', danger: true, onPressed: () async {
                final ok = await confirmDialog(context,
                    title: '${c.memo} 초대 코드를 지울까요?',
                    body: '지우면 이 코드로는 연결할 수 없어요.',
                    keepLabel: '그대로 두기',
                    okLabel: '지우기',
                    danger: true);
                if (!ok) return;
                demo.update(() => demo.inviteCodes.remove(c));
              }),
            ]),
            Muted('1회용 · ${c.daysLeft}일 남음', bottom: AppSpace.xxs),
            // 큰 글씨에서는 버튼을 아래로 내리고, 코드는 언제나 한 줄로 (디자인 리뷰 12/26 #1)
            if (isLargeText(context)) ...[
              _code(c),
              Align(alignment: Alignment.centerRight, child: _copyButton(context, c)),
            ] else
              Row(children: [Expanded(child: _code(c)), _copyButton(context, c)]),
          ]),
        ),
    ]);
  }

  Widget _code(InviteCode c) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: BigNumber(c.code));

  /// 손으로 옮겨 적지 않게 복사 버튼
  Widget _copyButton(BuildContext context, InviteCode c) => OutlinedButton.icon(
        icon: const Icon(Icons.copy, size: 18),
        label: const Text('복사'),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: c.code));
          if (context.mounted) toast(context, '복사했어요');
        },
      );
}

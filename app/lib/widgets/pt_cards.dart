import 'package:flutter/material.dart';

import '../logic/pt_booking.dart';
import '../state/demo_state.dart';
import 'common.dart';

/// 선생님이 답해야 할 신청 카드. 급한 신청이 있으면 위에 따로 알리고, 없으면 숨는다
/// 홈과 회원·일지 화면이 같은 모양으로 쓴다 (디자인 리뷰 11/21 #1)
class PtWaitingCard extends StatelessWidget {
  const PtWaitingCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final waiting = demo.ptWaitingAt(DateTime.now());
    if (waiting.isEmpty) return const SizedBox.shrink();
    final urgent = waiting.where((b) => b.urgent).length;
    return HighlightCard(
      icon: Icons.event_note_outlined,
      tone: HighlightTone.caution,
      eyebrow: urgent > 0 ? '급한 신청 $urgent건' : null,
      title: '답을 기다리는 신청 ${waiting.length}건',
      // 한 사람에 한 줄씩. 더 있으면 몇 건인지 알린다 (디자인 리뷰 12/26 #5)
      subtitle: [
        for (final b in waiting.take(2)) '${b.member} ${ptWhen(b.start)}',
        if (waiting.length > 2) '외 ${waiting.length - 2}건',
      ].join('\n'),
      onTap: onTap,
    );
  }
}

/// 회원이 취소한 수업. 모르고 기다리지 않게 [확인]을 누를 때까지 보인다. 홈과 수업 일정이 같이 쓴다 (리뷰 01/02-2 #1)
class PtMemberCancelCards extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다
  // ignore: prefer_const_constructors_in_immutables
  PtMemberCancelCards({super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final b in demo.ptMemberCancelled)
          HighlightCard(
            icon: Icons.event_busy_outlined,
            tone: HighlightTone.caution,
            eyebrow: '수업 취소',
            title: '${b.member} 님이 수업을 취소했어요',
            subtitle: [
              ptWhen(b.start),
              if (b.status == PtStatus.lateCancelled) b.waived ? '늦은 취소 · 1회를 돌려줬어요' : '늦은 취소라 PT 1회가 차감됐어요',
            ].join('\n'),
            action: AppButton('확인', kind: ButtonKind.soft, onPressed: () => demo.update(() => b.tellTrainer = false)),
          ),
      ]);
}

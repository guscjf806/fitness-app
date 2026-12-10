import 'package:flutter/material.dart';

import '../state/demo_state.dart';
import '../state/workout_session.dart';
import 'common.dart';

/// 운동 중에 앱을 나간 채 다음 날이 되면, 다음에 앱을 열 때 어제 운동을 기록할지 묻는다 (결정 d1206-1).
/// 한 번 켤 때 한 번만 묻는다. 창 밖을 눌러 닫히지 않게 해 실수로 지워지지 않게
class StaleSessionAsk extends StatefulWidget {
  const StaleSessionAsk({super.key, required this.child});
  final Widget child;

  @override
  State<StaleSessionAsk> createState() => _StaleSessionAskState();
}

bool _asked = false;

class _StaleSessionAskState extends State<StaleSessionAsk> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final session = demo.session;
    if (_asked || !mounted || session == null || !demo.staleSession) return;
    _asked = true;
    final done = {for (final x in session.items) if (x.sets.any((s) => s.done)) x.name}.length;
    final sets = session.doneSets;
    // 체크한 세트가 없으면 남길 기록이 없어 묻지 않고 지우고, 알림 띠에서 되돌릴 수 있게 (사용자 요청 2026-12-10)
    if (sets == 0) {
      _drop(session, '어제 시작한 운동은 체크한 세트가 없어서 지웠어요');
      return;
    }
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('어제 하던 운동이 있어요'),
        content: WordText('$done개 운동 · $sets세트를 체크했어요. 어제 운동으로 기록할까요? 기록하면 체크한 무게가 다음 운동에 채워져요.'),
        actions: [
          // 기록이 사라지는 버튼은 다른 확인 창처럼 빨간 글씨 (디자인 리뷰 12/10 #2)
          DangerTextButton('지우기', onPressed: () => Navigator.pop(dialog, false)),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('어제 기록으로 남기기')),
        ],
      ),
    );
    if (!mounted) return;
    if (keep == true) {
      demo.keepStaleSession();
      toastOn(ScaffoldMessenger.of(context), '어제 운동으로 기록했어요. 오늘 운동은 새로 시작해요');
    } else {
      _drop(session, '어제 하던 운동을 지웠어요');
    }
  }

  void _drop(WorkoutSession before, String message) {
    demo.dropStaleSession();
    toastOn(ScaffoldMessenger.of(context), message, actionLabel: '되돌리기', onAction: () => demo.update(() => demo.session = before));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 시험에서 다시 물을 수 있게
@visibleForTesting
void resetStaleSessionAsk() => _asked = false;

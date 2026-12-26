import 'package:flutter/material.dart';

import '../state/demo_state.dart';
import 'common.dart';

/// 운동 중에 앱을 나간 채 다음 날이 되면, 다음에 앱을 열 때 어제 운동을 기록할지 묻는다 (결정 d1206-1).
/// 처음 켤 때뿐 아니라 뒤에 두었던 앱을 다시 앞으로 가져올 때도 묻는다 (리뷰 12/11 #2).
/// 창 밖을 눌러 닫히지 않게 해 실수로 지워지지 않게
class StaleSessionAsk extends StatefulWidget {
  const StaleSessionAsk({super.key, required this.child});
  final Widget child;

  @override
  State<StaleSessionAsk> createState() => _StaleSessionAskState();
}

class _StaleSessionAskState extends State<StaleSessionAsk> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    demo.startNewDay(); // 날짜가 바뀌었으면 어제 값을 비운 뒤 묻는다 (리뷰 12/19 #2)
    _ask();
  }

  /// 운동 진행 화면처럼 다른 화면이 위에 떠 있으면 묻지 않는다. 자정을 넘겨 운동하던 중에 하던 운동이 사라지지 않게.
  /// 운동 탭으로 돌아와 '어제 운동 정리하기'를 누를 때 묻는다 (디자인 리뷰 12/12 #1)
  void _ask() {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    askStaleSession(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 창이 겹쳐 뜨지 않게
bool _asking = false;

/// 어제 하던 운동이 남아 있으면 묻는다. 물었으면 true. 운동 탭 '이어서 하기'도 이걸 먼저 부른다.
/// 지운 뒤 '되돌리기'로 살리면 다음에 앱을 열 때 다시 묻는다
Future<bool> askStaleSession(BuildContext context) async {
  final session = demo.session;
  if (_asking || session == null || !demo.staleSession) return false;
  _asking = true;
  try {
    final messenger = ScaffoldMessenger.of(context);
    void drop(String message) {
      demo.dropStaleSession();
      toastOn(messenger, message, actionLabel: '되돌리기', onAction: () => demo.update(() => demo.session = session));
    }

    final done = {for (final x in session.items) if (x.sets.any((s) => s.done)) x.name}.length;
    final sets = session.doneSets;
    // 체크한 세트가 없으면 남길 기록이 없어 묻지 않고 지우고, 알림 띠에서 되돌릴 수 있게 (사용자 요청 2026-12-10)
    if (sets == 0) {
      drop('어제 시작한 운동은 체크한 세트가 없어서 지웠어요');
      return true;
    }
    final keep = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const WordText('어제 하던 운동이 있어요'),
        content: WordText('$done개 운동 · $sets세트를 체크했어요. 어제 운동으로 기록할까요? 기록하면 내 기록과 연속 기록에 어제 운동으로 들어가고, 체크한 무게가 다음 운동에 채워져요.'),
        actions: [
          // 기록이 사라지는 버튼은 다른 확인 창처럼 빨간 글씨 (디자인 리뷰 12/10 #2)
          DangerTextButton('지우기', onPressed: () => Navigator.pop(dialog, false)),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const WordText('어제 기록으로 남기기')),
        ],
      ),
    );
    if (keep == true) {
      demo.keepStaleSession();
      toastOn(messenger, '어제 운동으로 기록했어요. 내 기록과 연속 기록에도 들어가요');
    } else {
      drop('어제 하던 운동을 지웠어요');
    }
    return true;
  } finally {
    _asking = false;
  }
}

/// 시험에서 다시 물을 수 있게
@visibleForTesting
void resetStaleSessionAsk() => _asking = false;

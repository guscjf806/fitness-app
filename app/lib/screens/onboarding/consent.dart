import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'login.dart';

/// 약관·동의서 원문 자리. 동의 화면과 내 정보 > 도움·약관이 같이 쓴다 (리뷰 12/03 #1)
void showLegalDraft(BuildContext context, String title) {
  showAppSheet<void>(
    context,
    builder: (_) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetTitle(title), // 다른 시트 제목과 같게 (디자인 리뷰 10/30 #6)
        const SizedBox(height: AppSpace.sPlus),
        const Muted('이 자리에는 전문가 검토를 마친 약관·동의서 원문이 들어가요. 목업에서는 비워 두었어요.'),
      ]),
  );
}

/// S05-1 동의 (로그인 직후 한 번). 문구는 전문가 검토 후 넣는다 (기획서 13번 L1·L2·L4·L5·L8).
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

/// 동의 항목 (이름, 필수인지). 내 정보 > 동의한 내용도 같은 목록을 보여 준다 (리뷰 12/03 #2)
const consentItems = [
    ('만 14세 이상이에요', true),
    ('이용약관 동의', true),
    ('개인정보 수집·이용 동의', true),
    ('건강정보(몸 정보, 식단 사진) 수집·이용 동의', true),
    ('AI 기반 서비스 안내 및 개인정보 국외 처리 위탁 동의', true),
    ('이벤트·혜택 알림 받기', false),
];

class _ConsentScreenState extends State<ConsentScreen> {
  static const items = consentItems;
  final Set<int> agreed = {};

  bool get requiredDone => [for (var i = 0; i < items.length; i++) if (items[i].$2) i].every(agreed.contains);

  /// 동의하지 않고 뒤로 가면 로그인을 취소한다. 건강정보 동의를 건너뛰지 못하게 (리뷰 10/29 #1)
  Future<void> _leave() async {
    final cancel = await confirmDialog(context,
        title: '동의하지 않으면 로그인이 취소돼요', // 새로 만든 계정만 지운다. 쓰던 계정은 로그인만 취소된다 (리뷰 11/11 #1)
        body: AuthService.isNewAccount ? '나가면 이전 화면으로 돌아가고, 방금 만든 계정은 지워져요.' : '나가면 이전 화면으로 돌아가고 로그인이 취소돼요. 계정은 그대로 남아요.', keepLabel: '계속 동의하기', okLabel: '로그인 취소');
    if (!cancel || !mounted) return;
    // 시작 화면에서 로그인하러 왔으면 '앱 안에 들어옴'도 되돌려, 다시 열 때 시작 화면이 나오게 (리뷰 11/04 #7)
    final wasEntered = ModalRoute.of(context)?.settings.arguments as bool? ?? true;
    demo.update(() {
      demo.entered = wasEntered;
      demo.role = 'guest';
      demo.continueToGenerate = false;
    });
    // 동의하지 않았으면 서버에 만든 계정을 지우고 로그인도 끊는다 (결정 d1105-2)
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    // 지우지 못했으면 알린다. 말없이 넘어가면 지워진 줄 안다 (리뷰 11/11 #3)
    if (!await AuthService.cancelSignIn()) {
      toastOn(messenger, '계정을 지우지 못했어요. 다시 로그인한 뒤 내 정보 > 계정 삭제에서 지울 수 있어요');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: AppPage(title: '시작하기 전에', children: [
      const Muted('서비스를 쓰려면 아래 내용에 동의해 주세요. 몸 정보와 식단 사진은 민감한 건강정보라 따로 동의를 받아요.'),
      AppCard(
        onTap: () => setState(() => agreed.length == items.length
            ? agreed.clear()
            : agreed.addAll([for (var i = 0; i < items.length; i++) i])),
        child: Row(children: [
          CheckCircle(agreed.length == items.length),
          const SizedBox(width: AppSpace.sPlus),
          // 선택 항목까지 동의된다는 걸 이름으로 알린다. 약관·동의 원문은 그대로 (리뷰 11/04 #5)
          const Expanded(child: Text('전체 동의 (선택 항목 포함)', style: AppText.bodyStrong)),
        ]),
      ),
      for (var i = 0; i < items.length; i++)
        LineRow(
          onTap: () => setState(() => agreed.contains(i) ? agreed.remove(i) : agreed.add(i)),
          left: Row(children: [
            CheckCircle(agreed.contains(i)),
            const SizedBox(width: AppSpace.sPlus),
            Expanded(child: WordText('[${items[i].$2 ? '필수' : '선택'}] ${items[i].$1}')),
          ]),
          right: i == 0 ? null : TextButton(onPressed: () => showLegalDraft(context, items[i].$1), child: const Text('보기')),
        ),
      const Disclaimer(text: '이 앱은 AI로 식단·운동 루틴과 답변을 만들어요. AI가 만든 내용은 의료 조언이 아닙니다.'),
      AppButton('동의하고 시작하기', onPressed: requiredDone
          ? () {
              demo.update(() {
                demo.consented = true;
                demo.consentedAt = DateTime.now();
                // 같은 계정으로 다시 로그인하면 묻지 않게 기억한다 (결정 d1111-3)
                final id = AuthService.userId;
                if (id != null) demo.consentedAccounts.add(id);
                // 선택 동의도 계정별로 남긴다 (리뷰 11/12 #3)
                demo.marketingOptIn = agreed.contains(items.indexWhere((e) => !e.$2));
                if (id != null) {
                  demo.marketingOptIn ? demo.marketingAccounts.add(id) : demo.marketingAccounts.remove(id);
                }
              });
              continueAfterLogin(context);
            }
          : null),
      if (!requiredDone)
        const Padding(
          padding: EdgeInsets.only(top: AppSpace.s),
          child: WordText('필수 항목에 모두 동의해야 시작할 수 있어요.', textAlign: TextAlign.center, style: AppText.body),
        ),
    ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/legal.dart';
import 'logbook.dart';

// 내 정보 > 도움·약관 묶음. profile.dart가 길어져 나눔 (디자인 리뷰 12/04 #4)

/// 문의하기·약관·앱 버전. 궁금하거나 불안할 때 찾을 곳 (리뷰 12/03 #1)
/// 약관 원문은 검토 대기라 동의 화면과 같은 초안 자리 시트를 연다
class HelpRows extends StatelessWidget {
  const HelpRows({super.key, this.showPtInquiry = false});

  /// 네 번째 탭이 '내 기록'이면 PT 문의는 여기 '문의하기' 바로 아래 한 줄로 (결정 d1201-3, 디자인 리뷰 12/10 #3)
  final bool showPtInquiry;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const H2('도움·약관'),
      LineRow(left: const Text('문의하기'), showArrow: true, onTap: () => _showContact(context)),
      if (showPtInquiry) const _PtInquiryRow(),
      LineRow(left: const Text('이용약관'), showArrow: true, onTap: () => showLegalDraft(context, '이용약관')),
      LineRow(left: const Text('개인정보처리방침'), showArrow: true, onTap: () => showLegalDraft(context, '개인정보처리방침')),
      // 처음 동의한 건강정보·국외 처리를 나중에 다시 확인하는 곳 (리뷰 12/03 #2)
      if (!demo.isGuest) LineRow(left: const Text('동의한 내용'), showArrow: true, onTap: () => _showConsents(context)),
      // 앱 버전은 늘 마지막 줄
      LineRow(left: const Text('앱 버전'), right: const Muted(AppConfig.appVersion, bottom: 0)),
    ]);
  }

  void _showConsents(BuildContext context) {
    final at = demo.consentedAt;
    showAppSheet<void>(
      context,
      builder: (_) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetTitle('동의한 내용'),
        const SizedBox(height: AppSpace.sPlus),
        Muted(at == null ? '시작할 때 아래 항목에 동의했어요.' : '${at.year}년 ${at.month}월 ${at.day}일, 시작할 때 아래 항목에 동의했어요.'),
        // 체크는 동의한 필수 항목에만. 선택 항목은 받는지 여부를 따로 한 줄로 (디자인 리뷰 12/04 #2)
        BulletList([
          for (final (name, needed) in consentItems)
            if (needed) '[필수] $name',
        ]),
        for (final (name, needed) in consentItems)
          if (!needed)
            LineRow(
              left: WordText('$name (선택)'),
              right: Muted(demo.marketingOptIn ? '받는 중' : '받지 않음', bottom: 0),
              // 큰 글씨에서 항목 이름이 좁은 칸에 눌리지 않게 상태는 아래로 (디자인 리뷰 12/05 #2)
              rightBelowOnLargeText: true,
            ),
        const SizedBox(height: AppSpace.s),
        const Muted('이벤트·혜택 알림은 내 정보 > 알림에서 언제든 바꿀 수 있어요.', bottom: 0),
      ]),
    );
  }

  void _copyEmail(BuildContext context, BuildContext sheet) {
    Clipboard.setData(const ClipboardData(text: AppConfig.supportEmail));
    Navigator.pop(sheet);
    toast(context, '이메일 주소를 복사했어요');
  }

  void _showContact(BuildContext context) {
    showAppSheet<void>(
      context,
      builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetTitle('문의하기'),
        const SizedBox(height: AppSpace.sPlus),
        const Muted('궁금한 점이나 불편한 점을 알려 주세요.'),
        AppButton('카카오톡으로 문의하기', onPressed: () {
          Navigator.pop(sheet);
          openKakaoChannel(context);
        }),
        const SizedBox(height: AppSpace.m),
        // 큰 글씨에서도 주소가 글자 중간에서 끊기지 않게 한 줄로, 복사 버튼은 아래로. 줄 전체를 눌러도 복사 (디자인 리뷰 12/04 #1)
        LineRow(
          onTap: () => _copyEmail(context, sheet),
          left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('이메일'),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Muted(AppConfig.supportEmail, bottom: 0),
            ),
          ]),
          // 줄 전체가 눌리니 '고치기'(식단 답변)와 같은 강조 글자로 (디자인 리뷰 12/05 #3)
          right: Text('복사', style: AppText.bodyStrongAccent),
          rightBelowOnLargeText: true,
        ),
      ]),
    );
  }
}

class _PtInquiryRow extends StatelessWidget {
  const _PtInquiryRow();

  @override
  Widget build(BuildContext context) => LineRow(
        left: const Text('PT 문의하기'),
        right: const Muted('카카오톡', bottom: 0),
        showArrow: true,
        onTap: () => openKakaoChannel(context),
      );
}

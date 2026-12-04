import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common.dart';

// 동의 화면과 내 정보 > 도움·약관이 같이 쓰는 약관 부품 (디자인 리뷰 12/04 #3)

/// 동의 항목 (이름, 필수인지). 내 정보 > 동의한 내용도 같은 목록을 보여 준다 (리뷰 12/03 #2)
const consentItems = [
  ('만 14세 이상이에요', true),
  ('이용약관 동의', true),
  ('개인정보 수집·이용 동의', true),
  ('건강정보(몸 정보, 식단 사진) 수집·이용 동의', true),
  ('AI 기반 서비스 안내 및 개인정보 국외 처리 위탁 동의', true),
  ('이벤트·혜택 알림 받기', false),
];

/// 약관·동의서 원문 자리. 동의 화면과 내 정보 > 도움·약관이 같이 쓴다 (리뷰 12/03 #1)
void showLegalDraft(BuildContext context, String title) {
  showAppSheet<void>(
    context,
    builder: (_) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetTitle(title), // 다른 시트 제목과 같게 (디자인 리뷰 10/30 #6)
        const SizedBox(height: AppSpace.sPlus),
        const Muted('이 자리에는 전문가 검토를 마친 약관·동의서 원문이 들어가요. 목업에서는 비워 두었어요.'),
      ],
    ),
  );
}

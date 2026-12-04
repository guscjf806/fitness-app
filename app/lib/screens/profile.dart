import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../routes.dart';
import '../services/auth_service.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'logbook.dart';
import 'onboarding/consent.dart' show consentItems, showLegalDraft;
import 'onboarding/result.dart';

/// S15 내 정보
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final role = demo.role;
    if (demo.isGuest) return const _GuestProfile();
    return TabBody(children: [
      const H1('내 정보'),
      Muted(role == 'trainer'
          ? '선생님 계정'
          : role == 'member'
              ? 'PT 회원 · 담당 선생님 연결됨'
              : '일반 회원'),
      // 선생님 계정에는 회원용 항목을 숨기고 회원 관리·초대 코드·알림만 (결정 d1103-4)
      if (role != 'trainer') ...[
        // PT 회원은 무료. PT가 끝나면 유예 기간이 끝나는 날을 알린다 (사용자 결정 2026-11-19)
        if (demo.ptFree)
          AppCard(
            accent: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('PT 회원 무료 이용 중', style: AppText.bodyStrong),
              Muted(
                demo.ptFreeUntil == null
                    ? 'PT를 받는 동안 AI 기능을 횟수 걱정 없이 쓸 수 있어요. 식단 올리기는 하루 ${AppConfig.ptDailyPhotoLimit}번까지예요.'
                    : 'PT가 끝났어요. ${demo.ptFreeUntil!.month}월 ${demo.ptFreeUntil!.day}일까지는 무료로 쓸 수 있어요. 그 뒤에는 AI 기능을 한 달 ${AppConfig.freeMonthlyAiLimit}회까지 무료로 쓰고, 더 쓰려면 구독해요.',
                bottom: 0,
              ),
              if (demo.ptFreeUntil != null)
                AppButton('구독 알아보기',
                    kind: ButtonKind.soft, top: AppSpace.s, onPressed: () => Navigator.pushNamed(context, Routes.subscribe)),
            ]),
          )
        else
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Expanded(child: Text('이번 달 AI 사용', style: AppText.bodyStrong)),
                Muted('${demo.aiUsedShown} / ${AppConfig.freeMonthlyAiLimit}회', bottom: 0),
              ]),
              ProgressBar(demo.aiUsedShown / AppConfig.freeMonthlyAiLimit),
              AppButton('더 많이 쓰기',
                  kind: ButtonKind.soft, top: AppSpace.xs, onPressed: () => Navigator.pushNamed(context, Routes.subscribe)),
            ]),
          ),
        // 묶음 제목으로 나눠 찾기 쉽게 (결정 dd1029-profile-head)
        const H2('내 몸·조건'),
        const _ConditionRows(),
        // 로그인한 회원 화면에 둔다. 둘러보기는 위 로그인 카드가 같은 역할 (디자인 리뷰 11/12 #1)
        // 조건을 고친 뒤 '나중에'를 눌렀거나 횟수를 다 썼을 때 다시 만들 곳 (리뷰 11/11 #2)
        LineRow(
          left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const WordText('식단·루틴 새로 만들기'),
            Muted(demo.aiUsageText, bottom: 0),
          ]),
          showArrow: true,
          onTap: () => openPlanMaker(context),
        ),
      ],
      const H2('알림'),
      SwitchRow(
        title: '매일 알림',
        subtitle: '식단·운동 확인 리마인더',
        value: demo.pushOn,
        onChanged: (v) => demo.update(() => demo.pushOn = v),
      ),
      // 알림을 끄면 시간도 고를 수 없게 회색으로 (디자인 리뷰 10/29 #5)
      // 줄 전체를 누르게 하고, 시간 글자 끝을 위아래 스위치와 맞춘다 (디자인 리뷰 11/11 #5)
      LineRow(
        onTap: !demo.pushOn
            ? null
            : () async {
                final picked = await showTimePicker(context: context, initialTime: demo.pushTime);
                if (picked != null) demo.update(() => demo.pushTime = picked);
              },
        left: Text('알림 시간', style: TextStyle(color: demo.pushOn ? AppColors.text : AppColors.textSub)),
        right: Text(demo.pushTime.format(context),
            style: demo.pushOn ? AppText.bodyStrongAccent : AppText.bodyStrongSub),
      ),
      // 처음 동의할 때 고른 선택 동의를 나중에 바꾸는 곳 (결정 d1112-3)
      SwitchRow(
        title: '이벤트·혜택 알림',
        subtitle: '새 기능, 할인 소식 (선택)',
        value: demo.marketingOptIn,
        onChanged: (v) {
          demo.update(() {
            demo.marketingOptIn = v;
            final id = AuthService.userId;
            if (id != null) v ? demo.marketingAccounts.add(id) : demo.marketingAccounts.remove(id);
          });
          // 광고 알림 동의·철회는 처리 결과를 날짜와 함께 알린다 (리뷰 11/17 #2)
          final now = DateTime.now();
          toast(context, '${now.month}월 ${now.day}일, 이벤트·혜택 알림 ${v ? '받기에 동의했어요' : '받지 않기로 했어요'}');
        },
      ),
      if (role != 'trainer')
        SwitchRow(
          title: '휴식 끝 알림음',
          subtitle: '휴식이 끝나면 진동과 함께 짧은 소리로 알려요',
          value: demo.restSound,
          onChanged: (v) => demo.update(() => demo.restSound = v),
        ),
      // 알림 스위치 값은 그대로 두고, 쉬는 동안 멈춘다는 것만 알린다 (리뷰 11/03 #4)
      if (role != 'trainer' && demo.restMode && demo.pushOn)
        const Muted('쉬기 모드 중이라 알림이 잠시 멈췄어요', top: AppSpace.s, bottom: 0),
      if (role != 'trainer') ...[
        const H2('기록'),
        const RestModeSwitch(),
        LineRow(
          left: const Text('연속 기록 · 배지'),
          right: Muted('${demo.streak}일 · 기록 지키기권 ${demo.freezesLeft}회', bottom: 0),
          // 큰 글씨에서 이름이 한 글자씩 쪼개지지 않게 오른쪽 글을 아래로 (디자인 리뷰 12/02 #1)
          rightBelowOnLargeText: true,
          showArrow: true,
          onTap: () => Navigator.pushNamed(context, Routes.records),
        ),
      ],
      const _HelpRows(),
      const H2('계정'),
      // 1차는 트레이너 기능을 숨긴다 (리뷰 12/01 #1)
      if (role == 'user' && AppConfig.trainerFeatures)
        LineRow(left: const Text('PT 코드 입력'), showArrow: true, onTap: () => Navigator.pushNamed(context, Routes.ptCode)),
      // 회원도 끊을 수 있고 선생님께 알린다 (결정 d1104-2). 받은 일지는 남는다 (결정 d1104-1)
      if (role == 'member')
        LineRow(
          left: const Text('선생님과 연결 끊기'),
          showArrow: true,
          onTap: () async {
            final ok = await confirmDialog(context,
                title: '선생님과 연결을 끊을까요?',
                body: '${demo.ptDisconnectLine(demo.memberName, DateTime.now())}\n\n받은 일지는 계속 볼 수 있어요. 수업 영상은 ${AppConfig.videoKeepDays}일 뒤 사라지니, 남기려면 미리 내 폰에 저장하세요. 선생님은 더 이상 내 일지를 볼 수 없고, 선생님께 알림이 가요. 다시 이으려면 선생님께 새 PT 코드를 받아야 해요.',
                keepLabel: '그대로 두기',
                okLabel: '연결 끊기',
                danger: true);
            if (!ok || !context.mounted) return;
            demo.update(() {
              demo.role = 'user';
              demo.ptEnded = true;
            });
            final until = demo.ptFreeUntil;
            // 끊은 뒤에도 언제까지 무료인지 바로 알린다 (리뷰 11/21 #1)
            toast(context, until == null ? '선생님과 연결을 끊고 알렸어요' : '선생님과 연결을 끊고 알렸어요. ${until.month}월 ${until.day}일까지 무료로 쓸 수 있어요');
          },
        ),
      if (role == 'trainer')
        LineRow(left: const Text('회원 관리·초대 코드'), showArrow: true, onTap: () => demo.openTrainerTab('회원·일지')),
      if (role != 'trainer')
        LineRow(left: const Text('구독'), showArrow: true, onTap: () => Navigator.pushNamed(context, Routes.subscribe)),
      // 위험한 줄은 실수로 누르지 않게 떼어서 맨 아래에 (디자인 리뷰 10/29 #6)
      const SizedBox(height: AppSpace.m),
      const _AccountDangerRows(),
    ]);
  }
}

/// 둘러보기(로그인 전) 내 정보: 로그인하면 쓸 수 있는 것과 조건 수정 (디자인 리뷰 12/02 #4)
class _GuestProfile extends StatelessWidget {
  const _GuestProfile();

  @override
  Widget build(BuildContext context) {
    return TabBody(children: [
      const H1('내 정보'),
      const Muted('로그인 없이 둘러보는 중'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('로그인하면 이런 걸 쓸 수 있어요', style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.xsPlus),
          // 무료 횟수는 설정값으로 (리뷰 12/03 #4)
          const BulletList(['내 몸에 맞춘 AI 식단·운동 루틴 (월 ${AppConfig.freeMonthlyAiLimit}회 무료)', '식단 사진 올리고 AI 답변 받기', '연속 기록, 배지, 운동 달력', AppConfig.trainerFeatures ? '매일 알림, PT 운동일지' : '매일 알림']),
          AppButton('로그인하기', onPressed: () => Navigator.pushNamed(context, Routes.login)),
        ]),
      ),
      const _ConditionRows(),
      const Muted('둘러보며 입력한 정보는 이 기기에만 저장돼요.', bottom: 0),
      const _HelpRows(),
    ]);
  }
}

/// 문의하기·약관·앱 버전. 궁금하거나 불안할 때 찾을 곳 (리뷰 12/03 #1)
/// 약관 원문은 검토 대기라 동의 화면과 같은 초안 자리 시트를 연다
class _HelpRows extends StatelessWidget {
  const _HelpRows();

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const H2('도움·약관'),
      LineRow(left: const Text('문의하기'), showArrow: true, onTap: () => _showContact(context)),
      LineRow(left: const Text('이용약관'), showArrow: true, onTap: () => showLegalDraft(context, '이용약관')),
      LineRow(left: const Text('개인정보처리방침'), showArrow: true, onTap: () => showLegalDraft(context, '개인정보처리방침')),
      // 처음 동의한 건강정보·국외 처리를 나중에 다시 확인하는 곳 (리뷰 12/03 #2)
      if (!demo.isGuest) LineRow(left: const Text('동의한 내용'), showArrow: true, onTap: () => _showConsents(context)),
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
          right: TextButton(onPressed: () => _copyEmail(context, sheet), child: const Text('복사')),
          rightBelowOnLargeText: true,
        ),
      ]),
    );
  }
}

/// 로그아웃·계정 삭제. 둘 다 한 번 묻고 실행한다 (디자인 리뷰 12/02 #4)
class _AccountDangerRows extends StatelessWidget {
  const _AccountDangerRows();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // 잘못 눌러 다시 로그인하는 일이 없게 한 번 묻는다 (리뷰 11/03 #2)
      LineRow(
        left: const Text('로그아웃'),
        onTap: () async {
          final ok = await confirmDialog(context,
              title: '로그아웃할까요?',
              body: '다시 쓰려면 카카오·구글·애플로 로그인해야 해요. 기록은 계정에 그대로 남아 있어요.',
              keepLabel: '그만두기',
              okLabel: '로그아웃');
          if (ok) {
            clearLogDrafts();
            demo.logout();
          }
        },
      ),
      LineRow(
        left: const Text('계정 삭제', style: TextStyle(color: AppColors.warningText)),
        // 스토어 심사에 필요한 앱 안 계정 삭제. 무엇이 지워지는지 먼저 알린다 (리뷰 11/11 #5)
        onTap: () async {
          final ok = await confirmDialog(context,
              title: '계정을 지울까요?',
              // 서버 함수(delete-account)가 실제로 지우는 것만 적는다. 몸 정보·기록은 아직 이 폰에만 있다 (리뷰 12/03 #3)
              body: '로그인 계정(카카오·구글·애플 고유번호, 닉네임, 이메일)이 지워져요. 몸 정보, 식단·운동 기록은 지금 이 폰에만 저장돼 있어서 함께 지워져요. 되돌릴 수 없어요.',
              keepLabel: '그만두기',
              okLabel: '지우기',
              danger: true);
          if (!ok || !context.mounted) return;
          final messenger = ScaffoldMessenger.of(context);
          if (!await runWithLoading(context, AuthService.deleteAccount)) {
            toastOn(messenger, '계정을 지우지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요');
            return;
          }
          clearLogDrafts();
          demo.logout();
          toastOn(messenger, AuthService.enabled ? '계정을 지웠어요' : '계정을 지웠어요 (데모)');
        },
      ),
    ]);
  }
}

/// 몸 정보·운동 조건·못 먹는 음식 수정 3줄. 게스트와 회원이 같이 쓴다 (디자인 리뷰 10/29 #1)
class _ConditionRows extends StatelessWidget {
  const _ConditionRows();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // 큰 글씨에서 낱자가 다음 줄로 넘어가지 않게 (디자인 리뷰 11/11 #1)
      LineRow(left: const WordText('몸 정보 수정'), showArrow: true, onTap: () => Navigator.pushNamed(context, Routes.body, arguments: 'edit')),
      LineRow(
        left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const WordText('운동 장소·장비 수정'),
          Muted(demo.conditionText, bottom: 0),
        ]),
        showArrow: true,
        onTap: () => Navigator.pushNamed(context, Routes.condition, arguments: 'edit'),
      ),
      LineRow(
        left: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const WordText('못 먹는 음식·아픈 부위 수정'),
          Muted(
              [
                demo.allergies.isEmpty && demo.allergyNote.isEmpty ? '못 먹는 음식 없음' : '못 먹는 음식 ${demo.allergies.length + (demo.allergyNote.isEmpty ? 0 : 1)}개',
                demo.painAreas.isEmpty ? '아픈 부위 없음' : demo.painAreas.join(', '),
              ].join(' · '),
              bottom: 0),
        ]),
        showArrow: true,
        onTap: () => Navigator.pushNamed(context, Routes.condition2, arguments: 'edit'),
      ),
    ]);
  }
}

/// S16 PT 코드 입력
class PtCodeScreen extends StatefulWidget {
  const PtCodeScreen({super.key});

  @override
  State<PtCodeScreen> createState() => _PtCodeScreenState();
}

class _PtCodeScreenState extends State<PtCodeScreen> {
  String code = '';

  /// 코드가 안 맞을 때 이유별 안내. 코드는 지우지 않아 고쳐 쓸 수 있다 (리뷰 11/04 #6)
  /// 목업에서는 데모 바의 '상황'으로 미리 본다
  static const _codeErrors = {
    '코드 틀림': '코드가 맞지 않아요. 선생님께 다시 확인해 주세요',
    '코드 만료': '기간이 지난 코드예요. 선생님께 새 코드를 받아 주세요',
    '코드 사용됨': '이미 쓴 코드예요. 코드는 한 번만 쓸 수 있어요. 선생님께 새 코드를 받아 주세요',
  };
  String? error;

  @override
  Widget build(BuildContext context) {
    return AppPage(title: 'PT 코드 입력', children: [
      const Muted('선생님께 받은 6자리 코드를 입력하면 운동일지가 열려요.'),
      // 모르는 사이에 식단이 공유되지 않게 연결 전에 알린다 (결정 d1129-1). 문구는 약관 검토 대기
      const WarningBox('연결하면 선생님이 내 식단 기록(사진·메모·AI 답변·칼로리)을 볼 수 있어요', top: 0, caution: true),
      const SizedBox(height: AppSpace.m),
      // 진짜 코드처럼 보이는 예시 대신 '숫자 6자리', 붙여 넣은 공백·하이픈은 빼고 숫자만 남긴다 (리뷰 11/03 #7)
      TextField(
        maxLength: 6,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: AppText.number.copyWith(fontWeight: FontWeight.w400, letterSpacing: 4),
        decoration: InputDecoration(
          hintText: '숫자 6자리',
          counterText: '',
          errorText: error,
          // 안내가 놓치면 안 되는 내용이라 글씨만 본문 크기로
          errorStyle: AppText.body.copyWith(color: AppColors.warningText),
        ),
        onChanged: (v) => setState(() {
          code = v;
          error = null;
        }),
      ),
      // 6자리가 되기 전에는 버튼을 흐리게
      AppButton('연결하기', onPressed: code.length < 6 ? null : () {
        final problem = _codeErrors[demo.failMode];
        if (problem != null) {
          setState(() => error = problem);
          return;
        }
        demo.update(() {
          demo.role = 'member';
          demo.ptEnded = false;
        });
        demo.openPtTab('운동일지');
        Navigator.pushNamedAndRemoveUntil(context, Routes.main, (_) => false);
        toast(context, 'PT 회원으로 연결됐어요. 운동일지가 열렸고, 선생님이 내 식단 기록을 볼 수 있어요');
      }),
    ]);
  }
}

/// S17 구독
class SubscribeScreen extends StatefulWidget {
  const SubscribeScreen({super.key});

  @override
  State<SubscribeScreen> createState() => _SubscribeScreenState();
}

class _SubscribeScreenState extends State<SubscribeScreen> {
  /// 처음엔 월 요금, 연 요금 칸에 얼마나 저렴한지 표시 (결정 d1103-3)
  String bill = '월';
  static final _yearLabel = '연 ${((1 - AppConfig.yearlyPrice / (AppConfig.monthlyPrice * 12)) * 100).floor()}% 저렴';

  @override
  Widget build(BuildContext context) {
    return AppPage(title: '구독', children: [
      // 무제한으로 오해하지 않게 '더 많이', 몇 회로 느는지와 자동 연장·해지를 함께 알린다 (리뷰 11/03 #6)
      const H1('AI를 더 많이 쓰세요'),
      const AppCard(child: BulletList(['식단·운동 루틴 생성 횟수 확대', 'AI 식단 답변 횟수 확대', '기록 지키기권 추가'])),
      Muted('무료는 AI를 한 달에 ${AppConfig.freeMonthlyAiLimit}회 쓸 수 있어요. 구독하면 몇 회로 늘어나는지는 출시 전에 정해요.',
          bottom: AppSpace.m),
      Seg(options: ['월', _yearLabel], value: bill, onChanged: (v) => setState(() => bill = v)),
      BigNumber(bill == '월' ? '월 ${formatNumber(AppConfig.monthlyPrice)}원' : '연 ${formatNumber(AppConfig.yearlyPrice)}원'),
      // 가격 판단에 중요한 월 환산은 회색 안내와 구분되게 굵은 청록 글씨로 (디자인 리뷰 11/03 #3, 글자 대비 11/22 #3)
      if (bill != '월')
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Text('월 약 ${formatNumber((AppConfig.yearlyPrice / 12 / 100).round() * 100)}원꼴이에요',
              style: AppText.bodyStrongAccent),
        ),
      AppButton('구독하기', onPressed: () => toast(context, '실제 앱에서는 앱스토어 결제 창이 열려요 (데모)')),
      const Muted('기간이 끝나면 자동으로 연장돼요 · 앱스토어에서 언제든 해지할 수 있어요', top: AppSpace.s),
      // 목업 표시는 로그인 화면처럼 맨 아래 안내(Disclaimer)로
      const Disclaimer(text: '예시 가격이에요. 실제 가격은 출시 전에 정해요.'),
    ]);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../routes.dart';
import '../services/auth_service.dart';
import '../state/demo_state.dart';
import '../state/main_tabs.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'logbook.dart';
import 'onboarding/result.dart';
import 'profile_help.dart';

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
      if (AuthService.isTrainerAccount) _ViewSwitch(),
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
        _ConditionRows(),
        // 로그인한 회원 화면에 둔다. 둘러보기는 위 로그인 카드가 같은 역할 (디자인 리뷰 11/12 #1)
        // 조건을 고친 뒤 '나중에'를 눌렀거나 횟수를 다 썼을 때 다시 만들 곳 (리뷰 11/11 #2)
        LineRow(
          left: TitleNote('식단·루틴 새로 만들기', demo.aiUsageText),
          showArrow: true,
          onTap: () => openPlanMaker(context),
        ),
      ],
      const H2('알림'),
      SwitchRow(
        title: '매일 알림',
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
        onChanged: (v) async {
          void apply(bool on) => demo.update(() {
                demo.marketingOptIn = on;
                final id = AuthService.userId;
                if (id != null) on ? demo.marketingAccounts.add(id) : demo.marketingAccounts.remove(id);
              });
          final messenger = ScaffoldMessenger.of(context);
          apply(v);
          // 계정에 저장하지 못했으면 스위치를 되돌린다. 끈 줄 알았는데 다시 로그인하면 켜져 있지 않게 (리뷰 12/15 #1)
          if (!await AuthService.saveConsent(marketing: v)) {
            apply(!v);
            toastOn(messenger, '저장하지 못했어요. 인터넷 연결을 확인하고 다시 눌러 주세요');
            return;
          }
          // 광고 알림 동의·철회는 처리 결과를 날짜와 함께 알린다 (리뷰 11/17 #2)
          final now = DateTime.now();
          toastOn(messenger, '${now.month}월 ${now.day}일, 이벤트·혜택 알림 ${v ? '받기에 동의했어요' : '받지 않기로 했어요'}');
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
        const Muted('쉬기 모드 중에는 알림이 멈춰요', top: AppSpace.s, bottom: 0),
      if (role != 'trainer') ...[
        const H2('기록'),
        RestModeSwitch(),
        // 내 기록 탭이 있으면 같은 화면이라 뺀다 (리뷰 12/10 #2)
        if (!recordsTab)
          LineRow(
            left: const Text('연속 기록 · 배지'),
            right: Muted('${demo.streak}일 · 기록 지키기권 ${demo.freezesLeft}회', bottom: 0),
            // 큰 글씨에서 이름이 한 글자씩 쪼개지지 않게 오른쪽 글을 아래로 (디자인 리뷰 12/02 #1)
            rightBelowOnLargeText: true,
            showArrow: true,
            onTap: () => Navigator.pushNamed(context, Routes.records),
          ),
      ],
      HelpRows(),
      const H2('계정'),
      // 1차에도 내 PT 회원이 연결할 수 있게 한 줄 둔다 (결정 d1203-1, 리뷰 12/01 #1에서 숨겼던 것)
      if (role == 'user')
        LineRow(left: const Text('PT 코드 입력'), showArrow: true, onTap: () => Navigator.pushNamed(context, Routes.ptCode)),
      // 회원도 끊을 수 있고 선생님께 알린다 (결정 d1104-2). 받은 일지는 남는다 (결정 d1104-1)
      if (role == 'member')
        LineRow(
          left: const Text('선생님과 연결 끊기'),
          showArrow: true,
          onTap: () async {
            final ok = await confirmDialog(context,
                title: '선생님과 연결을 끊을까요?',
                body: '${demo.ptDisconnectLine(demo.memberName, DateTime.now())}\n\n받은 일지와 개인운동은 계속 볼 수 있어요. 수업 영상은 ${AppConfig.videoKeepDays}일 뒤 사라지니, 남기려면 미리 내 폰에 저장하세요. 선생님은 더 이상 내 일지를 볼 수 없고, 선생님께 알림이 가요. 다시 이으려면 선생님께 새 PT 코드를 받아야 해요.',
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
      _AccountDangerRows(),
    ]);
  }
}

/// 선생님 계정에만 보인다: 회원에게 어떻게 보이는지 바꿔 본다 (사용자 요청 2026-12-29).
/// 홈 맨 위는 비워 두기로 해서(상사 의견 12/21) 내 정보 맨 위에 둔다
class _ViewSwitch extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('화면 바꿔 보기', style: AppText.bodyStrong),
          const Muted('선생님에게만 보여요 · 회원 화면은 예시', bottom: AppSpace.xs),
          ChipWrap([
            for (final (role, name) in const [('trainer', '선생님'), ('user', '일반 회원'), ('member', 'PT 회원')])
              SelectChip(name, selected: demo.role == role, onSelected: (_) {
                if (demo.role == role) return;
                demo.viewAs(role);
              }),
          ]),
        ]),
      );
}

/// 둘러보기(로그인 전) 내 정보: 로그인하면 쓸 수 있는 것과 조건 수정 (디자인 리뷰 12/02 #4)
class _GuestProfile extends StatelessWidget {
  const _GuestProfile();

  @override
  Widget build(BuildContext context) {
    return TabBody(children: [
      const H1('내 정보'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('로그인하면 이런 걸 쓸 수 있어요', style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.s),
          // 무료 횟수는 설정값으로 (리뷰 12/03 #4)
          const BulletList(['내 몸에 맞춘 AI 식단·운동 루틴 (월 ${AppConfig.freeMonthlyAiLimit}회 무료)', '식단 사진 올리고 AI 답변 받기', '연속 기록, 배지, 운동 달력', AppConfig.trainerFeatures ? '매일 알림, PT 운동일지' : '매일 알림']),
          AppButton('로그인하기', onPressed: () => Navigator.pushNamed(context, Routes.login)),
        ]),
      ),
      _ConditionRows(),
      const Muted('입력한 정보는 이 기기에만 저장돼요.', top: AppSpace.s, bottom: 0),
      HelpRows(),
    ]);
  }
}

/// 로그아웃·계정 삭제. 둘 다 한 번 묻고 실행한다 (디자인 리뷰 12/02 #4)
class _AccountDangerRows extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  _AccountDangerRows();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // 잘못 눌러 다시 로그인하는 일이 없게 한 번 묻는다 (리뷰 11/03 #2)
      LineRow(
        left: const Text('로그아웃'),
        onTap: () async {
          final ok = await confirmDialog(context,
              title: '로그아웃할까요?',
              // 서버에 저장하기 전까지는 다시 로그인해도 돌아오지 않는다. 저장이 되면 되돌린다 (리뷰 12/23 #1, docs/출시전_할일.md)
              body: '몸 정보와 식단·운동 기록은 지금 이 폰에만 있어서, 로그아웃하면 지워지고 되돌릴 수 없어요.',
              keepLabel: '그만두기',
              okLabel: '로그아웃',
              danger: true);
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
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  _ConditionRows();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // 큰 글씨에서 낱자가 다음 줄로 넘어가지 않게 (디자인 리뷰 11/11 #1)
      LineRow(left: const WordText('몸 정보 수정'), showArrow: true, onTap: () => Navigator.pushNamed(context, Routes.body, arguments: 'edit')),
      LineRow(
        left: TitleNote('운동 장소·장비 수정', demo.conditionText),
        showArrow: true,
        onTap: () => Navigator.pushNamed(context, Routes.condition, arguments: 'edit'),
      ),
      LineRow(
        left: TitleNote(
          '못 먹는 음식·아픈 부위 수정',
          [
            demo.allergies.isEmpty && demo.allergyNote.isEmpty ? '못 먹는 음식 없음' : '못 먹는 음식 ${demo.allergies.length + (demo.allergyNote.isEmpty ? 0 : 1)}개',
            demo.painAreas.isEmpty ? '아픈 부위 없음' : demo.painAreas.join(', '),
          ].join(' · '),
        ),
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
      const Muted('선생님께 받은 6자리 코드를 입력해 주세요.'),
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
          // 안내가 놓치면 안 되는 내용이라 글씨만 본문 크기로
          error: fieldError(error, style: AppText.body),
        ),
        onChanged: (v) => setState(() {
          code = v;
          error = null;
        }),
      ),
      // 6자리가 되기 전에는 버튼을 흐리게
      AppButton('연결하기', onPressed: code.length < 6 ? null : () {
        // 코드를 확인할 서버가 아직 없다. 실제 회원이 아무 숫자로 연결돼 예시 일지를 보지 않게 막는다.
        // 서버 연결은 docs/선생님_전달사항.md 2번. 둘러보기·데모 화면에서는 전처럼 미리 볼 수 있다
        final problem = demo.usesRealRecords ? 'PT 코드 연결은 아직 준비 중이에요. 조금만 기다려 주세요' : _codeErrors[demo.failMode];
        if (problem != null) {
          setState(() => error = problem);
          return;
        }
        demo.update(() {
          demo.role = 'member';
          demo.ptEnded = false;
        });
        demo.openPtTab('운동일지');
        // 몸 정보를 적은 적이 없으면 연결하자마자 이어서 적는다. 뒤로 가면 운동일지 (결정 d1220-1)
        final needsBody = !demo.planMade && !demo.calorieCalculated;
        final navigator = Navigator.of(context);
        navigator.pushNamedAndRemoveUntil(Routes.main, (_) => false);
        if (needsBody) navigator.pushNamed(Routes.body);
        toast(
            context,
            needsBody
                // 알림이 몸 정보 화면을 덮지 않게 짧게. 식단 공유는 바로 앞 주황 상자에서 알렸다 (디자인 리뷰 12/24 #5)
                ? 'PT 회원으로 연결됐어요. 이어서 몸 정보를 적어 주세요'
                : 'PT 회원으로 연결됐어요. 선생님이 내 식단 기록을 볼 수 있어요');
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
      AppCard(
          child: BulletList(
              ['AI 사용 한 달 ${AppConfig.freeMonthlyAiLimit}회 → ${AppConfig.subscribedMonthlyAiLimit}회 (식단·운동 루틴 생성, AI 식단 답변)', '기록 지키기권 추가'])),
      // 구독 횟수 확정 (결정 d1201-2)
      Muted('루틴 만들기와 식단 답변을 합친 횟수 · 매월 1일에 채워져요', bottom: AppSpace.m),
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

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../data/exercise_match.dart';
import '../../data/mock_data.dart';
import '../../logic/log_memo.dart';
import '../../routes.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../pt_booking.dart';
import 'routine_days.dart';

/// S12 운동일지 안내 (일반 회원)
class LogIntroTab extends StatelessWidget {
  const LogIntroTab({super.key});

  @override
  Widget build(BuildContext context) {
    return TabBody(children: [
      const H1('운동일지'),
      const Muted('PT 회원님 전용 기능이에요. 선생님이 수업마다 작성한 일지를 여기서 받아볼 수 있어요.'),
      // 흐린 일지가 내 기록처럼 보이지 않게 '예시'라고 쓰고, 글자가 읽히게 덜 흐리게 (리뷰 11/04 #7)
      const Muted('예시: PT를 시작하면 이렇게 받아요', top: AppSpace.s, bottom: AppSpace.xs),
      Opacity(
        opacity: 0.7,
        child: IgnorePointer(
          child: Column(children: [
            for (final log in workoutLogs.take(2))
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${log.date} · ${log.title}', style: AppText.bodyStrong),
                  Text(log.items.take(2).map((i) => '${i.name} ${i.dose}').join('\n')),
                ]),
              ),
          ]),
        ),
      ),
      // 카카오톡 채널로 바로 연결한다 (결정 d1104-5). 채널 주소를 받기 전까지는 자리만
      AppButton('카카오톡으로 PT 문의하기', onPressed: () => openKakaoChannel(context)),
      AppButton('PT 코드가 있어요',
          kind: ButtonKind.soft,
          onPressed: () => demo.isGuest
              ? requireLogin(context, '운동일지는 본인만 볼 수 있어야 해서, PT 코드는 로그인한 계정에 연결해요.')
              : Navigator.pushNamed(context, Routes.ptCode)),
    ]);
  }
}

/// S13 운동일지 목록 (PT 회원)
class LogListTab extends StatelessWidget {
  const LogListTab({super.key});

  @override
  Widget build(BuildContext context) {
    final logs = demo.logsOf(demo.memberName);
    return TabBody(children: [
      H1(demo.ptEnded ? '운동일지' : 'PT'),
      if (demo.ptEnded) ...[
        const Muted('선생님과 연결이 끊겼어요. 받은 일지와 영상, 개인운동은 계속 볼 수 있어요.'),
        AppButton('PT 코드가 있어요', kind: ButtonKind.soft, top: 0, onPressed: () => Navigator.pushNamed(context, Routes.ptCode)),
        const SizedBox(height: AppSpace.m),
      ] else ...[
        // 예약과 일지를 한 화면에 섞지 않고 위에서 골라 본다 (PT 탭 나누기, 결정 A)
        ViewTabs(options: const ['수업 예약', '운동일지', '개인운동'], value: demo.ptView, onChanged: (v) => demo.update(() => demo.ptView = v)),
        if (demo.ptView == '수업 예약') PtBookingScreen(embedded: true),
        if (demo.ptView == '개인운동') MemberRoutineView(),
        if (demo.ptView == '운동일지') const Muted('담당 선생님이 작성한 내 일지예요. 나만 볼 수 있어요.'),
      ],
      if (demo.ptEnded || demo.ptView == '운동일지') ...[
        if (logs.isEmpty) const AppCard(child: WordText('아직 받은 일지가 없어요. 수업이 끝나면 선생님이 여기 올려 줘요.')),
        for (final log in logs)
          AppCard(
            showArrow: true,
            onTap: () {
              demo.update(() {
                demo.firstLogSeen = true;
                demo.unseenLogs.remove(log);
              });
              Navigator.pushNamed(context, Routes.logDetail, arguments: log);
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: WordText('${log.date} · ${log.title}', style: AppText.bodyStrong)),
                // 안 본 일지를 구분한다 (리뷰 11/04 #7)
                LogStatusLabels(edited: log.edited, isNew: demo.unseenLogs.contains(log)),
              ]),
              Muted(
                '${log.items.length}종목'
                '${log.videos.isEmpty ? '' : ' · 영상 ${log.videos.length}개'}'
                // 긴 코멘트는 두 줄까지만 미리 보여 주고, 다 읽는 것은 일지를 열어서 (사용자 요청 2026-12-28)
                '${log.comment.isEmpty ? '' : ' · ${log.comment.replaceAll(RegExp(r'\s+'), ' ')}'}',
                bottom: 0,
                maxLines: 2,
              ),
            ]),
          ),
      ],
      // 보낸 루틴은 회원의 것이라 끊긴 뒤에도 남는다 (리뷰 01/02-2 #3)
      if (demo.ptEnded && (demo.sentRoutines[demo.memberName]?.isNotEmpty ?? false)) ...[const H2('받은 개인운동'), MemberRoutineView()],
    ]);
  }
}

/// S14 운동일지 상세
class LogDetailScreen extends StatelessWidget {
  const LogDetailScreen({super.key});

  /// 종목 한 줄. 세트마다 다른 기록은 이름 아래에, 자세 설명은 그 밑에 다 보여 준다 (사용자 요청 2026-12-28)
  Widget _item(BuildContext context, LogItem item) {
    final doses = doseLines(item.records);
    // 앱에 없는 종목은 볼 설명이 없어 누르는 표시를 붙이지 않는다 (디자인 리뷰 12/29 #5)
    final known = matchExercise(item.name);
    // 여러 줄이거나 '12개, 12개, 10개'처럼 길거나 설명이 있으면 이름 아래로
    final below = doses.length > 1 || doses.first.length > 20 || item.desc.isNotEmpty ||
        // 큰 글씨에서 어떤 줄은 그림 밑, 어떤 줄은 이름 밑이 되지 않게. LineRow와 같은 기준 (디자인 리뷰 12/29 #7)
        MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    return LineRow(
        showArrow: known != null,
        onTap: known == null ? null : () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: known.name),
        // 글이 길어도 그림은 이름 옆에
        left: Row(crossAxisAlignment: doses.length > 1 || item.desc.isNotEmpty ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          ExerciseThumb(item.name),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              WordText(item.name),
              if (below)
                for (final d in doses) Muted(d, bottom: 0),
              // 다음 종목의 글로 보이지 않게 구분선 위, 이름과 같은 줄에 맞춘다 (디자인 리뷰 12/29 #3)
              if (item.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: WordText(item.desc)),
            ]),
          ),
        ]),
        right: below ? null : Muted(item.dose, bottom: 0),
      );
  }

  @override
  Widget build(BuildContext context) {
    final arg = ModalRoute.of(context)?.settings.arguments;
    final log = arg is WorkoutLog ? arg : workoutLogs.first;
    // 새 일지가 들어와도 목록 순서와 상관없이 같은 영상을 가리키게 날짜·제목으로 구분한다
    String videoKey(int j) => '${log.date}-${log.title}-$j';
    return AppPage(title: '${log.date} · ${log.title}', children: [
      for (final (start, size) in groupsOf(log.items.length, (i) => log.items[i].linked)) ...[
        // 묶음이 어디서 끝나는지 보이게 카드 하나로 감싼다 (디자인 리뷰 12/29 #2)
        if (size > 1) ...[
          // 위 종목의 구분선에 붙지 않게
          if (start > 0) const SizedBox(height: AppSpace.m),
          SuperSetGroup(superSetLabel(size), children: [for (final item in log.items.sublist(start, start + size)) _item(context, item)]),
        ] else
          _item(context, log.items[start]),
      ],
      if (log.videos.isNotEmpty) ...[
        const H2('운동 영상'),
        for (var j = 0; j < log.videos.length; j++) ...[
          // Container 대신 Ink로 그려야 누를 때 물결이 색 위로 보인다 (디자인 리뷰 11/01 #1)
          InkWell(
            onTap: () => toast(context, '영상 재생 (데모)'),
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Ink(
              height: 130,
              decoration: BoxDecoration(color: AppColors.text, borderRadius: BorderRadius.circular(AppRadius.card)),
              child: Stack(children: [
                const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 44)),
                Positioned(
                  left: 12,
                  bottom: AppSpace.m,
                  child: Text(log.videos[j].name, style: AppText.small.copyWith(color: Colors.white)),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
            child: Row(children: [
              // '서버 보관 만료' 대신 쉬운 말로, 3일 이하면 경고색 (리뷰 11/02 #7)
              // PT 중에는 계속 보관, PT가 끝나면 30일 뒤 지운다 (사용자 결정 2026-11-19)
              Expanded(
                child: Builder(builder: (context) {
                  final left = demo.videoDaysLeft;
                  if (left == null) return const Muted('PT를 받는 동안은 계속 보관돼요', bottom: 0);
                  return WordText(
                      left <= 0 ? '보관 기간이 끝나 곧 지워져요. 남기려면 내 폰에 저장하세요' : 'PT가 끝나서 $left일 뒤 사라져요. 남기려면 내 폰에 저장하세요',
                      style: left <= 3 ? AppText.caption.copyWith(color: AppColors.warningText) : AppText.captionSub);
                }),
              ),
              if (demo.savedVideos.contains(videoKey(j)))
                const Muted('내 폰에 저장됨', bottom: 0)
              else
                OutlinedButton(
                  onPressed: () {
                    demo.update(() => demo.savedVideos.add(videoKey(j)));
                    toast(context, '영상을 내 폰에 저장했어요');
                  },
                  child: const Text('내 폰에 저장'),
                ),
            ]),
          ),
        ],
      ],
      if (log.edited) const Muted('선생님이 보낸 뒤에 고친 일지예요.', top: AppSpace.s),
      // 다른 강조 카드와 같은 모양 (디자인 리뷰 10/28 #6)
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.m),
        child: AppCard(
          accent: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Muted('선생님 코멘트', bottom: AppSpace.xs),
          if (log.comment.isNotEmpty) ...[
            Text(log.comment),
            const SizedBox(height: AppSpace.s),
          ],
          InfoTag(log.stamp),
        ]),
        ),
      ),
    ]);
  }
}

/// 카카오톡 채널 대화방을 연다. 카카오톡이 있으면 앱으로, 없으면 브라우저로 열린다 (결정 d1104-5)
Future<void> openKakaoChannel(BuildContext context) async {
  if (AppConfig.kakaoChannelUrl.isEmpty) {
    toast(context, '카카오톡 채널을 준비하고 있어요. 곧 연결할게요');
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  final ok = await launchUrl(Uri.parse(AppConfig.kakaoChannelUrl), mode: LaunchMode.externalApplication)
      .catchError((_) => false);
  if (!ok) toastOn(messenger, '카카오톡 채널을 열지 못했어요. 카카오톡에서 @movenote를 검색해 주세요');
}

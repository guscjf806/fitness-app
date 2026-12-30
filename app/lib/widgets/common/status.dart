/// 공용 부품: 운동 그림·통증 표시·로딩·경고
library;

import 'package:flutter/material.dart';

import '../../data/exercise_match.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../exercise_figure.dart';
import '../common.dart';

/// 운동 종목 썸네일: 동작 그림이 있으면 그림, 선생님이 직접 입력한 종목이면 첫 글자
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb(this.name, {super.key, this.size = 40});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final info = matchExercise(name);
    if (info != null) return ExerciseFigureView(info.id, size: size, radius: AppRadius.small);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: AppColors.primaryDark, borderRadius: BorderRadius.circular(AppRadius.small)),
      child: Text(name.characters.first,
          style: AppText.bodyStrong.copyWith(color: Colors.white)),
    );
  }
}

/// 끼니 이름에 맞는 아이콘. 홈 식단 줄과 식단 탭 카드가 같이 쓴다
IconData mealIcon(String slot) => switch (slot) {
      '아침' => Icons.wb_twilight,
      '점심' => Icons.wb_sunny_outlined,
      '간식' => Icons.cookie_outlined,
      '저녁' => Icons.nightlight_outlined,
      _ => Icons.restaurant_outlined,
    };

/// 줄 앞에 두는 동그란 아이콘 (끼니, 배지). 글씨 크기를 따라 커진다
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.background = AppColors.primarySoft, this.color = AppColors.primaryDark});

  IconBadge.meal(String slot, {super.key})
      : icon = mealIcon(slot),
        background = AppColors.primarySoft,
        color = AppColors.primaryDark;

  final IconData icon;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = scaledIcon(context, 36, max: 56);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: background),
      child: Icon(icon, size: scaledIcon(context, 20, max: 32), color: color),
    );
  }
}

/// 누를 수 없는 작은 정보 표시: 회색 알약, 주의할 내용만 주황 (결정 dd1101-infotag)
class InfoTag extends StatelessWidget {
  const InfoTag(this.text, {super.key, this.caution = false});
  final String text;
  final bool caution;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.xs),
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: caution ? AppColors.cautionSoft : AppColors.surface,
        ),
        child: Text(text,
            style: AppText.caption.copyWith(
              color: caution ? AppColors.caution : AppColors.text,
              fontWeight: caution ? FontWeight.w700 : FontWeight.w400,
            )),
      );
}

/// 아픈 부위와 겹치는 운동에 붙이는 표시. 예: '무릎·허리 주의' (디자인 리뷰 10/28 #2)
class PainTag extends StatelessWidget {
  const PainTag(this.areas, {super.key});
  final List<String> areas;

  @override
  Widget build(BuildContext context) => Text('${areas.join('·')} 주의',
      style: AppText.body.copyWith(color: AppColors.warningText, fontWeight: FontWeight.w700));
}

/// 아픈 부위와 겹치는 운동의 경고 문구 (운동 상세와 운동 진행에서 같이 쓴다)
String painPhrase(List<String> areas) => '${areas.join(', ')} 통증이 있으면 이 운동은 피하는 게 좋아요.';

/// 운동을 시작할 때 띄우는 토스트. 부위가 많으면 길어지니 두 곳까지만 이름을 적는다 (사용자 결정 2026-12-28)
String painToast(List<String> areas) =>
    '운동 중 ${areas.length <= 2 ? areas.join(', ') : '아픈 부위에'} 통증이 있으면 무게나 강도를 낮추거나 다른 운동부터 진행해 주세요';

/// '만드는 중' 로딩 표시: 빙글빙글 + 굵은 문구 + 회색 보조 문구 (디자인 리뷰 10/30 #5)
class LoadingView extends StatelessWidget {
  const LoadingView(this.message, {super.key, this.sub});
  final String message;
  final String? sub;

  @override
  // 큰 글씨에서 화면 끝에 붙지 않게 좌우 여백을 두고, 낱말 중간에서 끊기지 않게 (디자인 리뷰 11/16 #2)
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: AppColors.primary),
          const SizedBox(height: AppSpace.l),
          WordText(message, textAlign: TextAlign.center, style: AppText.bodyStrong),
          if (sub != null) Muted(sub!, align: TextAlign.center),
        ]),
      );
}

/// 빨간 큰 경고 상자 (디자인 리뷰 10/28 #3). [caution]이면 덜 급한 주황 '주의' 상자
class WarningBox extends StatelessWidget {
  const WarningBox(this.text, {super.key, this.top = AppSpace.m, this.caution = false, this.detail, this.details = const []});
  final String text;
  final double top;
  final bool caution;

  /// 제목 아래 보통 굵기 설명. 없으면 제목 한 줄만 (디자인 리뷰 11/26 #2)
  final String? detail;

  /// 설명이 여러 개일 때. 한 문단처럼 보이지 않게 하나씩 점을 붙여 띄운다 (디자인 리뷰 12/30 #5)
  final List<String> details;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(top: top),
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        color: caution ? AppColors.cautionSoft : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.box),
        border: Border.all(color: caution ? AppColors.caution : AppColors.warning),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // 글씨 크기를 따라 커지되 40px까지 (디자인 리뷰 11/27 #3)
        Icon(caution ? Icons.info_outline_rounded : Icons.warning_amber_rounded,
            color: caution ? AppColors.caution : AppColors.warning,
            size: scaledIcon(context, 26, max: 40)),
        const SizedBox(width: AppSpace.m),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // 큰 글씨에서 낱말 중간에서 끊기지 않게 (디자인 리뷰 11/13 #2)
            WordText(text, style: AppText.warning.copyWith(color: caution ? AppColors.caution : AppColors.warningText)),
            if (detail != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: WordText(detail!, style: AppText.warningDetail.copyWith(color: caution ? AppColors.caution : AppColors.warningText)),
              ),
            for (final d in details)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: WordText('• $d', style: AppText.warningDetail.copyWith(color: caution ? AppColors.caution : AppColors.warningText)),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// 일지 상태 표시: 수정됨(회색)·새 일지(청록 굵게). 회원 일지 목록과 선생님 시트가 같이 쓴다 (디자인 리뷰 11/08 #2)
class LogStatusLabels extends StatelessWidget {
  const LogStatusLabels({super.key, required this.edited, this.isNew = false});
  final bool edited;
  final bool isNew;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (edited) const Muted('수정됨', bottom: 0),
        if (edited && isNew) const SizedBox(width: AppSpace.s),
        if (isNew) const Text('새 일지', style: AppText.captionAccent),
      ]);
}

/// 글 앞에 두는 작은 로딩 원. '답변 받는 중'처럼 한 줄 안에서 기다림을 알린다 (디자인 리뷰 11/17 #3)
class InlineSpinner extends StatelessWidget {
  const InlineSpinner({super.key, this.size = 14});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
      );
}

/// '내가 올린 식단' 글의 AI 답변 상태 (디자인 리뷰 11/17 #1)
enum MealReplyState { pending, newReply, failed }

/// 받는 중(회색)·답변 왔어요(청록 굵게)·못 받았어요(주황 굵게)를 한 곳에서 꾸민다
class MealPostStatus extends StatelessWidget {
  const MealPostStatus(this.state, {super.key});
  final MealReplyState state;

  @override
  Widget build(BuildContext context) => switch (state) {
        // 멈춘 것처럼 보이지 않게 작은 로딩 원을 앞에 둔다 (디자인 리뷰 11/17 #3)
        MealReplyState.pending => const Row(children: [
            InlineSpinner(),
            SizedBox(width: AppSpace.s),
            Flexible(child: Muted('AI 답변을 받는 중이에요', bottom: 0)),
          ]),
        MealReplyState.newReply => const Text('답변 왔어요', style: AppText.captionAccent),
        MealReplyState.failed => const WordText('답변을 못 받았어요 · 눌러서 다시 받기', style: AppText.captionCaution),
      };
}

/// 굵은 제목 + 회색 설명 + 버튼으로 된 알림 카드. 홈·식단·운동 탭이 같이 쓴다 (디자인 리뷰 12/27 #6)
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.title, this.body, required this.action, this.accent = false});
  final String title;
  final String? body;

  /// 아래에 놓는 버튼(AppButton 또는 ButtonPair)
  final Widget action;
  final bool accent;

  @override
  Widget build(BuildContext context) => AppCard(
        accent: accent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          WordText(title, style: AppText.bodyStrong),
          if (body case final b?) Muted(b, bottom: 0),
          action,
        ]),
      );
}

/// 로그인했지만 식단·루틴을 만든 적이 없는 회원에게, 보이는 것이 예시라고 알리고 만들기로 보낸다 (리뷰 12/20 #2)
class PlanExampleBanner extends StatelessWidget {
  const PlanExampleBanner({super.key, required this.onMake});
  final VoidCallback onMake;

  @override
  Widget build(BuildContext context) {
    if (!demo.showsExamplePlan) return const SizedBox.shrink();
    return NoticeCard(
      accent: true,
      title: '아직 예시예요',
      action: AppButton('식단·운동 루틴 만들기', onPressed: onMake),
    );
  }
}

/// 못 먹는 음식·아픈 부위를 고치고 '나중에'를 눌렀을 때 식단·운동 탭 맨 위에 둔다 (결정 d1111-1).
/// 안전을 위한 수정이라 새로 만들어도 무료 횟수를 쓰지 않는다 (결정 d1107-1)
class PlanOutdatedBanner extends StatelessWidget {
  const PlanOutdatedBanner({super.key, required this.onRegenerate});

  /// 내 정보의 '식단·루틴 새로 만들기'와 같은 길(기간 선택 → 만드는 중)로 보낸다 (리뷰 11/12 #5)
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    if (!demo.planOutdated || demo.isGuest) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 아픈 부위 경고보다 덜 무섭게 주황 '주의'로 (사용자 요청 2026-11-11)
      // 무엇이 바뀌었는지와 무료 횟수를 쓰지 않는다는 것까지 알린다 (리뷰 11/12 #4)
      const WarningBox('못 먹는 음식·아픈 부위가 바뀌었어요. 안전을 위해 새로 만들어 주세요. 무료 횟수는 쓰지 않아요.', top: 0, caution: true),
      AppButton('새로 만들기', kind: ButtonKind.soft, top: AppSpace.s, onPressed: onRegenerate),
      const SizedBox(height: AppSpace.m),
    ]);
  }
}

/// 고른 기간(일주일·한 달)이 지나면 식단·운동 탭 맨 위에서 알린다. 식단·루틴은 그대로 보인다 (결정 d1226-1).
/// 안전 때문에 새로 만들어야 하는 띠가 있으면 그것만 보인다
class PlanPeriodBanner extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  PlanPeriodBanner({super.key, required this.onRegenerate, this.strong = true});
  final VoidCallback onRegenerate;

  /// 화면에 '운동 시작' 같은 진한 버튼이 이미 있으면 false. 권하는 버튼은 연하게, 다른 버튼은 조용하게 (디자인 리뷰 12/27 #1)
  final bool strong;

  @override
  Widget build(BuildContext context) {
    if (!demo.planPeriodEnded || demo.planOutdated) return const SizedBox.shrink();
    final month = demo.planPeriod == '한 달';
    final main = strong ? ButtonKind.primary : ButtonKind.soft;
    final other = strong ? ButtonKind.soft : ButtonKind.quiet;
    final cost = demo.ptFree
        ? 'PT 회원은 무료라 횟수를 쓰지 않아요.'
        : demo.quotaExhausted
            ? '이번 달 무료 횟수는 다 썼어요.'
            : '새로 만들면 무료 횟수 1회를 써요.';
    return NoticeCard(
      accent: true,
      title: '${month ? '한 달이' : '일주일이'} 지났어요. 새로 만들까요?',
      body: cost,
      action: ButtonPair(
        // 무료 횟수를 다 썼으면 눌러도 만들 수 없으니 '한 번 더 하기'를 진하게 권한다 (리뷰 12/27 #4)
        left: AppButton('한 번 더 하기', kind: demo.quotaExhausted ? main : other, onPressed: () {
          demo.update(() => demo.planPeriodFrom = demo.today);
        }),
        right: AppButton('새로 만들기', kind: demo.quotaExhausted ? other : main, onPressed: onRegenerate),
      ),
    );
  }
}

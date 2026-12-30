import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../config.dart';
import '../data/mock_data.dart';
import '../routes.dart';
import '../services/photo_picker.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/meal_amount_sheet.dart';
import 'meal_reply.dart';

/// 지금 시각에 맞는 끼니 (식단 올리기의 처음 값)
String mealSlotFor(DateTime t) => switch (t.hour) {
      >= 5 && < 10 => '아침',
      >= 10 && < 15 => '점심',
      >= 17 && < 21 => '저녁',
      _ => '간식',
    };

/// S09 식단 올리기
class MealPostScreen extends StatefulWidget {
  const MealPostScreen({super.key});

  @override
  State<MealPostScreen> createState() => _MealPostScreenState();
}

class _MealPostScreenState extends State<MealPostScreen> {
  Uint8List? photo;
  bool get photoPicked => photo != null;
  String note = '';

  /// 어느 끼니인지. 늘 '점심'으로 저장되지 않게 고른다 (리뷰 11/01 #4)
  String slot = mealSlotFor(DateTime.now());

  /// 사진첩을 연다. 고르지 않고 닫으면 전에 고른 사진을 그대로 둔다 (사용자 요청 2026-12-27)
  Future<void> _pick() async {
    try {
      final picked = await pickMealPhoto();
      if (picked == null || !mounted) return;
      setState(() => photo = picked);
    } on PhotoPickError catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _post() async {
    // 무료 PT 회원은 하루 사진 수로 막는다 (사용자 결정 2026-11-19)
    if (demo.photoLimitReached) {
      toast(context, '오늘 올릴 수 있는 ${AppConfig.ptDailyPhotoLimit}번을 다 썼어요. 내일 다시 올려 주세요');
      return;
    }
    // 사진이나 글 중 하나만 있어도 올린다 (결정 d1101-2)
    if (!photoPicked && note.trim().isEmpty) {
      toast(context, '사진이나 설명을 넣어 주세요');
      return;
    }
    // 무료 횟수를 다 썼으면 막지 않고 AI 답변 없이 기록만 남긴다. 기록 습관·연속 기록이 끊기지 않게 (결정 d1201-1)
    if (demo.quotaExhausted) {
      demo.update(() => demo.mealPosts.insert(
          0, MealPost('오늘 $slot', note.isEmpty ? '(설명 없음)' : note, '', isToday: true, hasPhoto: photoPicked, photo: photo, replied: false, recordOnly: true)));
      final messenger = ScaffoldMessenger.of(context);
      final nav = Navigator.of(context);
      nav.pop();
      // 칼로리가 0으로 남지 않게 먹은 양을 바로 묻는다. 식단표 칼로리로 대략 센다 (결정 d1212-1)
      final plan = demo.todayMeals.where((m) => m.title == slot).firstOrNull?.kcal;
      // 알림 띠가 창에 가려지지 않게 창이 닫힌 뒤에 띄운다 (디자인 리뷰 12/17 #2)
      if (plan != null) await pickMealAmount(nav.context, slot, plan);
      toastOn(messenger, 'AI 답변 없이 기록했어요');
      return;
    }
    demo.update(() => demo.mealPosts.insert(
        0, MealPost('오늘 $slot', note.isEmpty ? '(설명 없음)' : note, sampleMealReply, isToday: true, hasPhoto: photoPicked, photo: photo, replied: false)));
    Navigator.pushReplacementNamed(context, Routes.mealReply, arguments: const MealReplyArgs(0, fresh: true));
  }

  /// 쓰던 내용(사진·설명)이 있는지
  bool get dirty => photoPicked || note.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final limit = demo.photoLimitReached;
    // 쓰던 내용이 있는데 뒤로 가면 지울지 먼저 묻는다 (리뷰 11/01 #3)
    return DiscardGuard(
      dirty: dirty,
      title: '쓰던 내용을 지울까요?',
      body: '나가면 고른 사진과 설명이 사라져요.',
      keepLabel: '계속 쓰기',
      okLabel: '지우고 나가기',
      child: AppPage(title: '식단 올리기', children: [
      // PT로 연결돼 있으면 선생님도 본다 (결정 d1129-1, d1101-1을 바꿈). 문구는 약관 검토 대기
      Muted(demo.role == 'member' && !demo.ptEnded
          ? '나와 선생님이 볼 수 있어요. 답변을 위해 AI도 확인해요.'
          : '나만 볼 수 있어요. 답변을 위해 AI만 확인해요.'),
      // 사진을 고르기 전에 오늘 한도가 찼다는 걸 먼저 알린다 (리뷰 11/21 #3)
      // 글만 올린 것도 세니 '장' 대신 '번'으로 (리뷰 11/22 #5)
      if (limit)
        WarningBox('오늘 올릴 수 있는 ${AppConfig.ptDailyPhotoLimit}번을 다 썼어요. 내일 다시 올려 주세요', top: 0, caution: true),
      const FieldLabel('어느 끼니인가요?'),
      Seg(options: const ['아침', '점심', '저녁', '간식'], value: slot, onChanged: (v) => setState(() => slot = v)),
      // 다시 눌러도 사진이 말없이 빠지지 않게: 누르면 바꾸기, 빼기는 따로 (리뷰 11/01 #2)
      MealPhotoBox(
        label: limit ? '오늘은 더 올릴 수 없어요' : (photoPicked ? '사진이 선택됐어요 · 눌러서 바꾸기' : '눌러서 사진 선택'),
        photo: photo,
        // 한도가 차면 사진·설명 칸도 흐리게 해서 쓰고 나서야 못 올리는 일이 없게 (리뷰 11/22 #5)
        onTap: limit ? null : _pick,
      ),
      if (photoPicked)
        Align(
          alignment: Alignment.centerRight,
          child: EndTextButton('사진 빼기', onPressed: () => setState(() => photo = null)),
        ),
      TextFormField(
        enabled: !limit,
        decoration: const InputDecoration(labelText: '한 줄 설명', hintText: '예: 닭가슴살 150g, 현미밥 1공기'),
        onChanged: (v) => setState(() => note = v),
      ),
      if (!photoPicked && note.trim().isNotEmpty) const Muted('사진이 있으면 더 정확해요', top: AppSpace.xs, bottom: 0),
      const SizedBox(height: AppSpace.m),
      // 실제 사용 횟수를 보여 주고, 다 썼으면 누르기 전에 알린다 (리뷰 11/01 #1)
      if (demo.photoLimitReached)
        const SizedBox.shrink()
      else if (demo.quotaExhausted)
        // 빨강은 통증 같은 위험 안내에만. 횟수 한도는 주황 (디자인 리뷰 11/22 #2)
        // 언제 다시 생기는지도 함께. 횟수 소진 시트와 같은 말 (리뷰 12/01 #2)
        // 다 써도 기록은 남길 수 있다고 먼저 알린다 (결정 d1201-1)
        WarningBox('이번 달 AI 무료 횟수를 다 썼어요',
            detail: '올리면 AI 답변 없이 사진·메모만 기록돼요. '
                '${AppConfig.nextQuotaReset(DateTime.now()).month}월 1일에 다시 ${AppConfig.freeMonthlyAiLimit}회가 생겨요',
            top: 0,
            caution: true)
      else
        Muted(demo.ptFree
            ? '올리면 AI가 확인해서 답변해요 · PT 회원은 무료예요 (오늘 ${demo.photosToday} / ${AppConfig.ptDailyPhotoLimit}번)'
            : '올리면 AI가 확인해서 답변해요 · 이번 달 ${demo.aiUsedShown} / ${AppConfig.freeMonthlyAiLimit}회 사용'),
      AppButton(demo.quotaExhausted && !demo.photoLimitReached ? '기록만 하기' : '올리기', onPressed: demo.photoLimitReached ? null : _post),
    ]),
    );
  }
}

class MealPhotoBox extends StatelessWidget {
  const MealPhotoBox({super.key, required this.label, this.onTap, this.photo});
  final String label;
  final VoidCallback? onTap;

  /// 고른 사진. 있으면 자리 표시 대신 사진을 보여 준다 (사용자 요청 2026-12-27)
  final Uint8List? photo;

  /// 올린 글의 사진 자리. 앱을 다시 열어 사진이 없으면 까닭을 알린다
  factory MealPhotoBox.of(MealPost post) => MealPhotoBox(
      label: post.photo == null && post.isToday ? '올린 사진은 앱을 다시 열면 보이지 않아요' : '식단 사진', photo: post.photo);

  @override
  Widget build(BuildContext context) {
    // 누를 수 없는 사진 자리(AI 답변 화면)는 버튼처럼 보이지 않게 (디자인 리뷰 10/29 #7)
    final tappable = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      child: photo != null ? _photo(context, photo!, tappable) : InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        // Container 대신 Ink로 그려야 누를 때 물결이 색 위로 보인다 (디자인 리뷰 11/01 #1)
        child: Ink(
          height: 150,
          decoration: BoxDecoration(
            color: tappable ? AppColors.primarySoft : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: tappable ? Border.all(color: AppColors.primary) : null,
          ),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                tappable ? Icons.photo_camera_outlined : Icons.image_outlined,
                // 큰 글씨에서 아래 글보다 작아 보이지 않게 (디자인 리뷰 12/03 #4)
                size: scaledIcon(context, 24, max: 40),
                color: tappable ? AppColors.primaryDark : AppColors.textSub),
            const SizedBox(height: AppSpace.xs),
            WordText(label, textAlign: TextAlign.center, style: tappable ? AppText.captionLink : AppText.captionSub),
          ]),
          ),
        ),
      ),
    );
  }

  /// 물결이 사진에 가리지 않게 누르는 자리를 사진 위에 얹는다 (디자인 리뷰 12/28 #7)
  Widget _photo(BuildContext context, Uint8List bytes, bool tappable) => MergeSemantics(
        child: Stack(children: [
          _photoAndLabel(bytes, tappable),
          if (tappable)
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.card)),
              ),
            ),
        ]),
      );

  Widget _photoAndLabel(Uint8List bytes, bool tappable) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.memory(
            bytes,
            height: 220,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: '식단 사진',
            errorBuilder: (_, _, _) => const SizedBox(
              height: 220,
              child: ColoredBox(
                color: AppColors.surface,
                child: Center(child: WordText('이 사진은 보여 줄 수 없어요', style: AppText.captionSub)),
              ),
            ),
          ),
        ),
        if (tappable)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s),
            child: WordText(label, textAlign: TextAlign.center, style: AppText.captionLink),
          ),
      ]);
}

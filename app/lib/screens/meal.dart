/// 식단 화면 모음. 식단 탭(S08), 식단 올리기(S09, meal_post.dart), AI 답변(S10, meal_reply.dart) (디자인 리뷰 11/17 #5)
library;

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../logic/meal_cost.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/budget_sheet.dart';
import '../widgets/common.dart';
import '../widgets/failure.dart';
import '../widgets/meal_amount_sheet.dart';
import 'meal_post.dart';
import 'meal_reply.dart';
import 'onboarding/result.dart';

export 'meal_post.dart';
export 'meal_reply.dart';

/// S08 식단
class MealTab extends StatefulWidget {
  const MealTab({super.key});

  @override
  State<MealTab> createState() => _MealTabState();
}

class _MealTabState extends State<MealTab> {
  /// 처음에는 오늘 요일 칸을 연다 (리뷰 12/05 #2)
  int day = demo.todayIndex;
  int _openedOn = demo.todayIndex;

  @override
  Widget build(BuildContext context) {
    // 켜 둔 채 날짜가 바뀌면 새 오늘 칸으로 (리뷰 12/19 #2)
    if (_openedOn != demo.todayIndex) day = _openedOn = demo.todayIndex;
    final meals = demo.mealsOn(day);
    final total = meals.fold<int>(0, (sum, m) => sum + m.kcal);
    if (demo.isGuest) {
      return TabBody(children: [
        const H1('예시 식단'),
        const GuestBanner('로그인하면 내 목표 칼로리에 맞춘 식단을 만들고, 먹은 식단을 올려 AI 답변을 받을 수 있어요.'),
        DayChips(labels: dayLabels, selected: day, today: demo.todayIndex, onSelect: (i) => setState(() => day = i)),
        for (final m in meals) _MealCard(m),
        AppButton('오늘 식단 올리기',
            onPressed: () => requireLogin(context, '식단 사진은 내 계정에만 안전하게 보관하고, AI 답변은 횟수 관리가 필요해서 로그인 후에 쓸 수 있어요.')),
        const Disclaimer(text: '예시 식단은 의료 조언이 아닙니다.'),
      ]);
    }
    return TabBody(children: [
      const H1('식단'),
      PlanExampleBanner(onMake: () => openPlanMaker(context)),
      PlanOutdatedBanner(onRegenerate: () => openPlanMaker(context)),
      PlanPeriodBanner(onRegenerate: () => openPlanMaker(context)),
      BudgetCard(),
      DayChips(labels: dayLabels, selected: day, today: demo.todayIndex, onSelect: (i) => setState(() => day = i)),
      const Muted("g(그램) 수와 칼로리는 AI가 추정한 값이에요. 같은 음식이 없으면 '없으면 →' 뒤의 음식으로 바꿔 드세요.", bottom: AppSpace.sPlus),
      for (final m in meals) _MealCard(m, canCheck: day == demo.todayIndex),
      LineRow(
        left: const Text('합계', style: AppText.bodyStrong),
        // 목표와 비교할 수 있게 (리뷰 11/01 #7)
        right: Text('${formatNumber(total)} / 목표 ${formatNumber(demo.tdee.target)} kcal', style: AppText.bodyStrong),
        // 큰 글씨에서 '합계'가 쪼개지지 않게 숫자를 아래로 (디자인 리뷰 12/02 #2)
        rightBelowOnLargeText: true,
      ),
      if (demo.usesBudget)
        LineRow(
          left: Text(demo.budgetSnack ? '하루 재료값' : '하루 재료값 (간식 빼고)', style: AppText.bodyStrong),
          right: Text(costOf(budgetMeals(meals, snack: demo.budgetSnack)).text, style: AppText.bodyStrong),
          rightBelowOnLargeText: true,
        ),
      const H2('내가 올린 식단'),
      if (demo.mealPosts.isEmpty) const Muted('아직 올린 식단이 없어요. 아래 버튼으로 첫 끼니를 올려 보세요.'),
      for (var i = 0; i < demo.mealPosts.length; i++)
        AppCard(
          // 기록만 한 글은 AI 답변 대신 올린 사진·메모를 보고 지울 수 있는 창을 연다 (결정 d1201-1, 리뷰 12/10 #3)
          showArrow: true,
          onTap: demo.mealPosts[i].recordOnly
              ? () => _openRecordOnly(context, demo.mealPosts[i])
              : () => Navigator.pushNamed(context, Routes.mealReply, arguments: i),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(demo.mealPosts[i].date, style: AppText.bodyStrong),
            if (_hasNote(demo.mealPosts[i].note)) Muted(demo.mealPosts[i].note, bottom: AppSpace.xs),
            // 답변을 못 받은 글에 답변 첫 줄이 보이면 답이 온 줄 안다 (리뷰 11/16 #1)
            if (demo.mealPosts[i].recordOnly)
              const Muted('AI 답변 없이 기록만 했어요', bottom: 0)
            else if (demo.replyPending.contains(demo.mealPosts[i]))
              const MealPostStatus(MealReplyState.pending)
            else if (demo.mealPosts[i].replied) ...[
              // 나가 있는 동안 온 답변은 열어 볼 때까지 표시한다 (결정 d1116-1)
              if (!demo.mealPosts[i].seen) const MealPostStatus(MealReplyState.newReply),
              Text(demo.mealPosts[i].reply, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
            ] else
              const MealPostStatus(MealReplyState.failed),
          ]),
        ),
      AppButton('오늘 식단 올리기', onPressed: () => Navigator.pushNamed(context, Routes.mealPost)),
      const Disclaimer(),
    ]);
  }
}

String _slotOf(MealPost post) => post.date.replaceFirst('오늘 ', '');

/// 그 끼니의 오늘 식단표 칼로리. 식단표에 없는 끼니면 null
int? _planKcal(MealPost post) => demo.todayMeals.where((m) => m.title == _slotOf(post)).firstOrNull?.kcal;

/// 메모 없이 사진만 올린 글은 빈 줄을 남기지 않는다 (디자인 리뷰 12/13 #2). 올릴 때 빈 메모는 '(설명 없음)'으로 저장된다
bool _hasNote(String note) => note.trim().isNotEmpty && note != '(설명 없음)';

/// 기록만 한 식단 글: 올린 사진·메모를 다시 보고, 잘못 올렸으면 지운다 (리뷰 12/10 #3)
void _openRecordOnly(BuildContext context, MealPost post) {
  showAppSheet<void>(
    context,
    builder: (sheetContext) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetTitle(post.date),
      const Muted('AI 답변 없이 기록만 했어요'),
      if (post.hasPhoto) const MealPhotoBox(label: '식단 사진'),
      if (_hasNote(post.note)) Text(post.note),
      // 먹은 양으로 오늘 칼로리를 센다. 오늘 끼니만 고칠 수 있다 (결정 d1212-1)
      if (post.isToday && _planKcal(post) != null)
        LineRow(
          left: const Text('먹은 양'),
          right: Muted(demo.eatenMeals.contains(_slotOf(post)) ? demo.eatenAmount(_slotOf(post)) : '고르기', bottom: 0),
          showArrow: true,
          onTap: () {
            Navigator.pop(sheetContext);
            pickMealAmount(context, _slotOf(post), _planKcal(post)!);
          },
        ),
      // 오늘 기록만 한 글은 그날 안에 AI 답변을 받을 수 있다. 구독하거나 횟수가 생겼을 때 오늘 칼로리를 맞추게 (결정 d1210-1)
      if (post.isToday) ...[
        // 횟수를 다 썼으면 누르기 전에 알리고 버튼을 옅게, PT 무료 회원은 횟수를 세지 않으니 '1회'를 뺀다 (디자인 리뷰 12/17 #3)
        // 다 썼으면 버튼 글자도 안내와 맞추고, 안내와 버튼을 한 묶음으로 붙인다 (디자인 리뷰 12/18 #1)
        if (demo.quotaExhausted) const Muted('이번 달 무료 횟수를 다 써서 지금은 답변을 받을 수 없어요', top: AppSpace.s, bottom: AppSpace.xs),
        AppButton(demo.quotaExhausted ? 'AI 답변 받는 방법 보기' : (demo.ptFree ? 'AI 답변 받기' : 'AI 답변 받기 · 1회'),
            kind: demo.quotaExhausted ? ButtonKind.soft : ButtonKind.primary, onPressed: () {
          Navigator.pop(sheetContext);
          if (demo.quotaExhausted) {
            showQuotaExhausted(context);
            return;
          }
          final i = demo.mealPosts.indexOf(post);
          if (i < 0) return;
          demo.update(() => demo.mealPosts[i] =
              MealPost(post.date, post.note, sampleMealReply, isToday: true, hasPhoto: post.hasPhoto, replied: false));
          Navigator.pushNamed(context, Routes.mealReply, arguments: MealReplyArgs(i, fresh: true));
        }),
      ],
      AppButton('닫기', kind: ButtonKind.soft, onPressed: () => Navigator.pop(sheetContext)),
      // 보려고 연 창이라 닫기를 위에, 되돌릴 수 있는 지우기는 아래 빨간 글씨로 (디자인 리뷰 12/10 #1)
      Center(child: DangerTextButton('지우기', onPressed: () {
        final messenger = ScaffoldMessenger.of(context);
        final index = demo.mealPosts.indexOf(post);
        Navigator.pop(sheetContext);
        if (index < 0) return;
        // 같은 끼니의 다른 오늘 글이 없으면 고른 먹은 양도 함께 지운다. 지난 글은 오늘 값을 건드리지 않는다 (디자인 리뷰 12/17 #1)
        final slot = _slotOf(post);
        String? amount;
        demo.update(() {
          demo.mealPosts.removeAt(index);
          if (post.isToday && !demo.postedToday(slot) && demo.eatenMeals.contains(slot)) {
            amount = demo.eatenAmount(slot);
            demo.eatenMeals.remove(slot);
            demo.eatenAmounts.remove(slot);
          }
        });
        toastOn(messenger, '${post.date} 기록을 지웠어요',
            actionLabel: '되돌리기',
            onAction: () => demo.update(() {
                  demo.mealPosts.insert(index.clamp(0, demo.mealPosts.length), post);
                  // 그사이 양을 다시 골랐으면 새로 고른 값을 둔다
                  if (amount != null && demo.eatenMeals.add(slot)) demo.eatenAmounts[slot] = amount!;
                }));
      })),
    ]),
  );
}

class _MealCard extends StatelessWidget {
  const _MealCard(this.meal, {this.canCheck = false});
  final Meal meal;

  /// 오늘 식단이면 끼니마다 '먹었어요'를 누를 수 있다 (결정 d1101-3)
  final bool canCheck;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(meal.title, style: AppText.bodyStrong)),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Muted('${meal.kcal} kcal', bottom: 0),
            if (demo.usesBudget) Muted(costOf([meal]).text, bottom: 0),
          ]),
        ]),
        for (final f in meal.foods)
          Container(
            margin: const EdgeInsets.only(top: AppSpace.s),
            padding: const EdgeInsets.only(top: AppSpace.s),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
            // 대체 음식은 음식 이름 바로 아래 줄에 (결정 dd1029-alt-food)
            child: SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${f.name} '),
                  TextSpan(text: '${f.grams}g', style: AppText.bodyStrong),
                ])),
                // 장 볼 때 보는 정보라 50대 이상도 읽기 쉽게 본문 크기로 (리뷰 11/06 #5, 사용자 선택 14px)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: WordText('${f.cheaper ? '예산에 맞춰 바꿨어요 · 원래는' : '없으면 →'} ${f.altName} ${f.altGrams}g${_altExtra(meal, f)}', style: AppText.bodySub),
                ),
              ]),
            ),
          ),
        if (canCheck)
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.small),
              // 올린 끼니는 칼로리를 보고 고칠 수 있는 AI 답변 화면을 연다 (리뷰 11/12 #2)
              onTap: () {
                final posted = demo.mealPosts.indexWhere((p) => p.isToday && p.date == '오늘 ${meal.title}');
                if (posted >= 0 && demo.mealPosts[posted].recordOnly) {
                  // 기록만 한 끼니는 AI 답변 화면 대신 사진·메모 보기 창 (리뷰 12/12 #1)
                  _openRecordOnly(context, demo.mealPosts[posted]);
                } else if (posted >= 0) {
                  Navigator.pushNamed(context, Routes.mealReply, arguments: MealReplyArgs(posted));
                } else {
                  pickMealAmount(context, meal.title, meal.kcal);
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  // 올린 끼니는 먹은 것으로 보이고 AI가 계산한 칼로리를 같이 보여 준다 (리뷰 11/11 #4)
                  // 답변을 받는 중이면 다 된 체크 대신 로딩 원 (디자인 리뷰 11/17 #3)
                  if (demo.postedReplying(meal.title))
                    const SizedBox.square(dimension: 22, child: Center(child: InlineSpinner(size: 16)))
                  else
                    CheckCircle(demo.eatenMeals.contains(meal.title) || demo.postedToday(meal.title)),
                  const SizedBox(width: AppSpace.s),
                  // 큰 글씨에서 넘치지 않게 두 줄까지 허용 (디자인 리뷰 11/12 #2)
                  Flexible(
                    child: WordText(_checkLabel(meal.title), textAlign: TextAlign.end),
                  ),
                  // 누르면 화면이 열리는 줄이라 화살표로 알린다
                  if (demo.postedToday(meal.title)) Icon(Icons.chevron_right, size: scaledIcon(context, 20, max: 32), color: AppColors.textSub),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// 식단표 끼니 줄 오른쪽 글
String _checkLabel(String slot) {
  // 받는 중인 끼니를 실패로 보이지 않게 (리뷰 11/17 #1)
  if (demo.postedReplying(slot)) return '올림 · 답변 받는 중';
  // 답변을 못 받은 끼니는 칼로리 없이 알린다 (결정 d1113-2)
  if (demo.postedUnreplied(slot)) return '올림 · 답변 못 받음';
  if (demo.postedRecordOnly(slot)) {
    // 양을 골랐으면 식단표 칼로리로 센 값을 같이 보여 준다 (결정 d1212-1)
    if (!demo.eatenMeals.contains(slot)) return '올림 · 기록만';
    final plan = demo.todayMeals.where((m) => m.title == slot).firstOrNull?.kcal ?? 0;
    final kcal = formatNumber(amountKcal(plan, demo.eatenAmount(slot)));
    return '기록만 · ${demo.eatenAmount(slot)} · 약 $kcal kcal';
  }
  final kcal = demo.postedKcal(slot);
  if (kcal == null) return demo.eatenMeals.contains(slot) ? '먹었어요 · ${demo.eatenAmount(slot)}' : '먹었어요';
  return demo.postedKcalEdited(slot) ? '올림 · ${formatNumber(kcal)} kcal (고친 값)' : '올림 · 약 ${formatNumber(kcal)} kcal';
}

/// 예산을 쓰는데 대체 음식이 더 비싸면 얼마나 더 드는지. 모르고 바꿔 예산을 넘기지 않게 (리뷰 12/23 #3)
String _altExtra(Meal meal, Food f) {
  if (!demo.usesBudget || f.cheaper || (meal.title == snackTitle && !demo.budgetSnack)) return '';
  final now = foodCost(f.name, f.grams), alt = foodCost(f.altName, f.altGrams);
  // 100원 단위로 보여 주므로 50원이 안 되면 같은 값으로 본다
  if (now == null || alt == null || alt - now < 50) return '';
  return ' · 약 ${formatWon(alt - now)} 더 들어요';
}

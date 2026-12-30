import 'package:flutter/material.dart';

import '../config.dart';
import '../data/exercise_models.dart';
import '../data/exercises.dart';
import '../logic/routine.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/exercise_figure.dart';

const _parts = ['전체', '가슴', '등', '하체', '어깨', '삼두', '이두', '코어', '전신'];
const _equipments = ['전체', '바벨', '덤벨', '밴드', '머신', '케이블', '맨몸'];
const _placeLabel = {'gym': '헬스장 전용', 'home': '집에서도 가능'};
const _levelLabel = {1: '초급', 2: '중급', 3: '상급'};

/// 내 조건(장소·장비·층간소음·아픈 부위)에 맞는 종목인지 (기획서 6번 '홈트 조건 필터', 16번 안전 규칙)
/// 장소가 '둘 다'면 헬스장 종목도 고를 수 있다
bool fitsMyCondition(ExerciseInfo e) => exerciseAllowed(e,
    atHome: demo.place == '집', homeGear: demo.homeGear, quiet: demo.noise == '예', painAreas: demo.painAreas);

/// 내 아픈 부위와 겹치는 부위. 선생님은 회원에게 보여 주거나 회원 일지용으로 고르니 본인 통증 경고는 숨긴다
/// (디자인 리뷰 11/10 #5, 12/09 #1: 운동 고르기와 운동 설명이 같이 쓴다)
List<String> myPainFor(ExerciseInfo e) =>
    demo.role == 'trainer' ? const [] : e.avoidFor.where(demo.painAreas.contains).toList();

/// 검색할 때 띄어쓰기를 무시한다: '벤치 프레스'로도 '벤치프레스'를 찾는다 (리뷰 10/27 #4)
String _squash(String s) => s.replaceAll(RegExp(r'\s+'), '');

/// 부위·기구·검색어 거르기. 운동 고르기와 찾아보기가 같이 쓴다 (디자인 리뷰 12/09 #2)
class _ExerciseFilter {
  static const all = '전체';
  String query = '';
  String part = all;
  String equipment = all;

  /// 지울 검색·필터가 없는지
  bool get isEmpty => query.trim().isEmpty && part == all && equipment == all;

  bool matches(ExerciseInfo e) =>
      (part == all || e.part == part) &&
      (equipment == all || e.equipment == equipment) &&
      (_squash(query).isEmpty || _squash(e.name).contains(_squash(query)));

  void clear() {
    query = '';
    part = equipment = all;
  }
}

/// 운동 고르기 탭. 크롬 탭처럼 하나만 골라 그 목록만 본다 (사용자 요청 2026-12-27)
const _fitTab = '내 조건 맞춤', _favoriteTab = '즐겨찾기', _allTab = '전체';

/// S21 운동 추가하기. 고른 종목 이름 목록을 돌려준다.
/// arguments: 한 번에 고를 수 있는 개수 (선생님 일지는 1개)
class ExercisePickerScreen extends StatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  State<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends State<ExercisePickerScreen> {
  final filter = _ExerciseFilter();
  /// 처음에는 내 조건에 맞는 운동 탭 (결정 d1027-fit-default). 선생님은 회원 일지용으로 고르니 전체로 시작
  String tab = demo.role == 'trainer' ? _allTab : _fitTab;
  final List<String> selected = [];

  int get maxPick => (ModalRoute.of(context)?.settings.arguments as int?) ?? AppConfig.maxExercisePick;

  List<ExerciseInfo> get filtered => [
        for (final e in exercises)
          if (filter.matches(e) &&
              switch (tab) {
                _fitTab => fitsMyCondition(e),
                // 찜한 운동은 내 조건과 맞지 않아도 모두 보인다 (결정 dd1104-favorite)
                _favoriteTab => demo.favorites.contains(e.id),
                _ => true,
              })
            e,
      ];

  /// 지금 검색·필터 그대로 '전체' 탭에서 보이는 운동 수
  int get _inAll => exercises.where((e) => filter.matches(e)).length;

  void _toggle(ExerciseInfo e) {
    setState(() {
      if (selected.contains(e.id)) {
        selected.remove(e.id);
      } else if (maxPick == 1) {
        selected
          ..clear()
          ..add(e.id);
      } else if (selected.length >= maxPick) {
        toast(context, '한 번에 $maxPick개까지 고를 수 있어요');
      } else {
        selected.add(e.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = filtered;
    // 고른 운동이 있는데 뒤로 가면 버릴지 먼저 묻는다 (리뷰 10/27 #5)
    return DiscardGuard(
      dirty: selected.isNotEmpty,
      title: '고른 운동 ${selected.length}개를 버릴까요?',
      body: '나가면 고른 운동이 추가되지 않아요.',
      keepLabel: '계속 고르기',
      okLabel: '버리고 나가기',
      child: Scaffold(
      appBar: pageBar(context, '운동 추가하기'),
      body: TabBody(top: AppSpace.s, children: [
        PageTabs(options: const [_fitTab, _favoriteTab, _allTab], value: tab, onChanged: (v) => setState(() => tab = v)),
        if (tab == _fitTab)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Muted('${demo.conditionText}${demo.painAreas.isEmpty ? '' : ' · ${demo.painAreas.join(', ')} 주의'}', bottom: 0),
          ),
        const SizedBox(height: AppSpace.s),
        _ExerciseFilters(filter: filter, onChanged: () => setState(() {})),
        Row(children: [
          Expanded(child: Muted('${selected.length} / $maxPick 선택', bottom: AppSpace.xs)),
          Muted('운동 ${list.length}개', bottom: AppSpace.xs),
        ]),
        if (list.isEmpty)
          _EmptyExercises(tab == _favoriteTab && demo.favorites.isEmpty ? '즐겨찾기한 운동이 없어요. 하트를 눌러 모아 보세요' : '조건에 맞는 운동이 없어요',
              // 다른 탭에는 있으면 고른 부위는 그대로 두고 '전체' 탭으로 가는 길을 먼저 (리뷰 12/12 #1)
              inAll: tab == _allTab ? 0 : _inAll,
              onShowAll: () => setState(() => tab = _allTab),
              // 지울 검색·필터가 없으면 버튼을 숨긴다 (디자인 리뷰 12/28 #5)
              onReset: filter.isEmpty ? null : () => setState(filter.clear)),
        for (final e in list)
          Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s),
          child: Material(
            // 다른 카드처럼 회색 바탕을 깔아 왼쪽·오른쪽 끝선을 맞춘다
            color: selected.contains(e.id) ? AppColors.primarySoft : AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              side: BorderSide(color: selected.contains(e.id) ? AppColors.primary : Colors.transparent, width: 2),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.card),
              onTap: () => _toggle(e),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s),
                child: Row(children: [
                  // 큰 글씨에서는 이름 칸이 좁아지지 않게 그림을 찾아보기·비슷한 운동 줄과 같은 40px로 (디자인 리뷰 12/09 #3)
                  MediaQuery.textScalerOf(context).scale(1) >= 1.3
                      ? ExerciseFigureView(e.id, size: 40, radius: AppRadius.small)
                      : ExerciseFigureView(e.id),
                  const SizedBox(width: AppSpace.m),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      WordText(e.name, style: AppText.bodyStrong),
                      Muted('${e.part} · ${e.equipment}${e.level == 3 ? ' · 상급' : ''}', bottom: 0),
                      // 다른 탭에서도 아픈 부위와 겹치면 표시한다 (리뷰 10/27 #2)
                      if (myPainFor(e).isNotEmpty) PainTag(myPainFor(e)),
                    ]),
                  ),
                  IconButton(
                    tooltip: '운동 방법 보기',
                    icon: const Icon(Icons.info_outline, color: AppColors.textSub),
                    onPressed: () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: e.id),
                  ),
                  IconButton(
                    tooltip: '즐겨찾기',
                    // 하트가 채워지며 톡 튀어 바뀐 것을 알린다. 다시 누르면 돌아와서 알림은 띄우지 않는다
                    icon: PopIn(
                      on: demo.favorites.contains(e.id),
                      child: Icon(demo.favorites.contains(e.id) ? Icons.favorite : Icons.favorite_border,
                          color: demo.favorites.contains(e.id) ? AppColors.primaryDark : AppColors.textSub),
                    ),
                    onPressed: () => setState(() => demo.update(
                        () => demo.favorites.contains(e.id) ? demo.favorites.remove(e.id) : demo.favorites.add(e.id))),
                  ),
                  // 하트와 체크 사이를 띄워 잘못 누르지 않게 (리뷰 12/15 #2)
                  const SizedBox(width: AppSpace.s),
                  // 고른 운동은 색뿐 아니라 체크 표시로도 알린다 (리뷰 10/27 #3)
                  CheckCircle(selected.contains(e.id)),
                  const SizedBox(width: AppSpace.s),
                ]),
              ),
            ),
          ),
          ),
      ]),
      bottomNavigationBar: BottomActionBar(
          child: AppButton(
            selected.isEmpty ? '추가 완료' : '추가 완료 (${selected.length})',
            top: 0,
            onPressed: () {
              if (selected.isEmpty) {
                toast(context, '운동을 하나 이상 골라 주세요');
                return;
              }
              Navigator.pop(context, [for (final id in selected) exerciseById(id)!.name]);
            },
          ),
      ),
    ),
    );
  }
}

/// S22 운동 상세 (방법 3단계 + 주의할 점). arguments: 종목 id 또는 이름
class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final arg = (ModalRoute.of(context)?.settings.arguments as String?) ?? 'squat';
    final e = exerciseById(arg) ?? exerciseByName(arg);
    if (e == null) {
      return AppPage(title: arg, children: const [Muted('선생님이 직접 추가한 운동이라 설명이 없어요.')]);
    }
    final painHit = myPainFor(e);
    Widget related(String label, String? id) {
      if (id == null) return const SizedBox.shrink();
      final r = exerciseById(id)!;
      return LineRow(
        rightBelowOnLargeText: true,
        // 바꿔치기 대신 위에 쌓아서, 뒤로 가면 원래 보던 운동으로 돌아온다 (리뷰 10/27 #7)
        onTap: () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: r.id),
        left: LeadRow(ExerciseFigureView(r.id, size: 40, radius: AppRadius.small), WordText(r.name)),
        right: Muted(label, bottom: 0),
        showArrow: true,
      );
    }

    return AppPage(title: e.name, children: [
      Center(child: ExerciseFigureView(e.id, size: 200, radius: AppRadius.large)),
      // 내 아픈 부위와 겹치면 그림 바로 아래에 크게 경고한다 (리뷰 10/27 #1)
      if (painHit.isNotEmpty) WarningBox(painPhrase(painHit)),
      const SizedBox(height: AppSpace.l),
      Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [
        for (final t in [e.part, e.equipment, _placeLabel[e.place]!, _levelLabel[e.level]!]) InfoTag(t),
        if (e.impact == 'high') const InfoTag('점프·고충격', caution: true),
        if (e.noise == 'loud') const InfoTag('소음 큼', caution: true),
      ]),
      const H2('필요한 기구'),
      Text(e.gear.isEmpty ? '기구 없이 할 수 있어요' : e.gear.join(', ')),
      // 작은 회색 글씨 대신 14px 본문 색으로 (리뷰 10/27 #6)
      if (e.gearOptional.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: WordText('있으면 좋은 것: ${e.gearOptional.join(', ')}', style: AppText.body),
        ),
      const H2('하는 방법'),
      NumberedList(e.howTo),
      AppCard(
        accent: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Muted('주의할 점', bottom: AppSpace.xxs),
          WordText(e.caution),
        ]),
      ),
      if (e.easierId != null || e.harderId != null) ...[
        const H2('비슷한 운동'),
        related('쉬운 동작', e.easierId),
        related('어려운 동작', e.harderId),
      ],
      const Disclaimer(text: '통증이 느껴지면 바로 멈추세요. 이 설명은 의료 조언이 아닙니다.'),
    ]);
  }
}

/// 선생님용 운동 탭: 수업 때 동작 그림과 설명을 찾아 보여 준다 (결정 d1107-4)
class ExerciseBrowseTab extends StatefulWidget {
  const ExerciseBrowseTab({super.key});

  @override
  State<ExerciseBrowseTab> createState() => _ExerciseBrowseTabState();
}

class _ExerciseBrowseTabState extends State<ExerciseBrowseTab> {
  final filter = _ExerciseFilter();

  @override
  Widget build(BuildContext context) {
    final list = [
      for (final e in exercises)
        if (filter.matches(e)) e,
    ];
    return TabBody(children: [
      const H1('운동 찾아보기'),
      _ExerciseFilters(filter: filter, onChanged: () => setState(() {})),
      Muted('운동 ${list.length}개', bottom: AppSpace.xs),
      if (list.isEmpty)
        _EmptyExercises('찾는 운동이 없어요', onReset: () => setState(filter.clear)),
      for (final e in list)
        LineRow(
          showArrow: true,
          onTap: () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: e.id),
          left: LeadRow(ExerciseFigureView(e.id, size: 40, radius: AppRadius.small), TitleNote(e.name, '${e.part} · ${e.equipment}', strong: true)),
        ),
    ]);
  }
}

/// 운동 고르기와 찾아보기가 같이 쓰는 검색 칸과 부위·기구 칩 (디자인 리뷰 11/10 #3)
class _ExerciseFilters extends StatefulWidget {
  const _ExerciseFilters({required this.filter, required this.onChanged});
  final _ExerciseFilter filter;

  /// [filter]의 값을 바꾼 뒤 부른다. 바깥 화면이 목록을 다시 그린다
  final VoidCallback onChanged;

  @override
  State<_ExerciseFilters> createState() => _ExerciseFiltersState();
}

class _ExerciseFiltersState extends State<_ExerciseFilters> {
  late final controller = TextEditingController(text: widget.filter.query);

  /// '검색·필터 지우기'로 바깥에서 검색어를 비우면 칸도 비운다
  @override
  void didUpdateWidget(_ExerciseFilters old) {
    super.didUpdateWidget(old);
    if (widget.filter.query != controller.text) controller.text = widget.filter.query;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _setQuery(String v) {
    widget.filter.query = v;
    widget.onChanged();
  }

  Widget _chips(List<String> options, String value, ValueChanged<String> onChanged) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: AppSpace.s),
        child: Row(children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s),
              child: SelectChip(o, selected: o == value, onSelected: (_) => onChanged(o)),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: '운동 이름 검색',
            // 글씨 크기를 따라 커지되 32px까지 (디자인 리뷰 11/13 #5)
            prefixIcon: Icon(Icons.search, size: scaledIcon(context, 20, max: 32)),
            // 검색어를 한 번에 지운다 (리뷰 11/11 #6)
            suffixIcon: widget.filter.query.isEmpty
                ? null
                : IconButton(tooltip: '검색어 지우기', icon: const Icon(Icons.close), onPressed: () => _setQuery('')),
          ),
          onChanged: _setQuery,
        ),
        const SizedBox(height: AppSpace.m),
        const Muted('부위', bottom: AppSpace.xs),
        _chips(_parts, widget.filter.part, (v) {
          widget.filter.part = v;
          widget.onChanged();
        }),
        const Muted('기구', bottom: AppSpace.xs),
        _chips(_equipments, widget.filter.equipment, (v) {
          widget.filter.equipment = v;
          widget.onChanged();
        }),
      ]);
}

/// 조건에 맞는 운동이 없을 때 (두 화면이 같은 모양)
class _EmptyExercises extends StatelessWidget {
  const _EmptyExercises(this.text, {required this.onReset, this.inAll = 0, this.onShowAll});
  final String text;

  /// '전체' 탭에서 보이는 운동 수. 0이면 안내하지 않는다
  final int inAll;
  final VoidCallback? onShowAll;

  /// 칩을 하나씩 되돌리지 않게 한 번에 지운다 (리뷰 11/11 #6). 지울 것이 없으면 null
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xl),
        child: Column(children: [
          Muted(text, align: TextAlign.center),
          if (inAll > 0 && onShowAll != null) ...[
            Muted("'전체' 탭에는 $inAll개가 있어요", align: TextAlign.center, top: AppSpace.xs),
            AppButton('전체에서 보기', top: AppSpace.s, onPressed: onShowAll),
          ],
          if (onReset != null) AppButton('검색·필터 지우기', kind: ButtonKind.soft, top: AppSpace.s, onPressed: onReset),
        ]),
      );
}

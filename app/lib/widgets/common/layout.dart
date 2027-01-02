/// 공용 부품: 화면 틀과 카드
library;

import 'package:flutter/material.dart';

import '../../routes.dart';
import '../../theme/app_theme.dart';
import '../common.dart';

/// 화면이 아래에서 올라온 창 안에 있는지 알린다 (routes.dart)
class SheetScope extends InheritedWidget {
  const SheetScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SheetScope>() != null;

  @override
  bool updateShouldNotify(SheetScope oldWidget) => false;
}

/// 화면 위 제목 줄. 창 안에서는 뒤로 가기 대신 오른쪽에 닫기를 둔다
AppBar pageBar(BuildContext context, String title) => SheetScope.of(context)
    ? AppBar(
        automaticallyImplyLeading: false,
        title: Text(title),
        actions: const [CloseButton(), SizedBox(width: AppSpace.xs)],
      )
    // 뒤로 가기 바로 옆에 제목이 오게
    : AppBar(title: Text(title), titleSpacing: 0);

/// 탭 밖의 화면 (뒤로가기 있는 화면)
class AppPage extends StatelessWidget {
  const AppPage({super.key, this.title, this.controller, this.bottomBar, required this.children});

  final String? title;

  /// 화면이 스스로 스크롤을 옮겨야 할 때만
  final ScrollController? controller;

  /// 화면 아래에 늘 보이는 버튼 띠(BottomActionBar)
  final Widget? bottomBar;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: title == null ? null : pageBar(context, title!),
      body: TabBody(controller: controller, children: children),
      bottomNavigationBar: bottomBar,
    );
  }
}

/// 스크롤되는 본문
class TabBody extends StatelessWidget {
  const TabBody({super.key, required this.children, this.top = AppSpace.l, this.controller});

  final ScrollController? controller;

  final List<Widget> children;

  /// 위 여백. 목록을 한 화면에 많이 보여야 하는 작업 화면(운동 추가·운동 진행)은 좁게 쓴다
  final double top;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      // 스크롤하면 키보드가 닫힌다 (디자인 리뷰 11/04 #1)
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(AppSpace.page, top, AppSpace.page, AppSpace.pageBottom),
      children: children,
    );
  }
}

/// 화면 아래에 붙는 버튼 띠. 위에 선을 그어 목록이 버튼 뒤에서 잘려 보이지 않게 한다 (디자인 리뷰 10/31 #1)
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s, AppSpace.page, AppSpace.m), child: child),
        ),
      );
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.accent = false, this.showArrow = false, this.padding = const EdgeInsets.all(AppSpace.l)});
  final Widget child;
  final VoidCallback? onTap;
  final bool accent;

  /// 눌리는 카드임을 알리는 오른쪽 화살표. LineRow와 같은 모양 (디자인 리뷰 11/05 #6)
  final bool showArrow;

  /// 안쪽 여백. 접는 줄(FoldTile)만 든 카드처럼 줄에 이미 여백이 있을 때 줄인다
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            decoration: accent
                ? const BoxDecoration(
                    border: Border(
                        left: BorderSide(color: AppColors.primary, width: 4)))
                : null,
            // 왼쪽 띠(4)만큼 덜 띄워, 띠가 없는 카드와 글 시작선을 맞춘다
            padding: accent ? padding.copyWith(left: padding.left - 4) : padding,
            child: showArrow
                ? Row(children: [
                    Expanded(child: child),
                    const SizedBox(width: AppSpace.xs),
                    const RowArrow(),
                  ])
                : child,
          ),
        ),
      ),
    );
  }
}

/// 카드 안에서 한 줄로 접어 두고 누르면 펼치는 칸. 구분선·안쪽 여백 없이 (디자인 리뷰 12/02-2 #5)
class FoldTile extends StatelessWidget {
  const FoldTile({super.key, required this.title, this.subtitle, required this.children});
  final Widget title;
  final Widget? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: title,
          subtitle: subtitle,
          // 한 줄짜리 제목이 필요 이상으로 높지 않게, 누르기에는 충분하게
          minTileHeight: 48,
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          expandedAlignment: Alignment.centerLeft,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );
}

enum HighlightTone { primary, caution }

/// 홈 맨 위에 띄우는 눈에 띄는 카드 (다음 수업, 답을 기다리는 신청). 일반 카드와 구분되게 테두리 2 (디자인 리뷰 11/20 #2)
class HighlightCard extends StatelessWidget {
  const HighlightCard({
    super.key,
    required this.icon,
    this.tone = HighlightTone.primary,
    this.eyebrow,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.action,
  });
  final IconData icon;
  final HighlightTone tone;

  /// 글 아래 버튼. 읽고 치우는 [확인] 등
  final Widget? action;

  /// 제목 위 작은 글 ('다음 수업', '급한 신청 N건'). 없으면 숨긴다
  final String? eyebrow;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final caution = tone == HighlightTone.caution;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Material(
        color: caution ? AppColors.cautionSoft : AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: caution ? AppColors.caution : AppColors.primary, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.s),
                decoration: BoxDecoration(
                  // 주황 카드 바탕 위에서도 상자가 보이게 흰 바탕을 쓴다
                  color: caution ? AppColors.background : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.box),
                ),
                child: Icon(icon, color: caution ? AppColors.caution : AppColors.primaryDark),
              ),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (eyebrow != null) WordText(eyebrow!, style: caution ? AppText.captionCaution : AppText.captionAccent),
                  WordText(title, style: AppText.title),
                  Muted(subtitle, bottom: 0),
                ]),
              ),
              // 누를 곳이 없는 알림 카드에는 화살표를 붙이지 않는다
              if (onTap != null) ...[
                const SizedBox(width: AppSpace.xs),
                const RowArrow(),
              ],
            ]),
            ?action,
            ]),
          ),
        ),
      ),
    );
  }
}

/// 게스트 모드 안내 (탭 화면 위쪽)
class GuestBanner extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const GuestBanner([this.text]);
  final String? text;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      accent: true,
      onTap: () => Navigator.pushNamed(context, Routes.login),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // 모든 탭 맨 위에 나오는 안내라 본문을 덜 밀어내게, 로그인 링크를 제목과 같은 줄에 둔다
        const Row(children: [
          Expanded(child: WordText('로그인 없이 둘러보는 중', style: AppText.bodyStrong)),
          SizedBox(width: AppSpace.s),
          MoreLink('로그인하기'),
        ]),
        if (text case final t?) Muted(t, top: AppSpace.xxs, bottom: 0),
      ]),
    );
  }
}

/// 하는 일이 끝날 때까지 누르지 못하게 하고 흐리게 보인다. 고장 난 것처럼 보이지 않게 (디자인 리뷰 12/30 #6)
class LockedWhile extends StatelessWidget {
  const LockedWhile(this.locked, {super.key, required this.child});
  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(opacity: locked ? .5 : 1, child: IgnorePointer(ignoring: locked, child: child));
}

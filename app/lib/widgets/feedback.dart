import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes.dart';
import '../screens/main_shell.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// 테스트용 임시 피드백 창구 (사용자 요청 2026-12-07). 상사·테스트하는 분이 보고 있는 화면에서 바로 의견을 남긴다.
/// Supabase feedback 표에 보내기만 하고, 읽기는 대시보드에서만. 이름·연락처는 받지 않는다
class FeedbackRouteTracker extends NavigatorObserver {
  String? current;

  void _set(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name != null) current = name;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _set(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _set(previousRoute);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _set(newRoute);
}

final feedbackRoutes = FeedbackRouteTracker();

/// 창에 보여 줄 쉬운 화면 이름. 아래 탭 이름은 탭 줄과 같은 tabLabel을 쓴다 (디자인 리뷰 12/08 #1)
String _screenName() {
  final route = feedbackRoutes.current ?? '';
  if (route == Routes.main) {
    // 선생님은 식단 탭이 없어 홈이 보인다 (main_shell.dart의 visible과 같게)
    final tab = demo.role == 'trainer' && demo.tab == 1 ? 0 : demo.tab;
    final name = tabLabel(tab);
    if (tab == 3 && demo.role == 'trainer') return '$name · ${demo.trainerView}';
    if (tab == 3 && name == 'PT') return '$name · ${demo.ptView}';
    return name;
  }
  return Routes.screenNames[route] ?? (route.isEmpty ? '알 수 없음' : route);
}

/// 폰 화면 위에 붙는 얇은 줄: '테스트 버전 · 의견 남기기'
class FeedbackBar extends StatelessWidget {
  const FeedbackBar({super.key});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('테스트 버전', style: AppText.small.copyWith(color: AppColors.textSub)),
          TextButton.icon(
            onPressed: () {
              final ctx = demoNavigatorKey.currentContext;
              if (ctx != null) showFeedbackSheet(ctx);
            },
            // 큰 글씨에서 글자보다 작아지지 않게 (디자인 리뷰 12/07 #3)
            icon: Icon(Icons.rate_review_outlined, size: scaledIcon(context, 18, max: 28)),
            label: const Text('의견 남기기'),
          ),
        ]),
      );
}

/// 위 줄은 가림막 밖이라 창이 열려 있어도 눌린다. 창이 겹쳐 열리지 않게 (디자인 리뷰 12/08 #3)
bool _sheetOpen = false;

void showFeedbackSheet(BuildContext context) {
  if (_sheetOpen) return;
  _sheetOpen = true;
  final screen = _screenName();
  // 표에는 주소도 같이 남겨 대시보드에서 찾기 쉽게
  final route = feedbackRoutes.current;
  final saved = route == null || route == Routes.main ? screen : '$screen ($route)';
  final controller = TextEditingController();
  showAppSheet<void>(context, builder: (sheet) => _FeedbackForm(controller: controller, screen: screen, saved: saved))
      .whenComplete(() {
    _sheetOpen = false;
    controller.dispose();
  });
}

class _FeedbackForm extends StatefulWidget {
  const _FeedbackForm({required this.controller, required this.screen, required this.saved});
  final TextEditingController controller;
  final String screen;

  /// 표에 저장하는 값: 화면 이름 + 주소
  final String saved;

  @override
  State<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<_FeedbackForm> {
  bool sending = false;
  String? error;

  Future<void> _send() async {
    final text = widget.controller.text.trim();
    if (text.isEmpty) {
      setState(() => error = '의견을 적어 주세요.');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await Supabase.instance.client.from('feedback').insert({'screen': widget.saved, 'role': demo.role, 'message': text});
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      toastOn(messenger, '의견을 보냈어요. 고맙습니다!');
    } catch (_) {
      if (mounted) {
        setState(() {
          sending = false;
          error = '보내지 못했어요. 인터넷 연결을 확인하고 다시 눌러 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SheetTitle('의견 남기기'),
        const SizedBox(height: AppSpace.xsPlus),
        Muted('지금 보고 있는 화면(${widget.screen})과 함께 보내져요. 이름이나 연락처는 적지 않아도 돼요.'),
        TextField(
          controller: widget.controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          decoration: InputDecoration(hintText: '불편한 점, 헷갈린 점, 좋았던 점 무엇이든', errorText: error),
        ),
        AppButton(sending ? '보내는 중…' : '보내기', onPressed: sending ? null : _send),
      ]);
}

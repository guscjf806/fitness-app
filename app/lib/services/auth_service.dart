import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' hide User;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../routes.dart';
import '../screens/onboarding/login.dart';
import '../state/demo_state.dart';
import '../widgets/common.dart';

/// 실제 소셜 로그인(Supabase Auth). 회원 정보 표(profiles)는 약관 검토 뒤에 만들고,
/// 지금은 로그인이 되는지만 확인한다. 이름 같은 개인정보는 로그에 남기지 않는다.
class AuthService {
  /// main()에서 init()을 불렀을 때만 켜진다. 테스트는 꺼진 채로 목업 로그인을 쓴다
  static bool enabled = false;

  /// 로그인 화면에서 버튼을 눌러 나갔는지 (돌아왔을 때 로그인 화면을 지우기 위해)
  static bool _fromLoginScreen = false;

  static Future<void> init() async {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabasePublishableKey);
    if (!kIsWeb) KakaoSdk.init(nativeAppKey: AppConfig.kakaoNativeAppKey);
    enabled = true;
  }

  /// 앱 화면이 뜬 뒤에 듣기 시작한다 (돌아왔을 때 화면을 옮겨야 해서)
  static void listen() {
    if (!enabled) return;
    Supabase.instance.client.auth.onAuthStateChange.listen(
      (data) => onAuthChange(data.event, data.session),
      onError: onAuthError,
    );
  }

  /// 지금 로그인한 실제 계정. 없으면 목업(Apple·데모 바) 또는 비로그인
  static User? _user;
  static bool get signedIn => _user != null;

  /// 지금 로그인한 실제 계정의 id. 동의 여부를 계정별로 기억할 때 쓴다 (결정 d1111-3)
  static String? get userId => _user?.id;

  /// 실제 계정의 닉네임. 화면에만 쓰고 로그에는 남기지 않는다
  static String? get nickname => _user == null ? null : _nickname(_user!);

  @visibleForTesting
  static void resetForTest() {
    _user = null;
    _fromLoginScreen = false;
  }

  @visibleForTesting
  static void onAuthChange(AuthChangeEvent event, Session? session) {
    if (event == AuthChangeEvent.signedOut) {
      _onSignedOut();
      return;
    }
    if (session != null) {
      _user = session.user;
      final entering = event == AuthChangeEvent.signedIn || event == AuthChangeEvent.initialSession;
      if (entering && demo.isGuest) {
        _enter(session.user);
      } else {
        demo.update(() {}); // 홈 인사가 내 닉네임으로 바뀌게
      }
    }
  }

  /// 카카오·구글에서 돌아오다 실패하면 알려 준다. 본인이 취소한 경우는 조용히 둔다 (리뷰 11/05 #2)
  @visibleForTesting
  static void onAuthError(Object error) {
    final context = demoNavigatorKey.currentContext;
    if (context == null) return;
    final text = error.toString().toLowerCase();
    if (text.contains('access_denied') || text.contains('cancel')) return;
    toast(context, '로그인하지 못했어요. 다시 시도해 주세요');
  }

  /// 카카오·구글 로그인 창을 연다. 끝나면 앱으로 돌아와 listen()이 이어받는다
  /// 창을 열었으면 true
  static Future<bool> signIn(OAuthProvider provider) async {
    _fromLoginScreen = true;
    // 아이폰은 인터넷 창 대신 카카오톡·카카오 계정 창, 구글 계정 창으로 바로 로그인한다 (결정 d1105-1).
    // 안드로이드는 카카오 키 해시·구글 안드로이드 클라이언트를 등록한 뒤에 바꾼다
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (provider == OAuthProvider.kakao) {
        await _kakaoNative();
        return true;
      }
      if (provider == OAuthProvider.google) {
        await _googleNative();
        return true;
      }
    }
    return Supabase.instance.client.auth.signInWithOAuth(
      provider,
      // 웹은 지금 주소(예: github.io/fitness-app/)로 돌아온다. 끝의 /fitness-app/을 빼면 다른 페이지로 가 버린다 (사용자 요청 2026-12-10)
      redirectTo: kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : AppConfig.loginRedirect,
      authScreenLaunchMode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
    );
  }

  /// 카카오 SDK로 받은 ID 토큰을 Supabase에 넘긴다. 토큰은 로그에 남기지 않는다
  static Future<void> _kakaoNative() async {
    final token = await isKakaoTalkInstalled()
        ? await UserApi.instance.loginWithKakaoTalk()
        : await UserApi.instance.loginWithKakaoAccount();
    final idToken = token.idToken;
    if (idToken == null) throw StateError('kakao id token missing');
    await Supabase.instance.client.auth.signInWithIdToken(
      provider: OAuthProvider.kakao,
      idToken: idToken,
      accessToken: token.accessToken,
    );
  }

  /// 구글 로그인용 일회 값. 구글 SDK는 앱이 켜진 동안 한 번만 준비할 수 있어 그때 만든다
  static String? _googleNonce;

  /// 구글 SDK로 받은 ID 토큰을 Supabase에 넘긴다. 토큰은 로그에 남기지 않는다
  static Future<void> _googleNative() async {
    final google = GoogleSignIn.instance;
    if (_googleNonce == null) {
      final raw = Supabase.instance.client.auth.generateRawNonce();
      await google.initialize(clientId: AppConfig.googleIosClientId, nonce: sha256.convert(utf8.encode(raw)).toString());
      _googleNonce = raw;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('google id token missing');
    await Supabase.instance.client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken, nonce: _googleNonce);
  }

  /// 본인이 로그인 창을 닫은 경우인지 (그때는 알리지 않는다)
  static bool isCancel(Object error) => error.toString().toLowerCase().contains('cancel');

  /// 직접 로그아웃하면 signOut()이 먼저 _user를 비우므로 여기서는 아무것도 안 한다.
  /// 다른 곳에서 끊겼을 때만 안내하고 로그인 화면으로 보낸다 (리뷰 11/05 #7). 목업 로그인은 _user가 없어 영향 없음
  static void _onSignedOut() {
    if (_user == null) return;
    _user = null;
    final nav = demoNavigatorKey.currentState;
    demo.update(() {
      demo.role = 'guest';
      demo.consented = false;
    });
    if (nav == null) return;
    nav.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    nav.pushNamed(Routes.login);
    toast(nav.context, '로그인이 끊겼어요. 다시 로그인해 주세요');
  }

  /// 동의를 한 번도 마치지 않은 새 계정인지. 이미 쓰던 계정은 동의를 거절해도 지우지 않는다 (리뷰 11/11 #1).
  /// 동의 중에 앱이 꺼졌다 5분 뒤 다시 열어도 새 계정으로 보게, 시각 차이 대신 '이 폰에서 동의를 마쳤는지'로 본다 (리뷰 12/02 #2).
  /// 다만 다른 폰에서 쓰던 계정을 지우지 않게 가입한 지 하루가 넘은 계정은 쓰던 계정으로 둔다.
  /// 서버에 동의 기록 표가 생기면 그 기록으로 바꾼다
  static bool get isNewAccount {
    final u = _user;
    if (u == null || demo.consentedAccounts.contains(u.id) || _consentedOnAccount(u)) return false;
    final created = DateTime.tryParse(u.createdAt);
    if (created == null) return false;
    return DateTime.now().toUtc().difference(created.toUtc()) < const Duration(days: 1);
  }

  /// 동의를 거절하면 서버에 방금 만든 계정을 지우고 로그아웃한다 (결정 d1105-2).
  /// 지우기가 실패해도 로그아웃은 한다
  /// 지우기가 실패하면 false (리뷰 11/11 #3)
  static Future<bool> cancelSignIn() async {
    if (!enabled) return true;
    final deleted = _user != null && isNewAccount ? await _deleteOnServer() : true;
    await signOut();
    return deleted;
  }

  /// 내 정보 > 계정 삭제. 서버 계정을 지운 뒤 로그아웃한다. 목업 로그인이면 지울 서버 계정이 없다 (리뷰 11/11 #5)
  static Future<bool> deleteAccount() async {
    if (!enabled || _user == null) return true;
    final id = _user!.id;
    final deleted = await _deleteOnServer();
    if (deleted) {
      // 이 폰에 남은 계정 기억도 함께 지운다 (리뷰 11/13 #4)
      demo.update(() {
        demo.consentedAccounts.remove(id);
        demo.marketingAccounts.remove(id);
      });
      await signOut();
    }
    return deleted;
  }

  /// 서버의 delete-account 함수를 부른다. 실패했다는 사실만 개발용 로그에 남긴다 (개인정보 없이)
  static Future<bool> _deleteOnServer() async {
    try {
      await Supabase.instance.client.functions.invoke('delete-account');
      return true;
    } catch (_) {
      debugPrint('delete-account failed');
      return false;
    }
  }

  static Future<void> signOut() async {
    if (!enabled) return;
    _user = null;
    await Supabase.instance.client.auth.signOut();
    // 카카오·구글 SDK 쪽 로그인도 끊는다. 실패해도 앱 로그아웃은 이미 끝났다
    if (!kIsWeb) await UserApi.instance.logout().then((_) {}, onError: (_) {});
    if (_googleNonce != null) await GoogleSignIn.instance.signOut().then((_) {}, onError: (_) {});
  }

  /// 계정(서버)에 남긴 동의 기록. 폰을 바꾸거나 다른 브라우저로 로그인해도 같은 계정이면 다시 묻지 않게 (상사 의견 12/11)
  /// 회원 정보 표 없이 로그인 계정에 붙는 메모(user_metadata)에 동의한 날과 선택 동의만 남긴다
  static bool _consentedOnAccount(User u) => u.userMetadata?['consented_at'] != null;

  /// 동의하고 시작하기·선택 동의 바꾸기 때 계정에도 남긴다. 저장했으면(또는 남길 계정이 없으면) true.
  /// 광고 알림 철회처럼 꼭 남아야 하는 값은 실패를 화면에 알린다 (리뷰 12/15 #1)
  static Future<bool> saveConsent({required bool marketing, DateTime? at}) async {
    if (saveConsentOverride case final f?) return f(marketing: marketing, at: at);
    if (!enabled || _user == null) return true;
    try {
      final res = await Supabase.instance.client.auth.updateUser(UserAttributes(data: {
        if (at != null) 'consented_at': at.toUtc().toIso8601String(),
        'marketing_opt_in': marketing,
      }));
      if (res.user != null) _user = res.user;
      return true;
    } catch (_) {
      debugPrint('save consent failed');
      return false;
    }
  }

  /// 시험에서 계정 저장 실패를 흉내 낸다
  @visibleForTesting
  static Future<bool> Function({required bool marketing, DateTime? at})? saveConsentOverride;

  static void _enter(User user) {
    final nav = demoNavigatorKey.currentState;
    if (nav == null) return;
    final wasEntered = demo.entered;
    final fromLogin = _fromLoginScreen;
    _fromLoginScreen = false;
    final provider = {'kakao': '카카오', 'google': '구글', 'apple': 'Apple'}[user.appMetadata['provider']];
    demo.update(() {
      demo.role = 'user';
      demo.entered = true;
      // 이 폰에서 이미 동의한 계정이면 다시 묻지 않는다 (결정 d1111-3).
      // 다른 폰·브라우저에서 동의한 계정도 계정에 남은 기록으로 알아본다 (상사 의견 12/11)
      final meta = user.userMetadata ?? const {};
      if (demo.consentedAccounts.contains(user.id) || _consentedOnAccount(user)) {
        demo.consented = true;
        demo.consentedAt ??= DateTime.tryParse('${meta['consented_at'] ?? ''}')?.toLocal();
        demo.consentedAccounts.add(user.id);
        final marketing = meta['marketing_opt_in'] is bool ? meta['marketing_opt_in'] as bool : demo.marketingAccounts.contains(user.id);
        demo.marketingOptIn = marketing;
        marketing ? demo.marketingAccounts.add(user.id) : demo.marketingAccounts.remove(user.id);
      }
      demo.lastLoginProvider = provider ?? demo.lastLoginProvider;
    });
    final name = _nickname(user);
    if (demo.consented) {
      // 동의 화면이 뜰 때는 알림 띠가 '동의하고 시작하기' 버튼을 가리지 않게, 바로 들어갈 때만 알린다 (상사 의견 12/11)
      toast(nav.context, name == null ? '로그인했어요' : '$name님, 로그인했어요');
      continueAfterLogin(nav.context);
    } else if (fromLogin) {
      nav.pushReplacementNamed(Routes.consent, arguments: wasEntered);
    } else {
      nav.pushNamed(Routes.consent, arguments: wasEntered);
    }
  }

  static String? _nickname(User user) {
    final m = user.userMetadata ?? const {};
    for (final key in ['name', 'full_name', 'preferred_username', 'user_name', 'nickname']) {
      final v = m[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}

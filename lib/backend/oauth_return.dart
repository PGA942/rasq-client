import 'dart:async';

import 'package:flutter/widgets.dart';

import 'oauth_return/channel.dart';

/// Mastodon の連携の戻り (D-593、ORGATE O-026、Codex Security 2026-11-18 #1)。
///
/// ORGATE の着地ページは、同意したブラウザーにだけ一回限りの受領証を渡す:
/// - アプリ: `rasq://oauth?state=…&receipt=…`(Android は intent-filter にこの host を載せる。iOS は scheme ごと届く)。
/// - Web 版: Central の `/app/oauth-return.html#state=…&receipt=…`(web/oauth-return.html)が、同じオリジンの
///   RASQ のタブへ `BroadcastChannel('rasq-oauth')` で渡して閉じる。
///
/// 待っている [BrokeredOAuthFlow] は state で受領証を待ち、届いてから `complete` に `{state, receipt}` を送る。
/// 受領証は画面にもログにも出さない。
const rasqOAuthScheme = 'rasq';
const oauthLinkHost = 'oauth';

/// `rasq://oauth?…` か。
bool isOAuthReturnLink(Uri uri) => uri.scheme == rasqOAuthScheme && uri.host == oauthLinkHost;

/// state → 受領証を待つ口。アプリに 1 つ(リンクはルーターより先に受けるので、Riverpod の外に置く)。
class PendingOAuthReceipts {
  final _waiting = <String, Completer<String>>{};

  /// [state] の受領証を待つ。同じ state で何度呼んでも同じ Future。
  Future<String> waitFor(String state) => (_waiting[state] ??= Completer<String>()).future;

  /// 届いていれば受領証(待つ前でも、届いた後でも)。
  bool hasReceipt(String state) => _waiting[state]?.isCompleted ?? false;

  /// 戻りのリンク(アプリはクエリ、Web は fragment)から受領証を渡す。待っている state でなければ捨てる。
  bool deliverLink(Uri uri) {
    final Map<String, String> q;
    try {
      q = uri.query.isNotEmpty ? uri.queryParameters : _fragment(uri.fragment);
    } on FormatException {
      return false; // 壊れた % の並び / UTF-8
    } on ArgumentError {
      return false;
    }
    return deliver(q['state'] ?? '', q['receipt'] ?? '');
  }

  /// Web の戻りページから届いた `state=…&receipt=…`。
  bool deliverEncoded(String encoded) {
    final q = _fragment(encoded);
    return deliver(q['state'] ?? '', q['receipt'] ?? '');
  }

  bool deliver(String state, String receipt) {
    if (state.isEmpty || receipt.isEmpty) return false;
    final c = _waiting[state];
    if (c == null || c.isCompleted) return false;
    c.complete(receipt);
    return true;
  }

  /// 引き換えが済んだ / やめた state を忘れる。
  void forget(String state) => _waiting.remove(state);

  static Map<String, String> _fragment(String s) {
    try {
      return Uri.splitQueryString(s.startsWith('#') ? s.substring(1) : s);
    } on FormatException {
      return const {};
    } on ArgumentError {
      return const {}; // 壊れた % の並び(Uri.splitQueryString は ArgumentError を投げる)
    }
  }
}

final pendingOAuthReceipts = PendingOAuthReceipts();

/// 起動のときに 1 回: アプリは `rasq://oauth` のリンクを**ルーターより先に**受け(画面を作り直さず、ログイン画面に
/// 戻ったまま受領証だけを渡す)、Web は戻りページからの知らせを聞く。
void installOAuthReturnListener() {
  WidgetsBinding.instance.addObserver(_OAuthLinkObserver());
  listenOAuthReturnChannel(pendingOAuthReceipts.deliverEncoded);
}

class _OAuthLinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    if (!isOAuthReturnLink(routeInformation.uri)) return false;
    pendingOAuthReceipts.deliverLink(routeInformation.uri);
    return true; // ルーターへは渡さない(ログイン画面のまま)。
  }
}

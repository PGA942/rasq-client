import 'package:flutter/foundation.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show fetchHostPermitted;

import '../../l10n/l10n.dart';

/// プラグインに許す内容 (セキュリティ確認 2026-10-09 の [8] / [14]): 選んだ版の**マニフェストそのもの**から読む
/// 権限・接続先・アクセスできるデータ(差し込む面 = 受け取る入力)・目的(権限ごとの用途理由とデータの扱い)。
/// `.rasqpkg` は root と子を全部合わせる(子にだけ足した権限も見落とさない)。
///
/// 利用規約 第4条 2項「利用者が最後に許可した内容よりも … 広がる更新は、自動では有効にしません」の比べる元は、
/// 端末に記録した**最後の承認**(`InstalledPlugin.approvedScope`)。サーバーの `permissionsAdded`(直前の公開版との差分)は
/// 版を飛ばすと空になるので、表示の参考にしか使わない。
@immutable
class PluginScope {
  const PluginScope({this.permissions = const {}, this.hosts = const {}, this.instance = false, this.slots = const {}, this.reasons = const {}, this.dataHandling = '', this.webHosts = const {}, this.webFillHosts = const {}});

  /// マニフェストの `permissions`。
  final Set<String> permissions;

  /// `network.hosts`(`*` / `*.example.com` を含む)。
  final Set<String> hosts;

  /// `network.instance`(ログイン先のインスタンスへ繋ぐ)。
  final bool instance;

  /// `web.hosts`(Web カラムで開いてよいドメイン、契約 v0.27、D-636)。増えたら確かめ直す。
  final Set<String> webHosts;

  /// `web.fill`(入力欄に書き込んでよいドメイン、契約 v0.28、D-642)。増えたら確かめ直す。
  final Set<String> webFillHosts;

  /// 差し込む面(`slots`)= プラグインに渡る入力(投稿 / 画像 / 本文 …)。
  final Set<String> slots;

  /// 権限 → 用途理由(配布物の目次 `root.safety.permissions`)。
  final Map<String, String> reasons;

  /// データの扱い(`root.safety.dataHandling`)。
  final String dataHandling;

  bool get isEmpty => permissions.isEmpty && hosts.isEmpty && !instance && slots.isEmpty && reasons.isEmpty && dataHandling.isEmpty && webHosts.isEmpty && webFillHosts.isEmpty;

  /// マニフェスト(1 つ以上)と、目次の安全性ブロックから。
  factory PluginScope.of(Iterable<Map<String, Object?>> manifests, {Object? safety}) {
    final permissions = <String>{}, hosts = <String>{}, slots = <String>{}, webHosts = <String>{}, webFillHosts = <String>{};
    var instance = false;
    for (final m in manifests) {
      permissions.addAll(_strings(m['permissions']));
      slots.addAll(_strings(m['slots']));
      if (m['network'] case final Map n) {
        hosts.addAll(_strings(n['hosts']));
        if (n['instance'] == true) instance = true;
      }
      if (m['web'] case final Map w) {
        webHosts.addAll(_strings(w['hosts']));
        webFillHosts.addAll(_strings(w['fill']));
      }
    }
    final s = safety is Map ? safety : const {};
    return PluginScope(
      permissions: permissions,
      hosts: hosts,
      instance: instance,
      slots: slots,
      webHosts: webHosts,
      webFillHosts: webFillHosts,
      reasons: {
        for (final p in s['permissions'] as List? ?? const [])
          if (p is Map && p['permission'] is String && p['reason'] is String && (p['reason'] as String).trim().isNotEmpty) p['permission'] as String: (p['reason'] as String).trim(),
      },
      dataHandling: s['dataHandling'] is String ? (s['dataHandling'] as String).trim() : '',
    );
  }

  /// [approved](最後に許可した内容)より広がるところ。空 = 広がらない。[approved] が null(記録が無い)は何も許していない扱い。
  List<String> wideningOver(PluginScope? approved) {
    final a = approved ?? const PluginScope();
    return [
      for (final p in permissions.difference(a.permissions)) appL10n.storeScopePermission(p),
      for (final h in hosts) if (!_hostCovered(h, a.hosts)) appL10n.storeScopeHost(h),
      if (instance && !a.instance) appL10n.storeScopeInstance,
      for (final s in slots.difference(a.slots)) appL10n.storeScopeSlot(s),
      for (final h in webHosts) if (!_hostCovered(h, a.webHosts)) appL10n.storeScopeWebHost(h),
      for (final h in webFillHosts) if (!_hostCovered(h, a.webFillHosts)) appL10n.storeScopeWebFillHost(h),
      // 目的: 許していた権限の用途理由が変わったら(広がったかは文からは決められないので、変わったら確かめ直す)。
      for (final e in reasons.entries)
        if (a.permissions.contains(e.key) && a.reasons[e.key] != e.value) appL10n.storeScopeReason(e.key, e.value),
      if (dataHandling.isNotEmpty && dataHandling != a.dataHandling) appL10n.storeScopeDataHandling(dataHandling.length > 80 ? '${dataHandling.substring(0, 80)}…' : dataHandling),
    ];
  }

  /// 中身が同じか(確認シートで見せた内容と、入れるときに配布物から読み直した内容を突き合わせる、セキュリティ確認 2026-10-21 の #8)。
  bool sameAs(PluginScope other) =>
      setEquals(permissions, other.permissions) &&
      setEquals(hosts, other.hosts) &&
      instance == other.instance &&
      setEquals(slots, other.slots) &&
      setEquals(webHosts, other.webHosts) &&
      setEquals(webFillHosts, other.webFillHosts) &&
      mapEquals(reasons, other.reasons) &&
      dataHandling == other.dataHandling;

  Map<String, Object?> toJson() => {
        'permissions': [...permissions]..sort(),
        'hosts': [...hosts]..sort(),
        if (instance) 'instance': true,
        'slots': [...slots]..sort(),
        if (webHosts.isNotEmpty) 'webHosts': [...webHosts]..sort(),
        if (webFillHosts.isNotEmpty) 'webFillHosts': [...webFillHosts]..sort(),
        if (reasons.isNotEmpty) 'reasons': reasons,
        if (dataHandling.isNotEmpty) 'dataHandling': dataHandling,
      };

  factory PluginScope.fromJson(Map<String, Object?> j) => PluginScope(
        permissions: _strings(j['permissions']).toSet(),
        hosts: _strings(j['hosts']).toSet(),
        instance: j['instance'] == true,
        slots: _strings(j['slots']).toSet(),
        webHosts: _strings(j['webHosts']).toSet(),
        webFillHosts: _strings(j['webFillHosts']).toSet(),
        reasons: {for (final e in ((j['reasons'] as Map?) ?? const {}).entries) if (e.value is String) '${e.key}': e.value as String},
        dataHandling: j['dataHandling'] as String? ?? '',
      );
}

/// wasm が `plugin.manifest` で名乗る内容 [self] のうち、確かめた外の範囲を超えるところ(セキュリティ確認 2026-10-21 の #7)。空 = 収まる。
/// 同意・自動のアップデートの判定は配布物のマニフェストで行うので、実行時の権限・接続先・使う場所も、その範囲を超えてはいけない
/// (id が同じでも、範囲が同じとは限らない)。
/// - [packaged] = 署名を確かめた `.rasqpkg` の中の、そのプラグインのマニフェスト。権限・接続先・使う場所を全部比べる。
/// - [approved] = インストール時に配布物から読んで記録した、その版の内容(`InstalledVersion.scope`)。生の wasm(中にマニフェストが
///   無い)はストアの構成のマニフェストから読んだもので、使う場所を持たない(同梱のカタログ)ときは使う場所を比べない。
List<String> selfReportExcess(Map<String, Object?> self, {Map<String, Object?>? packaged, PluginScope? approved}) {
  final s = PluginScope.of([self]);
  return {
    if (packaged != null) ...s.wideningOver(PluginScope.of([packaged])),
    if (approved != null)
      ...(packaged == null && approved.slots.isEmpty ? PluginScope(permissions: s.permissions, hosts: s.hosts, instance: s.instance, webHosts: s.webHosts, webFillHosts: s.webFillHosts) : s).wideningOver(approved),
  }.toList();
}

/// [host] が許していた接続先 [approved] に収まるか(`*` = どこでも、`*.example.com` = そのサブドメイン)。
/// 判定は net.fetch と同じ fetchHostPermitted に寄せる。`*.a.example.com` は先頭のラベルが `*` のサブドメインとして
/// 渡せば、`*.example.com` / `*` にだけ収まり、`a.example.com` のような 1 つのホストには収まらない。
bool _hostCovered(String host, Set<String> approved) => fetchHostPermitted(host, approved);

List<String> _strings(Object? v) => [for (final s in v is List ? v : const []) if (s is String) s];

/// 利用者がこの場で内容を確かめて許した(インストールの確認シート / 版を切り替える前の確認)。
/// これを渡したインストール / 版の切り替えは、その版の内容を最後の承認(`InstalledPlugin.approvedScope`)として記録する。
/// 渡さない(自動のアップデート)ときは、最後の承認に収まる版だけを有効にする。
///
/// [version] / [sha512] = 確認シートで見た版(`manifest.version`)と配布物のダイジェスト(セキュリティ確認 2026-10-09 の [14])。
/// あれば、インストールはその版を取り直し、構成の版と配布物の SHA-512 が同じときだけ入れる
/// (シートを開いている間にストアの最新版が変わっても、確かめていない版は入れない)。
///
/// [scope] = 確認シートで見せた許す内容(配布物から読んだ root と子の全部、セキュリティ確認 2026-10-21 の #8)。
/// あれば、インストールは配布物から読み直した内容がこれと同じときだけ入れる(見せた内容 = 記録する最後の承認)。
@immutable
class PluginConsent {
  const PluginConsent({this.version, this.sha512, this.scope});
  final String? version;
  final String? sha512;
  final PluginScope? scope;
}

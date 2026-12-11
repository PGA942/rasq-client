import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../theme/icon_theme/icon_theme_editor_screen.dart' show openIconThemeEditor;
import 'header_hint/header_hint_reader.dart';
import 'header_hint/header_hint_target.dart';
import 'avatar_frame_picker.dart';
import 'profile_image_flow.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeFetcherProvider;
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../users/user_providers.dart';

/// プロフィールの更新 (ワイヤーフレーム): ＜ プロフィールの更新 決定 / アカウント行 /
/// バナー(📷) / アイコン(📷)+名前+誕生日+登録 / 自己紹介 / 場所 / リンク(キャプション+URL, ＋/✕).
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});
  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _location = TextEditingController();
  final _birthday = TextEditingController();
  final List<(TextEditingController, TextEditingController)> _links = [];
  ({Uint8List bytes, String name, String? mime})? _avatar;
  ({Uint8List bytes, String name, String? mime})? _banner;

  /// 選んだヘッダー(手がかりを書く前)。[_banner] はこれに手がかりを書いたもの(書かないときは同じもの)(D-591)。
  ({Uint8List bytes, String name, String? mime})? _bannerRaw;

  /// ヘッダーに RASQ アカウントの手がかりを入れるか (D-591)。書けるとき([headerHintTargetProvider])だけ効く。
  bool _hintOn = true;
  bool _hintBusy = false;
  UserProfile? _loaded;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _bio, _location, _birthday]) {
      c.dispose();
    }
    for (final l in _links) {
      l.$1.dispose();
      l.$2.dispose();
    }
    super.dispose();
  }

  void _fill(UserProfile p) {
    if (_loaded != null) return;
    _loaded = p;
    _name.text = p.summary.displayName;
    _bio.text = p.description ?? '';
    _location.text = p.location ?? '';
    _birthday.text = p.birthday ?? '';
    for (final f in p.fields) {
      _links.add((TextEditingController(text: f.name), TextEditingController(text: f.value)));
    }
    if (_links.isEmpty) _links.add((TextEditingController(), TextEditingController()));
  }

  /// アイコン / ヘッダーの変更 (D-587): 画像を選ぶ → 全画面の加工画面 → 決めたものを使う(どちらかでやめたら何も変えない)。
  Future<void> _change(bool banner) async {
    final x = await pickAndEditProfileImage(ref, context, cropAspectRatio: banner ? _headerAspect() : profileAvatarAspect);
    if (x == null || !mounted) return;
    if (!banner) return setState(() => _avatar = x);
    setState(() => _banner = _bannerRaw = x);
    await _applyHint();
  }

  /// このアカウントのサービスのヘッダーの比率 (D-598): SNS プラグインのマニフェスト → アプリの中の表。
  double _headerAspect() {
    final s = ref.read(currentAccountSessionProvider);
    final manifest = s == null ? null : ref.read(pluginRegistryProvider).plugin(s.pluginId)?.manifest;
    return profileHeaderAspectOf(s?.account.kind ?? ref.read(currentUserProvider).account.kind, manifest: manifest);
  }

  /// 手がかり(D-591)は 3:1 に切ったヘッダーに書くので、ほかの比率のサービスでは書かない (D-598、§5 Q4)。
  bool get _hintFits => _headerAspect() == profileHeaderHintAspect;

  /// 選んだヘッダーに手がかりを書く / 書かない (D-591)。書けないとき(対象でない / 読めない画像)は、選んだまま。
  Future<void> _applyHint() async {
    final raw = _bannerRaw;
    if (raw == null) return;
    final account = ref.read(currentUserProvider).account.key;
    final handle = _hintOn && _hintFits ? await ref.read(headerHintTargetProvider(account).future) : null;
    if (handle == null) {
      if (mounted) setState(() => _banner = raw);
      return;
    }
    setState(() => _hintBusy = true);
    final out = await compute(headerHintWriteImage, HeaderHintWriteJob(source: raw.bytes, handle: handle, accountKey: account));
    if (!mounted || _bannerRaw != raw) return;
    setState(() {
      _hintBusy = false;
      _banner = out == null ? raw : (bytes: out, name: 'header.jpg', mime: 'image/jpeg');
      if (out == null) _error = appL10n.headerHintWriteFailed;
    });
  }

  /// いまのヘッダーを取り直して、手がかりを入れる([erase] = 消す)(D-591)。保存するまで上げない。
  Future<void> _rewriteCurrent(Uri current, {bool erase = false}) async {
    setState(() => _hintBusy = true);
    final bytes = await ref.read(iconThemeFetcherProvider)(current).catchError((Object _) => null);
    if (!mounted) return;
    if (bytes == null) {
      return setState(() {
        _hintBusy = false;
        _error = appL10n.headerHintWriteFailed;
      });
    }
    if (!erase) {
      setState(() => _bannerRaw = (bytes: bytes, name: 'header', mime: null));
      return _applyHint();
    }
    final out = await compute(headerHintEraseImage, bytes);
    if (!mounted) return;
    setState(() {
      _hintBusy = false;
      _hintOn = false;
      if (out == null) {
        _error = appL10n.headerHintWriteFailed;
      } else {
        _banner = _bannerRaw = (bytes: out, name: 'header.jpg', mime: 'image/jpeg');
      }
    });
  }

  /// アイコンにテーマを埋め込む (D-581)。選んである画像(無ければいまのアイコン)から。ヘッダーのボタンからも同じ。
  Future<void> _embedTheme(Uri? current) async {
    var initial = _avatar?.bytes;
    if (initial == null && current != null) initial = await ref.read(iconThemeFetcherProvider)(current);
    if (!mounted) return;
    final png = await openIconThemeEditor(context, initial: initial);
    if (png == null || !mounted) return;
    setState(() => _avatar = (bytes: png, name: 'icon_theme.png', mime: 'image/png'));
  }

  /// ヘッダーの RASQ アカウントの手がかり (D-591)。書けるとき: 入れるかのスイッチ(と、ヘッダーを替えないときの「いまの
  /// ヘッダーに入れる」)。書けないとき: いまのヘッダーに自分の手がかりが入っていれば「消す」だけ。どちらでもなければ出さない。
  Widget _headerHintSection(UserProfile p, String account) {
    final l10n = context.l10n;
    final target = _hintFits ? ref.watch(headerHintTargetProvider(account)).value : null;
    final current = p.bannerUrl;
    final present = current == null ? null : ref.watch(headerHintProvider(current.toString())).value;
    final mine = present != null && present.writtenFor(account) ? present : null;
    final busy = _hintBusy || _busy;
    if (target == null && mine == null) return const SizedBox.shrink();
    return _Labeled(
      l10n.headerHintLabel,
      Column(key: const ValueKey('profileEdit.headerHint'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (target != null)
          RasqSwitchListTile(
            key: const ValueKey('profileEdit.headerHint.switch'),
            title: l10n.headerHintSwitchTitle,
            subtitle: l10n.headerHintSwitchSubtitle(target),
            detail: l10n.headerHintSwitchDetail,
            value: _hintOn,
            onChanged: busy
                ? null
                : (v) {
                    setState(() => _hintOn = v);
                    _applyHint();
                  },
          ),
        if (mine != null && _bannerRaw == null) Text(l10n.headerHintPresent(mine.handle), style: RasqTypography.bodySmall),
        Wrap(spacing: RasqSpacing.sm, children: [
          if (target != null && _hintOn && _bannerRaw == null && current != null && mine?.handle != target.toLowerCase())
            TextButton.icon(
              key: const ValueKey('profileEdit.headerHint.apply'),
              onPressed: busy ? null : () => _rewriteCurrent(current),
              icon: const Icon(Icons.auto_fix_high_outlined, size: 16),
              label: Text(l10n.headerHintApplyCurrent),
            ),
          if (mine != null && _bannerRaw == null)
            TextButton.icon(
              key: const ValueKey('profileEdit.headerHint.erase'),
              onPressed: busy ? null : () => _rewriteCurrent(current!, erase: true),
              icon: const Icon(Icons.layers_clear_outlined, size: 16),
              label: Text(l10n.headerHintErase),
            ),
          if (_hintBusy) const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))),
        ]),
      ]),
    );
  }

  bool? _catOverride;
  List<AvatarDecoration>? _framesOverride;
  var _catBusy = false;

  /// Cat のスイッチ(すぐサーバーへ。アカウントの設定の `isCat` と同じ)と、アイコンフレームの欄。
  List<Widget> _misskeyAvatarSections(UserProfile p) {
    final l10n = context.l10n;
    final s = ref.watch(currentSnsSessionProvider);
    final cat = _catOverride ?? p.summary.isCat;
    final frames = _framesOverride ?? p.summary.avatarDecorations;
    return [
      _Labeled(
        l10n.catModeLabel,
        RasqSwitchListTile(
          key: const ValueKey('profileEdit.cat'),
          title: l10n.catModeSwitchTitle,
          subtitle: l10n.catModeSwitchSubtitle,
          value: cat,
          onChanged: s == null || _catBusy || _busy
              ? null
              : (v) async {
                  setState(() {
                    _catBusy = true;
                    _catOverride = v;
                  });
                  try {
                    await s.settingsWrite('account', 'isCat', v);
                  } catch (e) {
                    if (mounted) setState(() => _catOverride = !v);
                    if (mounted) setState(() => _error = appL10n.profileEditErrorFailed('$e'));
                  } finally {
                    if (mounted) setState(() => _catBusy = false);
                  }
                },
        ),
      ),
      _Labeled(
        l10n.avatarFrameLabel,
        Row(children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: RasqAvatar(key: const ValueKey('profileEdit.frame.preview'), imageUrl: p.summary.avatarUrl, size: 40, fallbackLabel: p.summary.displayName, catEars: cat, decorations: frames),
          ),
          const SizedBox(width: RasqSpacing.sm),
          Expanded(child: Text(frames.isEmpty ? l10n.avatarFrameNone : l10n.avatarFrameSome(frames.length), style: RasqTypography.bodySmall)),
          TextButton(
            key: const ValueKey('profileEdit.frame.change'),
            onPressed: s == null || _busy
                ? null
                : () async {
                    try {
                      final me = UserSummary(id: p.summary.id, account: p.summary.account, displayName: p.summary.displayName, avatarUrl: p.summary.avatarUrl, isCat: cat, avatarDecorations: frames);
                      final next = await showAvatarFramePicker(ref, me: me, session: s);
                      if (next != null && mounted) setState(() => _framesOverride = next);
                    } catch (e) {
                      if (mounted) setState(() => _error = appL10n.profileEditErrorFailed('$e'));
                    }
                  },
            child: Text(l10n.avatarFrameChange),
          ),
        ]),
      ),
    ];
  }

  Future<void> _save() async {
    final s = ref.read(currentSnsSessionProvider);
    if (s == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? avatarId, bannerId;
      if (_avatar != null) avatarId = (await s.uploadMedia(_avatar!.bytes, _avatar!.name, mimeType: _avatar!.mime)).id;
      if (_banner != null) bannerId = (await s.uploadMedia(_banner!.bytes, _banner!.name, mimeType: _banner!.mime)).id;
      await s.updateProfile(ProfileUpdate(
        displayName: _name.text.trim(),
        description: _bio.text,
        location: _location.text.trim(),
        birthday: _birthday.text.trim(),
        fields: [for (final l in _links) if (l.$1.text.trim().isNotEmpty || l.$2.text.trim().isNotEmpty) (name: l.$1.text.trim(), value: l.$2.text.trim())],
        avatarMediaId: avatarId,
        bannerMediaId: bannerId,
      ));
      final me = ref.read(currentUserProvider);
      ref.invalidate(userProfileProvider((id: me.id, account: null)));
      if (mounted) context.pop();
    } on SnsApiException catch (e) {
      setState(() => _error = '${e.code.display}${e.code.message == null ? '' : '\n${e.code.message}'}');
    } catch (e) {
      setState(() => _error = appL10n.profileEditErrorFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final profile = ref.watch(userProfileProvider((id: me.id, account: null)));
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final l10n = context.l10n;
    // Bluesky のプロフィールには誕生日・場所・リンクの欄が無い(書いても保存されない)ので出さない。
    final plain = me.account.kind == SnsKind.bluesky;
    profile.whenData(_fill);
    return Scaffold(
      appBar: RasqPageHeader(
        title: l10n.profileEditTitle,
        actions: [TextButton(onPressed: _busy || _hintBusy || _loaded == null ? null : _save, child: Text(l10n.profileEditSave))],
      ),
      body: profile.when(
        loading: () => const RasqLoading(),
        error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: () => ref.invalidate(userProfileProvider((id: me.id, account: null))), retryLabel: l10n.profileEditReload),
        data: (p) => ListView(padding: const EdgeInsets.only(bottom: 48), children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
            child: Row(children: [Text('@${me.handle}', style: RasqTypography.bodySmall), const SizedBox(width: 4), RasqSnsPill(account: me.account)]),
          ),
          // D-587: ヘッダーは押すと画像を選んで全画面の加工画面へ。アイコンは大きく右上(ヘッダーにかかる)、左に「アイコンの変更」
          // 「アイコンにテーマを埋め込む」。名前・誕生日の欄はその下の段。
          ProfileEditBanner(
            keyPrefix: 'profileEdit',
            image: _banner != null
                  ? Image.memory(_banner!.bytes, fit: BoxFit.cover)
                  : (p.bannerUrl == null ? ColoredBox(color: scheme.surfaceContainerHighest) : Image.network(webHtmlElementStrategy: rasqWebImageStrategy, p.bannerUrl.toString(), fit: BoxFit.cover)),
            onChange: () => _change(true),
            buttons: [
              _PickButton(key: const ValueKey('profileEdit.banner.theme'), icon: Icons.palette_outlined, tooltip: l10n.iconThemeEmbedTooltip, onTap: () => _embedTheme(p.summary.avatarUrl)),
            ],
          ),
          ProfileEditAvatarRow(
            keyPrefix: 'profileEdit',
            avatar: _avatar != null
                ? ClipOval(child: Image.memory(_avatar!.bytes, width: ProfileEditAvatarRow.avatarSize, height: ProfileEditAvatarRow.avatarSize, fit: BoxFit.cover))
                : RasqUserAvatar(user: p.summary, size: ProfileEditAvatarRow.avatarSize),
            onChange: () => _change(false),
            onEmbedTheme: () => _embedTheme(p.summary.avatarUrl),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RasqInput(controller: _name, hintText: l10n.profileEditNameHint, suffix: IconButton(icon: const Icon(Icons.cancel, size: 18), onPressed: () => _name.clear())),
                  Row(children: [
                    if (plain)
                      const Spacer()
                    else ...[
                      const Icon(Icons.cake_outlined, size: 16),
                      const SizedBox(width: 4),
                      Expanded(child: RasqInput(key: const ValueKey('profileEdit.birthday'), controller: _birthday, hintText: l10n.profileEditBirthdayHintSns, keyboardType: TextInputType.datetime)),
                      const SizedBox(width: 12),
                    ],
                    RasqSkinIcon(Icons.calendar_today_outlined, size: 16),
                    const SizedBox(width: 4),
                    Text(p.createdAt == null ? '' : RasqDateFormat.yearMonth(p.createdAt!), style: RasqTypography.bodySmall),
                  ]),
                ]),
          ),
          _headerHintSection(p, me.account.key),
          // Misskey の Cat (D-891) とアイコンフレーム (D-892)。
          if (me.account.kind == SnsKind.misskey) ..._misskeyAvatarSections(p),
          _Labeled(l10n.profileEditBioLabel, RasqInput(controller: _bio, maxLines: 5, hintText: l10n.profileEditBioLabel)),
          if (!plain) _Labeled(l10n.profileEditLocationLabel, RasqInput(key: const ValueKey('profileEdit.location'), controller: _location, hintText: l10n.profileEditLocationLabel)),
          if (!plain) _Labeled(
            l10n.profileEditLinksLabel,
            Column(children: [
              for (var i = 0; i < _links.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(border: Border.all(color: scheme.onSurface), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
                  child: Row(children: [
                    IconButton(icon: const Icon(Icons.cancel), onPressed: () => setState(() => _links.removeAt(i)), tooltip: l10n.profileEditLinkRemove),
                    Expanded(child: Column(children: [
                      TextField(controller: _links[i].$1, decoration: InputDecoration(hintText: l10n.profileEditLinkCaptionHint, border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true)),
                      const SizedBox(height: 6),
                      TextField(controller: _links[i].$2, decoration: InputDecoration(hintText: 'URL', border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true), keyboardType: TextInputType.url),
                    ])),
                    IconButton(icon: const Icon(Icons.add), onPressed: _links.length >= 4 ? null : () => setState(() => _links.add((TextEditingController(), TextEditingController()))), tooltip: l10n.profileEditLinkAdd),
                  ]),
                ),
            ]),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(_error!, style: RasqTypography.bodySmall.copyWith(color: tokens.danger))),
          if (_busy) const RasqLoading(),
        ]),
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.child);
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 64, child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(label, style: RasqTypography.bodySmall.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)))),
          Expanded(child: child),
        ]),
      );
}

class _PickButton extends StatelessWidget {
  const _PickButton({super.key, required this.onTap, this.icon = Icons.add_photo_alternate_outlined, this.tooltip});
  final VoidCallback onTap;
  final IconData icon;
  final String? tooltip;
  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        shape: const CircleBorder(),
        child: IconButton(icon: Icon(icon, size: 18), onPressed: onTap, tooltip: tooltip ?? context.l10n.profileEditPickImage, constraints: const BoxConstraints(minWidth: 36, minHeight: 36)),
      );
}

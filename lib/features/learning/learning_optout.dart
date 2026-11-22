import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/orgate_client.dart';
import '../../backend/rasq_account.dart';
import '../../session/session_providers.dart';
import '../settings/settings_dsl.dart';
import 'contribution.dart' show ContributionAuthor, LearnabilityPrescreen, contributionArea;

/// 学習の項目ごとの拒否 (D-656 / Central S-145、ユーザー指定 2026-11-22)。SNS のプロフィールに書かなくても断れる。
///
/// 初期値は 保存したもの(RASQ のサーバー・この端末)→ SNS の設定と記載 → どれも無ければ ON。
/// **ON は同意ではない**: 送るには今までどおり学習への提供の同意・年齢・受付が要る(contribution.dart)。
enum LearningItem {
  relational('relational'),
  cloudRelational('cloudRelational'),
  rai('rai');

  const LearningItem(this.id);

  /// 端末の KV([contributionArea])と Central の項目の名前。
  final String id;
}

/// SNS の側から読めたこと。
enum SnsLearningSignal {
  /// 断る設定も記載も無い。
  none,

  /// 断る設定か記載がある。
  refuses,

  /// 読めなかった(断っているかもしれないので OFF から始める)。
  unknown,
}

/// 値の出どころ。
enum LearningChoiceOrigin { saved, sns, unknown, fallback }

@immutable
class LearningChoice {
  const LearningChoice(this.allow, this.origin);
  final bool allow;
  final LearningChoiceOrigin origin;
}

/// 保存したもの → SNS → ON。**拒否はどちらに保存したものでも勝つ**(端末だけに残った拒否を、サーバーの値で戻さない)。
LearningChoice resolveLearningChoice({bool? server, bool? device, required SnsLearningSignal sns}) {
  if (server == false || device == false) return const LearningChoice(false, LearningChoiceOrigin.saved);
  if (server == true || device == true) return const LearningChoice(true, LearningChoiceOrigin.saved);
  return switch (sns) {
    SnsLearningSignal.refuses => const LearningChoice(false, LearningChoiceOrigin.sns),
    SnsLearningSignal.unknown => const LearningChoice(false, LearningChoiceOrigin.unknown),
    SnsLearningSignal.none => const LearningChoice(true, LearningChoiceOrigin.fallback),
  };
}

/// SNS の設定(Misskey の「AI による学習を拒否」「クローラーを拒否」)と、自己紹介・項目の記載(D-363 の規則)。
bool snsRefusesLearning({Map<String, Object?> settings = const {}, String bio = '', List<String> fields = const []}) =>
    settings['preventAiLearning'] == true ||
    settings['noCrawle'] == true ||
    LearnabilityPrescreen.rule(ContributionAuthor(host: '', id: '', bio: bio, fields: fields)) != null;

/// つないでいる SNS アカウントのどれかが断っているか。
final snsLearningSignalProvider = FutureProvider<SnsLearningSignal>((ref) async {
  final accounts = (await ref.watch(sessionsProvider.future)).sessions;
  var unknown = false;
  for (final a in accounts) {
    final session = ref.read(sessionForAccountProvider(a.account.key));
    if (session == null) {
      unknown = true;
      continue;
    }
    var settings = const <String, Object?>{};
    try {
      settings = await session.settingsRead('account').timeout(const Duration(seconds: 8));
    } on UnsupportedError {
      // 設定を持たない SNS は、記載だけで決める。
    } catch (e) {
      debugPrint('learning signal: settings: $e');
      unknown = true;
    }
    if (snsRefusesLearning(settings: settings)) return SnsLearningSignal.refuses;
    try {
      final me = await session.me().timeout(const Duration(seconds: 8));
      if (snsRefusesLearning(bio: me.bio ?? '')) return SnsLearningSignal.refuses;
      final p = await session.user(me.id).timeout(const Duration(seconds: 8));
      final fields = [for (final f in p.fields) '${f.name}: ${f.value}'];
      if (snsRefusesLearning(bio: p.description ?? '', fields: fields)) return SnsLearningSignal.refuses;
    } on UnsupportedError {
      // プロフィールを読めない SNS。
    } catch (e) {
      debugPrint('learning signal: profile: $e');
      unknown = true;
    }
  }
  return unknown ? SnsLearningSignal.unknown : SnsLearningSignal.none;
});

/// Central に保存した値。
@immutable
class SavedLearningPreferences {
  const SavedLearningPreferences({this.items = const {}, this.failed = false});
  final Map<String, bool> items;

  /// 読めなかった(端末に保存した値も無ければ OFF から始める)。
  final bool failed;
}

Map<String, bool> _itemsOf(Object? raw) => {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value is bool) '${e.key}': e.value as bool,
    };

class SavedLearningPreferencesNotifier extends AsyncNotifier<SavedLearningPreferences> {
  @override
  Future<SavedLearningPreferences> build() async {
    final client = ref.watch(centralClientProvider);
    final account = await ref.watch(orgateAccountProvider.future);
    if (client == null || account == null) return const SavedLearningPreferences();
    try {
      return SavedLearningPreferences(items: _itemsOf((await client.getJson('/me/learning/preferences'))['items']));
    } on OrgateException catch (e) {
      // 口の無い Central(S-145 より前)は、保存したものが無いのと同じ。
      if (e.code.code == '404') return const SavedLearningPreferences();
      debugPrint('learning preferences: $e');
      return const SavedLearningPreferences(failed: true);
    } catch (e) {
      debugPrint('learning preferences: $e');
      return const SavedLearningPreferences(failed: true);
    }
  }

  /// 保存する。**拒否は端末に先に**(届かなくても送らない)、**許可はサーバーに届いてから**。届かなければ false。
  Future<bool> save(LearningItem item, bool allow) async {
    final device = ref.read(settingsAreaProvider(contributionArea).notifier);
    if (!allow) await device.set(item.id, false);
    final client = ref.read(centralClientProvider);
    if (client != null && ref.read(orgateAccountProvider).value != null) {
      try {
        final res = await client.putJson('/me/learning/preferences', {
          'items': {item.id: allow},
        });
        state = AsyncData(SavedLearningPreferences(items: _itemsOf(res['items'])));
      } catch (e) {
        debugPrint('learning preferences: save: $e');
        return false;
      }
    }
    if (allow) await device.set(item.id, true);
    return true;
  }
}

final savedLearningPreferencesProvider =
    AsyncNotifierProvider<SavedLearningPreferencesNotifier, SavedLearningPreferences>(SavedLearningPreferencesNotifier.new);

/// いまの選択。null = まだ読んでいる(送らない)。
final learningChoiceProvider = Provider.family<LearningChoice?, LearningItem>((ref, item) {
  final device = ref.watch(settingsAreaProvider(contributionArea)).value;
  if (device == null) return null;
  final local = device[item.id] is bool ? device[item.id] as bool : null;
  if (local == false) return const LearningChoice(false, LearningChoiceOrigin.saved);
  final saved = ref.watch(savedLearningPreferencesProvider).value;
  if (saved == null) return null;
  final server = saved.items[item.id];
  if (server != null || local != null) return resolveLearningChoice(server: server, device: local, sns: SnsLearningSignal.none);
  if (saved.failed) return const LearningChoice(false, LearningChoiceOrigin.unknown);
  final signal = ref.watch(snsLearningSignalProvider);
  if (signal.hasError) return const LearningChoice(false, LearningChoiceOrigin.unknown);
  final sns = signal.value;
  return sns == null ? null : resolveLearningChoice(sns: sns);
});

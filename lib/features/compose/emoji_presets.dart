import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../home/reaction_history.dart';
import '../settings/settings_dsl.dart';

/// 設定の項目(リアクションの設定のエリア [reactionSettingsArea] の中)。値は絵文字の文字列の配列(`😀` / `:name:`)。
const quickEmojisSettingsKey = 'quickEmojis';

/// 保存が無いときのプリセット。
const defaultQuickEmojis = ['👍', '❤️', '😂', '🎉', '🙏', '🤔', '👀', '🔥'];

/// プリセットの上限(パネルが大きくなりすぎないように)。
const quickEmojisMax = 24;

/// いまのプリセット。
final quickEmojisProvider = Provider<List<String>>((ref) {
  final v = ref.watch(settingsAreaProvider(reactionSettingsArea)).value?[quickEmojisSettingsKey];
  if (v is List) return [for (final e in v) if (e is String && e.isNotEmpty) e];
  return defaultQuickEmojis;
});

/// プリセットを保存する(null = 既定に戻す)。
Future<void> setQuickEmojis(WidgetRef ref, List<String>? emojis) => ref.read(settingsAreaProvider(reactionSettingsArea).notifier).set(quickEmojisSettingsKey, emojis);

/// 見出しに出す名前: カスタム絵文字は `:name:`(@host は落とす)、Unicode は知っているものだけ `:shortcode:`、知らなければ絵文字そのもの。
String emojiShortName(String e) {
  if (e.length > 2 && e.startsWith(':') && e.endsWith(':')) return ':${e.substring(1, e.length - 1).split('@').first}:';
  final name = _unicodeNames[e] ?? _unicodeNames[e.replaceAll('️', '')];
  return name == null ? e : ':$name:';
}

/// ピッカーの「デフォルト」(EmojiPanel.unicode)と [defaultQuickEmojis] の短い名前(GitHub / Slack と同じ書き方)。
const _unicodeNames = <String, String>{
  '😀': 'grinning', '😂': 'joy', '🥹': 'face_holding_back_tears', '😍': 'heart_eyes', '🤔': 'thinking', '😭': 'sob', '😡': 'rage', '🥳': 'partying_face',
  '😴': 'sleeping', '🙏': 'pray', '👍': 'thumbsup', '👎': 'thumbsdown', '👏': 'clap', '🙌': 'raised_hands', '💪': 'muscle', '❤': 'heart',
  '💔': 'broken_heart', '🔥': 'fire', '✨': 'sparkles', '🎉': 'tada', '🚀': 'rocket', '🌙': 'crescent_moon', '☀': 'sunny', '🌸': 'cherry_blossom',
  '🍣': 'sushi', '🍜': 'ramen', '☕': 'coffee', '🍺': 'beer', '🐱': 'cat', '🐶': 'dog', '🐟': 'fish', '🦀': 'crab', '💡': 'bulb', '📌': 'pushpin',
  '✅': 'white_check_mark', '❌': 'x', '⚠': 'warning', '💯': '100', '🆗': 'ok', '🔁': 'repeat', '👀': 'eyes', '😆': 'laughing', '🤣': 'rofl',
  '😊': 'blush', '🥰': 'smiling_face_with_three_hearts', '😇': 'innocent', '🫡': 'saluting_face', '🤯': 'exploding_head', '😱': 'scream', '🙇': 'bow',
};

Uri? quickEmojiUrl(String e, List<EmojiInfo>? custom) {
  if (!e.startsWith(':') || custom == null) return null;
  final name = e.substring(1, e.length - 1).split('@').first;
  return custom.where((c) => c.name == name).firstOrNull?.url;
}

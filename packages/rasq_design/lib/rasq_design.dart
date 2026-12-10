/// RASQ design system: tokens, theme and host-owned L2 standard components.
///
/// Everything here is **stateless and props-driven** (原典: UI_Elements
/// 「状態管理方針: 状態はDSLの外、コンポーネントはPropsとして受け取るだけ」).
/// The same widgets are used by app screens and, later, by the RRL renderer
/// as the implementation of L2 Standard Components (D-002).
library;

export 'src/platform/web_image.dart';
export 'src/platform/media_policy.dart';
export 'src/platform/media_fetch.dart' show rasqFetchMedia, RasqMediaBlocked, rasqMediaMaxRedirects, rasqMediaMaxBytes;
export 'src/platform/media_image.dart';
export 'src/platform/low_resource.dart';
export 'src/tokens/colors.dart';
export 'src/tokens/spacing.dart';
export 'src/tokens/sizes.dart';
export 'src/tokens/typography.dart';
export 'src/theme/rasq_theme.dart';
export 'src/theme/rasq_tokens_extension.dart';
export 'src/skin/rasq_skin.dart';

export 'src/components/action_circle.dart';
export 'src/components/avatar.dart';
export 'src/components/avatar_bundle.dart';
export 'src/components/badge.dart';
export 'src/components/custom_emoji.dart';
export 'src/components/reaction_chips.dart';
export 'src/components/rich_text.dart';
export 'src/components/mfm.dart';
export 'src/components/rsl_json.dart';
export 'src/components/media_grid.dart';
export 'src/components/blurred_image.dart';
export 'src/components/slide_bar.dart';
export 'src/components/action_button.dart';
export 'src/components/timestamp.dart';
export 'src/components/buttons.dart';
export 'src/components/list_tiles.dart';
export 'src/components/notice.dart';
export 'src/components/input.dart';
export 'src/components/sns_pill.dart';
export 'src/components/user_row.dart';
export 'src/components/user_tile_large.dart';
export 'src/components/sort.dart';
export 'src/components/search_filter_bar.dart';
export 'src/components/slider_list_tile.dart';
export 'src/components/radar_chart.dart';
export 'src/components/brand.dart';
export 'src/components/rasq_glyph.dart';
export 'src/components/plugin_tile.dart';

// L2 composite — 投稿まわり (PostTile / ActionBar / PollWidget / CollapsedPost …).
export 'src/components/post_tile.dart';
export 'src/components/action_bar.dart';
export 'src/components/poll_widget.dart';
export 'src/components/collapsed_post.dart';
export 'src/components/reply_parent_tile.dart';
export 'src/components/inline_post_card.dart';
export 'src/components/content_warning.dart';
export 'src/components/link_banner.dart';

export 'src/layout/tabs.dart';
export 'src/layout/collapsible_header.dart';

export 'src/feedback/error_view.dart';

// 部品の文言と日付の書式 (D-484)。
export 'src/l10n/design_l10n.dart';
export 'src/feedback/empty_view.dart';
export 'src/feedback/loading.dart';

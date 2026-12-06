/// Host-side plugin contracts (叩き台).
///
/// Phase-1 plan: Dart-implemented SNS adapters (`sns_misskey` first, D-010)
/// fulfil exactly this contract; WASM plugins will later be bridged onto the
/// same interfaces by `plugin_runtime`. The shape is expected to be refined
/// together with `ORGATE-question/rasq-sdk-sample`.
library;

export 'src/action.dart';
export 'src/app_tokens.dart';
export 'src/auth.dart';
export 'src/dev_sns_base.dart';
export 'src/manifest.dart';
export 'src/manifest_locales.dart';
export 'src/official_plugin_terms.g.dart';
export 'src/ml_model.dart';
export 'src/plugin_registry.dart';
export 'src/server_info.dart';
export 'src/sns_plugin.dart';
export 'src/sns_session.dart';
export 'src/timeline.dart';
export 'src/token_name.dart';
export 'src/l10n.dart' show rasqPluginApiL10n, RasqPluginApiLocalizations, RasqPluginApiLocalizationsOverlay, lookupRasqPluginApiLocalizations;

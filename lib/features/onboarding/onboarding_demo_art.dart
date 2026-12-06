import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// オンボーディングの絵 (D-831): デモ用の素材 `rasq-preview-assets` の `out/` から、**アプリに同梱してよいもの**(CC0)だけを
/// 縮めて入れた(`assets/images/onboarding_demo/`、合わせて 300KB ほど)。出典は同じフォルダーの `CREDITS.md`
/// (ライセンスの一覧にも載せる、[registerOnboardingDemoArtLicense])。
///
/// - 写真: Wikimedia Commons の CC0(長辺 360px)。Drive のダミー画像(プレビュー用に用意されたもの)は使わない。
/// - バナー: 生成した模様(CC0、480×160)。写真の切り抜きのバナーは使わない。
/// - アバター: 生成した頭文字 / 模様(CC0、96px)。Blob 絵文字(Apache-2.0)を重ねたものは使わない。
const onboardingDemoArtDir = 'assets/images/onboarding_demo';

String _a(String name) => '$onboardingDemoArtDir/$name';

/// ジャンル (`ShowcaseGenre.id`) の絵。写真の合うジャンルは写真、ほかは生成した模様。
String onboardingGenreArt(String genreId) => switch (genreId) {
      'food' => _a('photo_ramen.jpg'),
      'animal' => _a('photo_cat.jpg'),
      'tech' => _a('photo_laptop_desk.jpg'),
      'travel' => _a('photo_train.jpg'),
      'nature' => _a('photo_mountain_lake.jpg'),
      'photo' => _a('photo_milky_way.jpg'),
      'game' => _a('banner_06.jpg'),
      'anime' => _a('banner_12.jpg'),
      'music' => _a('banner_00.jpg'),
      'art' => _a('banner_16.jpg'),
      'sports' => _a('banner_14.jpg'),
      'books' => _a('banner_02.jpg'),
      _ => _a('banner_00.jpg'),
    };

/// 生成した模様のバナー([seed] で選ぶ)。
const onboardingBannerArts = ['banner_00.jpg', 'banner_02.jpg', 'banner_06.jpg', 'banner_12.jpg', 'banner_14.jpg', 'banner_16.jpg'];
String onboardingBannerArt(int seed) => _a(onboardingBannerArts[seed.abs() % onboardingBannerArts.length]);

/// 説明の絵の見本の投稿に使うアバターと写真。
const onboardingDemoAvatars = ['avatar_01_initial.png', 'avatar_02_pattern.png', 'avatar_04_initial.png'];
String onboardingDemoAvatar(int i) => _a(onboardingDemoAvatars[i % onboardingDemoAvatars.length]);
final onboardingDemoPhoto = _a('photo_cherry_blossom.jpg');

/// 同梱の絵の出典をライセンスの一覧に載せる。起動のときに 1 度。
void registerOnboardingDemoArtLicense() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['RASQ onboarding demo images (rasq-preview-assets)'], await rootBundle.loadString(_a('CREDITS.md')));
  });
}

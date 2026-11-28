# third_party

外のパッケージを写して直したもの。元に戻すときは pubspec.yaml の path を外し、pub の版に戻す。

- `super_native_extensions/` — pub の `super_native_extensions` 0.10.0-dev.2(MIT、`LICENSE` はそのまま)。
  変えたのは `rust/Cargo.toml` の `[profile.release]` に `strip = false` を足した 1 行だけ(D-751)。
  rustc の既定の strip だと Mach-O の LINKEDIT の文字列の置き場が 8 バイトに揃わず、新しい iOS の dyld が
  `super_native_extensions_native.framework` を読み込まない(`mis-aligned LINKEDIT string pool`)ため、ドラッグ & ドロップが
  iPad で動かなかった。上流で直ったら pub の版に戻す。

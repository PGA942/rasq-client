{{flutter_js}}
{{flutter_build_config}}

// どのビルドを読むか (D-875)。通常版をルートに、極低リソース版(RASQ_ULTRA_LOW_RESOURCE)を `tiny/` に同梱して、
// 同じホスト・同じ場所(/home など)のまま、開いた端末で出し分ける(ホストを分けると保存とログインが分かれ、共有リンク
// (D-871)も重いほうを開く)。下の 2 行は tool/web/build_web.sh が書き換える。
var rasqBuild = "full"; // このビルド自身: "full" / "tiny"
var rasqHasTiny = false; // tiny/ に極低リソース版を同梱しているか
var rasqTinyConfig = null; // 同梱した極低リソース版の Flutter ビルド構成

(function () {
  var KEY = "rasq.webBuild";

  // `?build=tiny` / `?build=full` で選んで覚える。`?build=auto` で端末任せに戻す。印は URL から消してから読み込む。
  function chosen() {
    try {
      var url = new URL(location.href);
      var q = url.searchParams.get("build");
      if (q === "tiny" || q === "full") localStorage.setItem(KEY, q);
      if (q === "auto") localStorage.removeItem(KEY);
      if (q !== null) {
        url.searchParams.delete("build");
        history.replaceState(history.state, "", url.pathname + url.search + url.hash);
      }
      return localStorage.getItem(KEY);
    } catch (e) {
      return null;
    }
  }

  // スマートフォンとタブレット。iPadOS の Safari は Mac と名乗るので、タッチの点の数で見分ける。
  function mobile() {
    var ua = navigator.userAgent || "";
    if (/iPhone|iPad|iPod|Android/i.test(ua)) return true;
    return /Macintosh/.test(ua) && navigator.maxTouchPoints > 1;
  }

  var pick = chosen();
  var tiny = rasqBuild === "tiny" || (rasqHasTiny && (pick === "tiny" || (pick !== "full" && mobile())));
  var config = {};
  if (tiny && rasqBuild !== "tiny") {
    var base = new URL("tiny/", document.baseURI).pathname;
    config = { entrypointBaseUrl: base, assetBase: base };
    _flutter.buildConfig = rasqTinyConfig;
  }
  if (tiny) {
    // ピン留め中の Flutter は WebKit を既定の許可リストに含めない。
    // Wasm を同梱した試験ビルドでだけ候補に足し、WasmGC / WebGL の判定は Flutter に任せる。
    if (_flutter.buildConfig.builds.some(function (build) { return build.compileTarget === "dart2wasm"; })) {
      config.wasmAllowList = { webkit: true };
    }
    if (new URL(location.href).searchParams.get("wasm") === "0") {
      config.renderer = "canvaskit";
    }
  }

  function start() {
    _flutter.loader.load({
      serviceWorkerSettings: { serviceWorkerVersion: {{flutter_service_worker_version}} },
      config: config,
    });
  }

  // RAi の 3D (D-304) の GL の橋渡し。極低リソース版は 3D を持たないので読まない。
  if (tiny) {
    start();
  } else {
    var s = document.createElement("script");
    s.src = "vendor/flutter_angle/gles_bindings.js";
    s.onload = s.onerror = start;
    document.head.appendChild(s);
  }
})();

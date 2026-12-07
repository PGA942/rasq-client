// 端末のメモリの量 (D-829) と、iPhone / iPad の WebKit か (D-859)。Web は `navigator.deviceMemory`(GiB、Chrome / Edge だけ。Safari / Firefox は出さない = null)。
// 端末のアプリは null(低リソースモードの既定を自動では入れない)。
export 'device_memory_io.dart' if (dart.library.js_interop) 'device_memory_web.dart';

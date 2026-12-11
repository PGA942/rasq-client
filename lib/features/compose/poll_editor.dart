import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import 'poll_media/poll_media_codec.dart';
import 'poll_media/poll_media_io.dart';

/// 選択肢に付けたメディアの種類 (D-888)。
enum PollMediaKind { image, video, file }

/// 選択肢に付けたメディア 1 つ (D-888)。画像は上端に印を書いたもの([encoded])を送り、動画・ファイルはそのまま
/// (印はファイル名に書く)。
class PollChoiceMedia {
  PollChoiceMedia({required this.source, required this.name, required this.kind, this.mimeType});
  final Uint8List source;
  final String name;
  final String? mimeType;
  final PollMediaKind kind;

  /// 印を書いた JPEG と、書いた選択肢の番号(送る番号と違えば書き直す)。書けなかった画像は null のまま。
  Uint8List? encoded;
  int? encodedFor;

  /// 画素に印を書いたか。
  bool get pixelTagged => encoded != null;

  /// 印を書き直す([choice] は送るときの選択肢の番号)。書けなければ null のまま(ファイル名の印だけになる)。
  Future<void> encodeFor(int pollId, int choice) async {
    if (kind != PollMediaKind.image) return;
    if (encodedFor == choice && encoded != null) return;
    final job = PollMediaWriteJob(source: source, pollId: pollId, choice: choice);
    try {
      encoded = kIsWeb ? pollMediaWriteImage(job) : await compute(pollMediaWriteImage, job);
    } catch (e) {
      debugPrint('poll media: encode failed: $e');
      encoded = null;
    }
    encodedFor = choice;
  }

  /// 送る名前。印をファイル名にも書く(画素の印が読めない SNS / 書けなかった画像でも、名前を保つ SNS なら読める)。
  String sendName(int pollId, int choice) {
    if (encoded != null) {
      final dot = name.lastIndexOf('.');
      return pollMediaFileName(pollId, choice, '${dot < 0 ? name : name.substring(0, dot)}.jpg');
    }
    return pollMediaFileName(pollId, choice, name);
  }

  String? get sendMimeType => encoded != null ? 'image/jpeg' : mimeType;
}

/// 投票フォーム (ワイヤーフレーム): 回答1 / 回答2 / ＋その他 / ∧時間指定 / 複数回答 / 日 時間 分 秒.
/// 選択肢の横の「+」で、その選択肢にメディア(画像 / 動画 / ファイル)を 1 つ付けられる (D-888)。
class PollDraft {
  PollDraft({int? pollId})
      : choices = [TextEditingController(), TextEditingController()],
        media = [null, null],
        pollId = pollId ?? math.Random().nextInt(0x10000);
  final List<TextEditingController> choices;

  /// 選択肢ごとのメディア([choices] と同じ長さ)。
  final List<PollChoiceMedia?> media;

  /// 投票の番号(印に書く。同じ投稿の添付のうち、違う投票のものを見分ける)。
  final int pollId;
  bool multiple = false;
  bool timed = false;
  int days = 0, hours = 0, minutes = 0, seconds = 0;

  Duration? get expiresAfter => timed ? Duration(days: days, hours: hours, minutes: minutes, seconds: seconds) : null;
  List<String> get texts => [for (final c in choices) c.text.trim()].where((t) => t.isNotEmpty).toList();

  /// メディアを付けた選択肢が空でない(空の選択肢は送らないので、付けたメディアの行き先が無くなる)。
  bool get mediaPlaced => [for (var i = 0; i < choices.length; i++) if (media[i] != null && choices[i].text.trim().isEmpty) i].isEmpty;
  bool get isValid => texts.length >= 2 && (!timed || (expiresAfter!.inSeconds > 0)) && mediaPlaced;

  /// 付けたメディアの数(添付の上限に数える)。
  int get mediaCount => media.whereType<PollChoiceMedia>().length;

  /// 選択肢 [i] を送るときの番号(空の選択肢は送らないので詰まる。空なら null)。
  int? sentIndexOf(int i) {
    if (choices[i].text.trim().isEmpty) return null;
    var n = 0;
    for (var k = 0; k < i; k++) {
      if (choices[k].text.trim().isNotEmpty) n++;
    }
    return n;
  }

  void addChoice() {
    choices.add(TextEditingController());
    media.add(null);
  }

  void removeChoice(int i) {
    choices.removeAt(i).dispose();
    media.removeAt(i);
  }

  /// 送る前に、画像の印を送るときの番号で書き直す(選択肢を消した / 空にしたときだけ書き直しが要る)。
  Future<void> prepareMedia() async {
    for (var i = 0; i < choices.length; i++) {
      final m = media[i];
      final s = sentIndexOf(i);
      if (m != null && s != null) await m.encodeFor(pollId, s);
    }
  }

  /// 送る添付: (バイト列, 名前, MIME)。[prepareMedia] のあとに呼ぶ。送る番号で書けていない画像は元の画像(名前の印だけ)。
  List<(Uint8List, String, String?)> attachments() => [
        for (var i = 0; i < choices.length; i++)
          if (media[i] != null && sentIndexOf(i) != null)
            () {
              final m = media[i]!;
              final s = sentIndexOf(i)!;
              final ok = m.encoded != null && m.encodedFor == s;
              return ok ? (m.encoded!, m.sendName(pollId, s), m.sendMimeType) : (m.source, pollMediaFileName(pollId, s, m.name), m.mimeType);
            }(),
      ];

  void dispose() {
    for (final c in choices) {
      c.dispose();
    }
  }
}

/// 選択肢の「+」/ 付けたメディアのタップで呼ぶ。[anchor] = 押したボタン(ボタン付き FOW のつなぎ先)。
typedef PollMediaPicker = Future<PollChoiceMedia?> Function(Rect anchor, {required bool replacing});

/// 付けたメディアのタップの操作。
enum PollMediaAction { replace, remove }

class PollEditor extends StatefulWidget {
  const PollEditor({super.key, required this.draft, required this.onRemove, this.maxChoices = 10, this.onPickMedia, this.onMediaMenu, this.canAddMedia = true, this.onChanged});
  final PollDraft draft;

  /// 選択肢の上限(SNS は 10、RASQ は 6。S-023)。
  final int maxChoices;
  final VoidCallback onRemove;

  /// 「+」で選ぶ(null なら「+」を出さない)。
  final PollMediaPicker? onPickMedia;

  /// 付けたメディアのタップ → 操作を選ぶ FOW(null なら差し替えだけ)。
  final Future<PollMediaAction?> Function(Rect anchor)? onMediaMenu;

  /// 添付の上限に達していれば false(「+」を押せない)。
  final bool canAddMedia;

  /// メディアを付けた / 外した(添付の数が変わる)。
  final VoidCallback? onChanged;
  @override
  State<PollEditor> createState() => _PollEditorState();
}

class _PollEditorState extends State<PollEditor> {
  Rect _rectOf(BuildContext ctx) {
    final box = ctx.findRenderObject() as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _attach(int i, Rect anchor, {bool replacing = false}) async {
    final pick = widget.onPickMedia;
    if (pick == null) return;
    final d = widget.draft;
    final picked = await pick(anchor, replacing: replacing);
    if (picked == null || !mounted || i >= d.choices.length) return;
    // まず置いて(元の画像)、印を書けたら差し替える。空の選択肢でも、いまの位置の番号で書いておく。
    setState(() => d.media[i] = picked);
    widget.onChanged?.call();
    await picked.encodeFor(d.pollId, d.sentIndexOf(i) ?? i);
    if (mounted) setState(() {});
  }

  Future<void> _tapMedia(int i, Rect anchor) async {
    final menu = widget.onMediaMenu;
    final action = menu == null ? PollMediaAction.replace : await menu(anchor);
    if (!mounted || action == null) return;
    switch (action) {
      case PollMediaAction.replace:
        await _attach(i, anchor, replacing: true);
      case PollMediaAction.remove:
        setState(() => widget.draft.media[i] = null);
        widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: RasqSpacing.sm),
      padding: const EdgeInsets.all(RasqSpacing.sm),
      decoration: BoxDecoration(border: Border.all(color: scheme.onSurface), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
      child: Column(children: [
        for (var i = 0; i < d.choices.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              if (i == 0) RasqIconButton(icon: Icons.cancel, size: 20, onPressed: widget.onRemove, tooltip: context.l10n.composePollRemoveTooltip) else const SizedBox(width: RasqSizes.minTap),
              Expanded(
                child: TextField(
                  controller: d.choices[i],
                  decoration: InputDecoration(hintText: context.l10n.composePollChoiceHint(i + 1), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (widget.onPickMedia != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: d.media[i] == null
                      ? Builder(
                          builder: (ctx) => RasqIconButton(
                            key: ValueKey('composer.poll.media.add.$i'),
                            icon: Icons.add,
                            size: 20,
                            tooltip: context.l10n.pollMediaAddTooltip,
                            onPressed: widget.canAddMedia ? () => _attach(i, _rectOf(ctx)) : null,
                          ),
                        )
                      : Builder(
                          builder: (ctx) => PollChoiceMediaThumb(
                            key: ValueKey('composer.poll.media.$i'),
                            media: d.media[i]!,
                            pollId: d.pollId,
                            choice: d.sentIndexOf(i) ?? i,
                            missingText: d.choices[i].text.trim().isEmpty,
                            onTap: () => _tapMedia(i, _rectOf(ctx)),
                          ),
                        ),
                ),
              if (d.choices.length > 2)
                RasqIconButton(icon: Icons.close, size: 18, tooltip: context.l10n.composePollChoiceDeleteTooltip, onPressed: () {
                  final had = d.media[i] != null;
                  setState(() => d.removeChoice(i));
                  if (had) widget.onChanged?.call();
                })
              else
                const SizedBox(width: RasqSizes.minTap),
            ]),
          ),
        Row(children: [
          const SizedBox(width: RasqSizes.minTap),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: d.choices.length >= widget.maxChoices ? null : () => setState(d.addChoice),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.composePollAddChoice),
              style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)), alignment: Alignment.centerLeft),
            ),
          ),
          const SizedBox(width: RasqSizes.minTap),
        ]),
        if (!d.mediaPlaced)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(context.l10n.pollMediaNeedsText, key: const ValueKey('composer.poll.media.needsText'), style: RasqTypography.caption.copyWith(color: scheme.error)),
          ),
        const Divider(),
        Row(children: [
          InkWell(
            key: const ValueKey('composer.poll.timed'),
            onTap: () => setState(() => d.timed = !d.timed),
            child: Row(children: [Icon(d.timed ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, size: 18), Text(context.l10n.composePollTimed, style: RasqTypography.bodySmall)]),
          ),
          const Spacer(),
          Switch(value: d.multiple, onChanged: (v) => setState(() => d.multiple = v)),
          Text(context.l10n.composePollMultiple, style: RasqTypography.bodySmall),
        ]),
        if (d.timed)
          Row(children: [
            _num(context.l10n.composePollUnitDays, d.days, (v) => d.days = v),
            _num(context.l10n.composePollUnitHours, d.hours, (v) => d.hours = v),
            _num(context.l10n.composePollUnitMinutes, d.minutes, (v) => d.minutes = v),
            _num(context.l10n.composePollUnitSeconds, d.seconds, (v) => d.seconds = v),
          ]),
      ]),
    );
  }

  Widget _num(String unit, int value, ValueChanged<int> set) => Expanded(
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: TextEditingController(text: '$value'),
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 8)),
              onChanged: (t) => setState(() => set(int.tryParse(t) ?? 0)),
            ),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(unit, style: RasqTypography.caption)),
        ]),
      );
}

/// 選択肢の横の、付けたメディアの正方形 (D-888)。画像は印を書いたものを出し、上端の印(1 段)を見える太さに引き伸ばして重ねる
/// (どの選択肢と紐づいているかが分かるように)。右下に選択肢の番号。動画・ファイルは種類のアイコン(印はファイル名)。
class PollChoiceMediaThumb extends StatelessWidget {
  const PollChoiceMediaThumb({super.key, required this.media, required this.pollId, required this.choice, required this.onTap, this.missingText = false, this.size = 48});
  final PollChoiceMedia media;
  final int pollId;
  final int choice;
  final VoidCallback onTap;
  final bool missingText;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = media.encoded ?? media.source;
    final Widget face = switch (media.kind) {
      PollMediaKind.image => Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant)),
      PollMediaKind.video => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.videocam_outlined, color: scheme.onSurfaceVariant)),
      PollMediaKind.file => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.insert_drive_file_outlined, color: scheme.onSurfaceVariant)),
    };
    return Semantics(
      button: true,
      label: context.l10n.pollMediaThumbSemantics(choice + 1),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(border: Border.all(color: missingText ? scheme.error : scheme.outline), borderRadius: BorderRadius.circular(6)),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            face,
            // 画素の印: 書いた 1 段を見える太さに(中身は画像の上端に書いてある)。
            Positioned(left: 0, right: 0, top: 0, height: 6, child: PollMediaBand(pollId: pollId, choice: choice, pixel: media.pixelTagged)),
            Positioned(
              right: 2,
              bottom: 2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(4)),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), child: Text('${choice + 1}', style: const TextStyle(color: RasqColors.white, fontSize: 10, fontWeight: FontWeight.w700))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 印の 1 段を引き伸ばして描く。[pixel] が false(動画・ファイル・書けなかった画像)は灰色の段で番号だけを示す。
class PollMediaBand extends StatelessWidget {
  const PollMediaBand({super.key, required this.pollId, required this.choice, required this.pixel});
  final int pollId;
  final int choice;
  final bool pixel;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BandPainter(pollMediaBandLevels(pollId, choice), pixel ? null : Theme.of(context).colorScheme.outline));
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.levels, this.mono);
  final List<int> levels;
  final Color? mono;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / levels.length;
    for (var i = 0; i < levels.length; i++) {
      final t = levels[i] / 3;
      final base = mono ?? const Color(0xFF3A7BFF);
      final c = Color.lerp(Colors.black, Color.lerp(base, Colors.white, 0.55)!, 0.25 + 0.75 * t)!;
      canvas.drawRect(Rect.fromLTWH(i * w, 0, w + 0.5, size.height), Paint()..color = c);
    }
  }

  @override
  bool shouldRepaint(_BandPainter old) => old.mono != mono || !listEquals(old.levels, levels);
}

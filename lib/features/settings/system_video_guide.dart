import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../media/native_video_pip.dart';

enum SystemVideoGuide {
  safari('ios-safari'), appleNotifications('ios-notifications'), androidNotifications('android-notifications');

  const SystemVideoGuide(this.asset);
  final String asset;
}

class SystemVideoGuideScreen extends StatefulWidget {
  const SystemVideoGuideScreen({super.key, required this.guide});
  final SystemVideoGuide guide;
  @override
  State<SystemVideoGuideScreen> createState() => _SystemVideoGuideScreenState();
}

class _SystemVideoGuideScreenState extends State<SystemVideoGuideScreen> {
  late final _video = VideoPlayerController.asset('assets/settings_guides/${widget.guide.asset}.mp4');
  late final _ready = _video.initialize();
  bool _opening = false;

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  Future<void> _pip() async {
    if (_opening) return;
    setState(() => _opening = true);
    final playing = _video.value.isPlaying;
    await _video.pause();
    final started = await NativeVideoPip.start(guide: widget.guide.asset, position: _video.value.position);
    if (!mounted) return;
    setState(() => _opening = false);
    if (!started) {
      if (playing) await _video.play();
      if (mounted) _message(context.l10n.settingsSectionsGuidePipUnavailable);
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final safari = widget.guide == SystemVideoGuide.safari;
    final steps = switch (widget.guide) {
      SystemVideoGuide.safari => l.settingsSectionsGuideSafariSteps,
      SystemVideoGuide.appleNotifications => l.settingsSectionsGuideAppleSteps,
      SystemVideoGuide.androidNotifications => l.settingsSectionsGuideAndroidSteps,
    };
    return Scaffold(
      appBar: RasqPageHeader(title: safari ? l.settingsSectionsGuideSafari : l.settingsSectionsGuideNotifications),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        FutureBuilder<void>(future: _ready, builder: (context, snapshot) {
          if (snapshot.hasError) return Text(l.mediaVideoCannotPlay(snapshot.error.toString()));
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          return Column(children: [
            AspectRatio(aspectRatio: _video.value.aspectRatio, child: VideoPlayer(_video)),
            Row(children: [
              ValueListenableBuilder<VideoPlayerValue>(valueListenable: _video, builder: (ctx, value, _) =>
                IconButton(tooltip: value.isPlaying ? l.settingsSectionsGuidePause : l.settingsSectionsGuidePlay,
                  icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                  onPressed: () async {
                    if (value.isPlaying) { await _video.pause(); return; }
                    if (value.isCompleted) await _video.seekTo(Duration.zero);
                    await _video.play();
                  })),
              Expanded(child: VideoProgressIndicator(_video, allowScrubbing: true)),
            ]),
          ]);
        }),
        Text(steps),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(onPressed: _opening ? null : _pip, icon: const Icon(Icons.picture_in_picture_alt), label: Text(l.settingsSectionsGuidePlayPip)),
          OutlinedButton.icon(icon: const Icon(Icons.settings), label: Text(l.settingsSectionsGuideOpenSettings), onPressed: () async {
            if (!await NativeVideoPip.openSettings(widget.guide.asset) && context.mounted) _message(steps);
          }),
        ]),
      ]),
    );
  }
}

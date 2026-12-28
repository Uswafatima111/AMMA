import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/patient_palette.dart';
import '../../models/education_video.dart';

/// Plays a video that ships inside the app, so it works without internet, and
/// lets the user switch its language.
class VideoPlayerScreen extends StatefulWidget {
  final EducationVideo video;

  const VideoPlayerScreen({super.key, required this.video});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  // Kept while the app is open, so the next video starts in the same language.
  static VideoLanguage _language = VideoLanguage.english;

  late VideoPlayerController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _failed = false;
    _controller = VideoPlayerController.asset(widget.video.asset(_language));
    _start(_controller);
  }

  Future<void> _start(VideoPlayerController controller) async {
    // The user may close the page or change language while a video loads.
    bool current() => mounted && controller == _controller;
    try {
      await controller.initialize();
      if (!current()) return;
      setState(() {});
      await controller.play();
    } catch (_) {
      if (current()) setState(() => _failed = true);
    }
  }

  void _setLanguage(VideoLanguage language) {
    if (language == _language) return;
    final old = _controller;
    setState(() {
      _language = language;
      _load();
    });
    old.dispose();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // At the end, play() starts again from the beginning.
  void _toggle() =>
      _controller.value.isPlaying ? _controller.pause() : _controller.play();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PatientPalette.cream,
      appBar: AppBar(
        backgroundColor: PatientPalette.navy,
        foregroundColor: Colors.white,
        title: Text(widget.video.title(_language)),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: PatientPalette.navyDeep,
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    // Leaves room for the controls when the phone is sideways.
                    constraints: BoxConstraints(
                      maxWidth: (box.maxHeight - 64).clamp(120, 720) * 16 / 9,
                    ),
                    child: AspectRatio(aspectRatio: 16 / 9, child: _video()),
                  ),
                ),
                if (_controller.value.isInitialized) _controls(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        children: [
                          for (final language in VideoLanguage.values)
                            ChoiceChip(
                              label: Text(language.label),
                              selected: language == _language,
                              onSelected: (_) => _setLanguage(language),
                              selectedColor: PatientPalette.goldSoft,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(EducationVideo.advice[_language]!, style: _small),
                      const SizedBox(height: 8),
                      Text('Sources: ${widget.video.sources}', style: _small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _video() {
    if (_failed) {
      return const Center(
        child: Text(
          'Could not play this video',
          style: TextStyle(color: Colors.white),
        ),
      );
    }
    if (!_controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: PatientPalette.gold),
      );
    }
    return GestureDetector(onTap: _toggle, child: VideoPlayer(_controller));
  }

  Widget _controls() {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) => Row(
        children: [
          IconButton(
            iconSize: 40,
            color: PatientPalette.navy,
            tooltip: value.isPlaying ? 'Pause' : 'Play',
            onPressed: _toggle,
            icon: Icon(
              value.isPlaying
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_fill,
            ),
          ),
          Expanded(
            child: VideoProgressIndicator(
              _controller,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: 20),
              colors: const VideoProgressColors(
                playedColor: PatientPalette.gold,
                bufferedColor: PatientPalette.goldSoft,
                backgroundColor: PatientPalette.border,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              '${_clock(value.position)} / ${_clock(value.duration)}',
              style: GoogleFonts.inter(color: PatientPalette.ink, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  static final TextStyle _small = GoogleFonts.inter(
    color: PatientPalette.inkMuted,
    fontSize: 14,
    height: 1.5,
  );

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

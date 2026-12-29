import 'package:amma/models/education_video.dart';
import 'package:amma/screens/patient/video_player_screen.dart';
import 'package:amma/widgets/video_slot.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Records what the player asks for, because tests have no video decoder.
class _FakeVideoPlatform extends VideoPlayerPlatform {
  final opened = <String>[];
  final disposed = <int>[];

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    opened.add(options.dataSource.asset!);
    return opened.length;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 70),
        size: const Size(1280, 720),
      ));

  @override
  Future<void> dispose(int playerId) async => disposed.add(playerId);
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('every video ships in every language, with a picture', () async {
    for (final video in EducationVideo.all) {
      expect((await rootBundle.load(video.poster)).lengthInBytes, isPositive);
      for (final language in VideoLanguage.values) {
        final data = await rootBundle.load(video.asset(language));
        expect(String.fromCharCodes(data.buffer.asUint8List(4, 4)), 'ftyp');
        expect(video.title(language), isNotEmpty);
        expect(EducationVideo.advice[language], isNotEmpty);
      }
    }
  });

  testWidgets('the language can be changed and is remembered', (tester) async {
    final platform = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    final food = EducationVideo.all[1];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: VideoSlot(video: food)),
    ));

    await tester.tap(find.byType(VideoSlot));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(platform.opened, ['assets/videos/food_en.mp4']);

    await tester.tap(find.text('ಕನ್ನಡ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(platform.opened.last, 'assets/videos/food_kn.mp4');
    // Closing the old player finishes outside the test's fake clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(platform.disposed, [1]);
    expect(find.text('ಏನು ತಿನ್ನಬಾರದು'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: VideoPlayerScreen(video: EducationVideo.all[2]),
    ));
    await tester.pump();
    expect(platform.opened.last, 'assets/videos/trimesters_kn.mp4');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

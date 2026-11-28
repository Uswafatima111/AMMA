import 'package:flutter_tts/flutter_tts.dart';

/// Speaks text aloud. Uses Kannada if the device has a Kannada voice
/// AND a Kannada text is supplied; otherwise speaks the English text.
class TtsService {
  TtsService._();
  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  bool _kannadaOk = false;

  Future<void> _init() async {
    if (_ready) return;
    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        for (final v in voices) {
          final locale = '${v['locale']}'.toLowerCase();
          if (locale.contains('en-in') || locale.contains('en_in')) {
            await _tts.setVoice({
              'name': '${v['name']}',
              'locale': '${v['locale']}',
            });
            break;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> speak(String english, {String? kannada}) async {
    await _init();
    await _tts.stop();
    final useKannada = _kannadaOk && kannada != null && kannada.isNotEmpty;
    await _tts.setLanguage(useKannada ? 'kn-IN' : 'en-IN');
    await _tts.speak(useKannada ? kannada : english);
  }

  Future<void> stop() => _tts.stop();
}
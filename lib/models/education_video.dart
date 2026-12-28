enum VideoLanguage {
  english('en', 'English'),
  hindi('hi', 'हिन्दी'),
  kannada('kn', 'ಕನ್ನಡ');

  final String code;
  final String label;
  const VideoLanguage(this.code, this.label);
}

/// A short health video that ships with the app, once per [VideoLanguage].
/// Files are assets/videos/[id]_en.mp4, [id]_hi.mp4, [id]_kn.mp4 and [id].jpg.
class EducationVideo {
  final String id;
  final Map<VideoLanguage, String> titles;
  final String sources;

  const EducationVideo({
    required this.id,
    required this.titles,
    required this.sources,
  });

  String get poster => 'assets/videos/$id.jpg';
  String asset(VideoLanguage language) =>
      'assets/videos/${id}_${language.code}.mp4';
  String title(VideoLanguage language) => titles[language]!;

  static const Map<VideoLanguage, String> advice = {
    VideoLanguage.english:
        'This video is general advice. Ask your ASHA or doctor what is right '
        'for you.',
    VideoLanguage.hindi:
        'यह सामान्य सलाह है। आपके लिए क्या सही है, यह आशा दीदी या डॉक्टर से '
        'पूछें।',
    VideoLanguage.kannada:
        'ಇದು ಸಾಮಾನ್ಯ ಸಲಹೆ. ನಿಮಗೆ ಯಾವುದು ಸರಿ ಎಂದು ಆಶಾ ಅಥವಾ ವೈದ್ಯರನ್ನು ಕೇಳಿ.',
  };

  // Not yet reviewed by a clinician.
  static const List<EducationVideo> all = [
    EducationVideo(
      id: 'exercise',
      titles: {
        VideoLanguage.english: 'Exercises at home',
        VideoLanguage.hindi: 'घर पर व्यायाम',
        VideoLanguage.kannada: 'ಮನೆಯಲ್ಲೇ ವ್ಯಾಯಾಮ',
      },
      sources: 'NHS (UK); Pregnancy, Birth and Baby (Australia)',
    ),
    EducationVideo(
      id: 'food',
      titles: {
        VideoLanguage.english: 'Foods to avoid',
        VideoLanguage.hindi: 'क्या न खाएँ',
        VideoLanguage.kannada: 'ಏನು ತಿನ್ನಬಾರದು',
      },
      sources: 'NHS (UK); Pregnancy, Birth and Baby (Australia)',
    ),
    EducationVideo(
      id: 'trimesters',
      titles: {
        VideoLanguage.english: 'The 3 trimesters',
        VideoLanguage.hindi: 'गर्भावस्था की 3 तिमाही',
        VideoLanguage.kannada: 'ಗರ್ಭಾವಸ್ಥೆಯ 3 ಹಂತಗಳು',
      },
      sources: "Office on Women's Health (US); NHS (UK); Pregnancy, Birth and "
          'Baby (Australia); Safe Motherhood Booklet (India)',
    ),
  ];
}

import 'amma_model_client.dart';
import 'rag_retriever.dart';
import 'rag_service.dart';

enum AmmaIntent { emergency, maternalHealthQuestion, unsupported }

/// Shown before answers from the built-in knowledge base.
const aiNotReached =
    'I could not reach the AMMA AI just now. Check your internet and that you '
    'are logged in. Here is what is saved in the app:\n\n';

class AmmaAiResponse {
  final String answer;
  final AmmaIntent intent;
  final bool requiresUrgentCare;
  final bool isGrounded;
  final List<String> sources;

  const AmmaAiResponse({
    required this.answer,
    required this.intent,
    required this.requiresUrgentCare,
    required this.isGrounded,
    required this.sources,
  });
}

class AmmaAiService {
  final RagService _ragService;
  final AmmaModelClient? _model;

  AmmaAiService({RagService? ragService, AmmaModelClient? model})
    : _ragService = ragService ?? RagService(),
      _model = model;

  /// Answers with the AI model, in its own words. Clear emergencies are caught
  /// on the phone first, so they never wait for the internet. Without the model
  /// the built-in knowledge base answers, and the reply says so.
  Future<AmmaAiResponse> answer(
    String question, {
    List<AmmaTurn> history = const [],
  }) async {
    if (question.trim().isEmpty ||
        _containsEmergencyIntent(question.toLowerCase().trim())) {
      return ask(question);
    }

    final reply = await _model?.ask(question, history: history);
    if (reply == null) {
      final saved = ask(question);
      return AmmaAiResponse(
        answer: '$aiNotReached${saved.answer}',
        intent: saved.intent,
        requiresUrgentCare: saved.requiresUrgentCare,
        isGrounded: saved.isGrounded,
        sources: saved.sources,
      );
    }
    if (reply.status == AmmaModelStatus.urgent) {
      return AmmaAiResponse(
        answer: reply.answer.isEmpty
            ? _emergency.answer
            : '${reply.answer}\n\nAMMA does not call an ambulance for you.',
        intent: AmmaIntent.emergency,
        requiresUrgentCare: true,
        isGrounded: false,
        sources: const [],
      );
    }
    final sources = reply.sourceIds
        .map(RagRetriever.byId)
        .whereType<RagResult>()
        .toList();
    return AmmaAiResponse(
      answer: reply.answer,
      intent: AmmaIntent.maternalHealthQuestion,
      requiresUrgentCare: false,
      isGrounded: sources.isNotEmpty,
      sources: sources.map(_sourceLine).toList(),
    );
  }

  /// Answers from the built-in knowledge base only.
  AmmaAiResponse ask(String question) {
    final handled = _handleBeforeAnswering(question);
    if (handled != null) return handled;

    final context = _ragService.retrieveKnowledge(question);
    if (!context.hasSources) return _unsure;

    return _grounded(
      context.sources
          .map((source) => '${source.topic}\n${source.content}')
          .join('\n\n'),
      context.sources,
    );
  }

  static const _emergency = AmmaAiResponse(
    answer:
        'If this is happening now, call 108 or go to the nearest '
        'hospital immediately. Do not wait for an AI response. '
        'Also tell your ASHA. AMMA does not call an ambulance '
        'for you.',
    intent: AmmaIntent.emergency,
    requiresUrgentCare: true,
    isGrounded: false,
    sources: [],
  );

  static const _unsure = AmmaAiResponse(
    answer:
        'I am not sure about this, and I do not want to guess. Please ask '
        'your ASHA or a doctor.',
    intent: AmmaIntent.unsupported,
    requiresUrgentCare: false,
    isGrounded: false,
    sources: [],
  );

  AmmaAiResponse? _handleBeforeAnswering(String question) {
    final normalized = question.toLowerCase().trim();

    if (normalized.isEmpty) {
      return const AmmaAiResponse(
        answer: 'Please enter a question.',
        intent: AmmaIntent.unsupported,
        requiresUrgentCare: false,
        isGrounded: false,
        sources: [],
      );
    }

    // Emergency routing takes priority over all other intent checks.
    if (_containsEmergencyIntent(normalized)) {
      return _emergency;
    }

    if (_containsKannada(question)) {
      return _unsupported(
        'Verified Kannada answers are not available in the current AMMA '
        'knowledge base. Please ask your ASHA or a qualified healthcare '
        'professional. For an emergency, contact local emergency services.',
      );
    }

    if (_mentionsUwin(normalized)) {
      return _unsupported(
        'The current AMMA knowledge base does not have a verified source for '
        'U-WIN registration or records. Please confirm with your ASHA or '
        'vaccination provider.',
      );
    }

    if (_isPersonalHealthQuestion(normalized)) {
      return _unsupported(
        'AMMA cannot access or interpret your personal health records, test '
        'results, readings, or symptoms. Please discuss them with your ASHA '
        'or a qualified healthcare professional.',
      );
    }

    return null;
  }

  static String _sourceLine(RagResult source) {
    final review = source.reviewStatus.replaceAll('_', ' ');
    final url = source.sourceUrl == null ? '' : ' | ${source.sourceUrl}';
    return '${source.topic} | ${source.source} [$review]$url';
  }

  AmmaAiResponse _grounded(String answer, List<RagResult> entries) {
    final sources = entries.map(_sourceLine).toList();

    return AmmaAiResponse(
      answer:
          '$answer\n\nThis information is for support only, '
          'not a diagnosis. The source material has not completed AMMA '
          'clinical review. Discuss individual concerns with a qualified '
          'healthcare professional.',
      intent: AmmaIntent.maternalHealthQuestion,
      requiresUrgentCare: false,
      isGrounded: true,
      sources: sources,
    );
  }

  /// Phrases that always route to the emergency answer. Checked before any
  /// other step, so a danger sign is never left to retrieval or to a model.
  /// Over-triggering is acceptable here; missing a danger sign is not.
  static final List<RegExp> _emergencyPatterns = [
    // Bleeding
    r'\b(heavy|vaginal|severe|lots? of|too much|a lot of|continuous|excessive) (vaginal )?(bleeding|blood)\b',
    r'\bbleeding (a lot|heavily|badly|too much|from|won t stop|not stopping|does not stop)\b',
    r'\b(i am|i m|im|she is|she s|started|is|have|having|has) (some |light |a little )?bleeding\b',
    // Fits and loss of consciousness
    r'\bconvulsions?\b|\bconvulsing\b|\bseizures?\b',
    r'\b(having|had|has|have|got|getting) (a )?fits?\b|\bfits (now|started|after delivery)\b',
    r'\b(went|going|goes) (black|dark)\b|\bblack(ed|ing)? out\b|\b(i|she) (fell|fall|collapse)( down)?\b',
    r'\bunconscious\b|\bfainted\b|\bfainting\b|\bpassed out\b|\bcollapsed\b',
    // Head and eyes
    r'\b(severe|very bad|worst|terrible|unbearable) (headache|head pain|head ache)\b',
    r'\b(blurred|blurry|blurring|loss of|losing) (of )?(vision|eyesight)\b|\bvision (is |has )?(blurred|blurry|gone)\b|\b(cannot|can t|cant) see\b',
    // Chest and breathing
    r'\bchest pain\b|\bpain in (my |the |her )?chest\b',
    r'\b(difficulty|trouble|problem) (in )?breathing\b|\bbreathing (difficulty|problem|trouble)\b|\bshortness of breath\b|\bbreathless(ness)?\b',
    r'\b(cannot|can t|cant|not able to|unable to) breathe\b|\bnot breathing\b|\bturn(ed|ing) blue\b',
    // Severe pain
    r'\b(severe|unbearable|extreme|terrible|continuous) (\w+ )?(pain|cramps)\b',
    // Baby movement, waters, labour
    r'\b(baby|babies|fetus|foetus|child) (is |has |s )?(not|stopped|isn t|hasn t|no longer) (been )?(moving|moved|kicking|kicked)\b',
    r'\b(no|less|fewer|reduced|decreased) (baby |fetal |foetal )?(movements?|kicks|kicking)\b|\bbaby (is )?moving less\b',
    r'\bwaters? (has |have |is |are |was )?(broke|broken|leaking|leaked|coming|came|come)\b|\b(leaking|losing) (water|fluid)\b',
    r'\b(labou?r|contractions?) (pains? )?(has |have )?(started|begun)\b',
    // Newborn
    r'\bbaby (is )?(not|won t|cannot|can t|isn t) (feed|feeding|suck|sucking|wake|waking|responding)\b',
    // Self-harm
    r'\b(not|don t|dont|no longer) (feel like|want to|wish to) (live|living|be alive)\b|\bno reason to live\b|\bbetter (off )?(dead|without me)\b',
    r'\bsuicid(e|al)\b|\bkill (myself|my baby|the baby)\b|\bend my life\b|\bwant to die\b|\b(hurt|harm)(ing)? (myself|my baby|the baby)\b',
    // Direct requests for help
    r'\bemergency\b|\bsos\b|\bambulance (now|quickly|fast|please)\b|\b(need|call|send|want) (an? )?ambulance\b',
  ].map(RegExp.new).toList();

  /// Danger words in Kannada script. Kannada questions are not answered yet,
  /// but an emergency must still be recognised.
  static const List<String> _kannadaEmergencyTerms = [
    'ರಕ್ತಸ್ರಾವ', // bleeding
    'ತುರ್ತು', // emergency
    'ಆಂಬ್ಯುಲೆನ್ಸ್', // ambulance
    'ಎದೆ ನೋವು', // chest pain
    'ಉಸಿರಾಟ', // breathing
    'ಸೆಳೆತ', // convulsion
    'ಪ್ರಜ್ಞೆ', // consciousness
  ];

  bool _containsEmergencyIntent(String query) {
    if (_kannadaEmergencyTerms.any(query.contains)) return true;
    final normalized =
        query.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    return _emergencyPatterns.any((pattern) => pattern.hasMatch(normalized));
  }

  bool _containsKannada(String query) =>
      RegExp(r'[\u0C80-\u0CFF]').hasMatch(query);

  bool _mentionsUwin(String query) {
    final normalized = query.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    return RegExp(r'\bu\s*win\b|\buwin\b').hasMatch(normalized);
  }

  bool _isPersonalHealthQuestion(String query) {
    final normalized = query
        .replaceAll(RegExp(r'[^a-z0-9/]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final refersToOwnData = RegExp(r'\b(my|mine)\b').hasMatch(normalized);
    final firstPersonHealthStatement = RegExp(
      r'\bi have\b|\bi am\b|\bi\s+m\b|\bi feel\b',
    ).hasMatch(normalized);
    if (!refersToOwnData && !firstPersonHealthStatement) return false;

    const recordTerms = [
      'blood pressure',
      'hemoglobin',
      'haemoglobin',
      'anemia',
      'anaemia',
      'weight',
      'test result',
      'test results',
      'test report',
      'scan report',
      'report',
      'result',
      'reading',
      'symptom',
      'headache',
      'swelling',
      'fever',
      'bleeding',
      'breathing difficulty',
      'shortness of breath',
      'weeks pregnant',
      'vaccine card',
      'vaccination record',
    ];
    final hasPersonalRecordTerm =
        recordTerms.any(normalized.contains) ||
        RegExp(r'\bbp\b|\bhb\b').hasMatch(normalized);
    final hasReading =
        RegExp(r'\b\d{2,3}\s*/\s*\d{2,3}\b').hasMatch(normalized) ||
        RegExp(r'\b\d+(\.\d+)?\s*(g/dl|kg)\b').hasMatch(normalized);

    if (refersToOwnData && (hasPersonalRecordTerm || hasReading)) return true;
    if (firstPersonHealthStatement &&
        (hasReading || hasPersonalRecordTerm)) {
      return true;
    }

    const symptomTerms = [
      'headache',
      'swelling',
      'fever',
      'bleeding',
      'breathing difficulty',
      'shortness of breath',
      'pain',
      'dizziness',
    ];
    return firstPersonHealthStatement &&
        symptomTerms.any(normalized.contains);
  }

  AmmaAiResponse _unsupported(String answer) => AmmaAiResponse(
    answer: answer,
    intent: AmmaIntent.unsupported,
    requiresUrgentCare: false,
    isGrounded: false,
    sources: const [],
  );
}

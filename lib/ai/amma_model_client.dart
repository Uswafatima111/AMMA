import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

enum AmmaModelStatus { answered, urgent }

/// An earlier message of the conversation.
typedef AmmaTurn = ({bool isUser, String text});

class AmmaModelReply {
  final AmmaModelStatus status;
  final String answer;
  final List<String> sourceIds;

  const AmmaModelReply({
    required this.status,
    this.answer = '',
    this.sourceIds = const [],
  });
}

/// Calls the AMMA AI Worker (see `ai-worker/`). The app holds no API key: the
/// Worker accepts the signed-in user's Firebase ID token instead.
class AmmaModelClient {
  /// Address of the deployed Worker. Not a secret. Build with
  /// `--dart-define=AMMA_AI_URL=` to use the built-in knowledge base only.
  static const String workerUrl = String.fromEnvironment(
    'AMMA_AI_URL',
    defaultValue: 'https://amma-ai.amma-maternal-health.workers.dev',
  );

  final Uri _endpoint;
  final http.Client _http;
  final Future<String?> Function() _idToken;
  final Duration _timeout;

  AmmaModelClient({
    required String baseUrl,
    http.Client? httpClient,
    Future<String?> Function()? idToken,
    Duration timeout = const Duration(seconds: 20),
  }) : _endpoint = Uri.parse(baseUrl).resolve('/ask'),
       _http = httpClient ?? http.Client(),
       _idToken = idToken ?? _firebaseIdToken,
       _timeout = timeout;

  static AmmaModelClient? fromEnvironment() =>
      workerUrl.isEmpty ? null : AmmaModelClient(baseUrl: workerUrl);

  static Future<String?> _firebaseIdToken() async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  /// Returns null when the model cannot be used (signed out, offline, daily
  /// limit reached, bad response), so the caller can fall back.
  Future<AmmaModelReply?> ask(
    String question, {
    List<AmmaTurn> history = const [],
  }) async {
    try {
      return await _ask(question, history).timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  Future<AmmaModelReply?> _ask(String question, List<AmmaTurn> history) async {
    final token = await _idToken();
    if (token == null) return null;
    final response = await _http.post(
      _endpoint,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: jsonEncode({
        'question': question,
        'history': [
          for (final turn in history)
            {'role': turn.isUser ? 'user' : 'assistant', 'content': turn.text},
        ],
      }),
    );
    if (response.statusCode != 200) return null;

    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return AmmaModelReply(
      status: AmmaModelStatus.values.byName(data['status'] as String),
      answer: (data['answer'] as String).trim(),
      sourceIds: (data['sourceIds'] as List).cast<String>(),
    );
  }
}

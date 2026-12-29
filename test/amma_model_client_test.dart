import 'dart:convert';
import 'dart:io';

import 'package:amma/ai/amma_ai_service.dart';
import 'package:amma/ai/amma_model_client.dart';
import 'package:amma/ai/knowledge/maternal_knowledge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late List<http.Request> requests;

  AmmaAiService service(
    Object? body, {
    int status = 200,
    String? token = 'id-token',
  }) {
    requests = [];
    return AmmaAiService(
      model: AmmaModelClient(
        baseUrl: 'https://worker.test',
        idToken: () async => token,
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            body is String ? body : jsonEncode(body),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
    );
  }

  const answered = {
    'status': 'answered',
    'answer': 'Tea can reduce how much iron you absorb.',
    'sourceIds': ['iron_rich_food'],
  };

  test('shows a grounded model answer with its official source', () async {
    final result = await service(answered).answer('Is chai okay with lunch?');

    expect(result.answer, startsWith('Tea can reduce'));
    expect(result.isGrounded, isTrue);
    expect(result.sources.single, contains('https://www.who.int/'));
    expect(requests.single.url.toString(), 'https://worker.test/ask');
    expect(requests.single.headers['Authorization'], 'Bearer id-token');
  });

  test('answers clear emergencies on the phone, without the model', () async {
    final emergency = await service(answered).answer('I am bleeding a lot');

    expect(emergency.intent, AmmaIntent.emergency);
    expect(requests, isEmpty);
  });

  test('lets the model answer personal, Kannada and general questions',
      () async {
    final ai = service({
      'status': 'answered',
      'answer': 'Here is my own answer.',
      'sourceIds': <String>[],
    });
    for (final question in [
      'My BP is 135/85, what should I do?',
      'ನಾನು ಕಾಫಿ ಕುಡಿಯಬಹುದೇ?',
      'Tell me a joke',
    ]) {
      final result = await ai.answer(question);
      expect(result.answer, 'Here is my own answer.', reason: question);
      expect(result.sources, isEmpty);
    }
    expect(requests, hasLength(3));
  });

  test('sends the earlier conversation with a follow-up question', () async {
    await service(answered).answer('And at night?', history: const [
      (isUser: true, text: 'Can I drink tea?'),
      (isUser: false, text: 'Yes, a little.'),
    ]);
    expect(jsonDecode(requests.single.body), {
      'question': 'And at night?',
      'history': [
        {'role': 'user', 'content': 'Can I drink tea?'},
        {'role': 'assistant', 'content': 'Yes, a little.'},
      ],
    });
  });

  test('shows the emergency message when the model reports urgency', () async {
    final result = await service({
      'status': 'urgent',
      'answer': '',
      'sourceIds': <String>[],
    }).answer('Something feels very wrong');

    expect(result.requiresUrgentCare, isTrue);
  });

  test('falls back to the knowledge base when the model fails', () async {
    const question = 'When should I start breastfeeding?';
    for (final ai in [
      service({'error': 'ai_unavailable'}, status: 503),
      service('not json'),
      service(answered, token: null),
    ]) {
      final result = await ai.answer(question);
      expect(result.isGrounded, isTrue);
      expect(result.answer, startsWith('${aiNotReached}Breastfeeding'));
    }
  });

  test('the Worker uses the same knowledge base as the app', () {
    final exported =
        jsonDecode(File('ai-worker/src/knowledge.json').readAsStringSync());
    expect(
      exported,
      [
        for (final e in MaternalKnowledge.entries)
          {'id': e['id'], 'topic': e['topic'], 'content': e['content']},
      ],
      reason: 'Run: dart run tool/export_knowledge.dart',
    );
  });
}

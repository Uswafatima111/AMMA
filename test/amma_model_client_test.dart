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

  test('never sends emergencies or personal readings to the model', () async {
    final ai = service(answered);
    final emergency = await ai.answer('I am bleeding a lot');
    final personal = await ai.answer('My BP is 150/95, what should I take?');

    expect(emergency.intent, AmmaIntent.emergency);
    expect(personal.intent, AmmaIntent.unsupported);
    expect(requests, isEmpty);
  });

  test('sends the user to an ASHA or doctor when the model is unsure', () async {
    final result = await service({
      'status': 'unsure',
      'answer': '',
      'sourceIds': <String>[],
    }).answer('Can I colour my hair?');

    expect(result.intent, AmmaIntent.unsupported);
    expect(result.answer, contains('ASHA or a doctor'));
  });

  test('shows the emergency message when the model reports urgency', () async {
    final result = await service({
      'status': 'urgent',
      'answer': '',
      'sourceIds': <String>[],
    }).answer('Something feels very wrong');

    expect(result.requiresUrgentCare, isTrue);
  });

  test('rejects an answer citing an unknown source', () async {
    final result = await service({
      ...answered,
      'sourceIds': ['made_up'],
    }).answer('Is chai okay with lunch?');

    expect(result.isGrounded, isFalse);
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
      expect(result.answer, startsWith('Breastfeeding'));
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

import 'dart:convert';
import 'dart:io';

import 'package:amma/ai/knowledge/maternal_knowledge.dart';

/// Copies the knowledge base into the AI Worker, so both use the same text.
/// Run after every edit: dart run tool/export_knowledge.dart
void main() {
  final entries = [
    for (final entry in MaternalKnowledge.entries)
      {
        'id': entry['id'],
        'topic': entry['topic'],
        'content': entry['content'],
      },
  ];
  File('ai-worker/src/knowledge.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(entries)}\n',
  );
}

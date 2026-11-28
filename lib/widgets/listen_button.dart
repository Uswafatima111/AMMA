import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/tts_service.dart';

/// Small speaker button. Tap to hear the text.
class ListenButton extends StatelessWidget {
  final String text;
  final String? kannadaText;
  final Color color;

  const ListenButton({
    super.key,
    required this.text,
    this.kannadaText,
    this.color = const Color(0xFF1B3A5C),
  });

  @override
  Widget build(BuildContext context) {
      return IconButton(
      tooltip: 'Listen',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      icon: Icon(Icons.volume_up_outlined, color: color, size: 22),
      onPressed: () =>
          TtsService.instance.speak(text, kannada: kannadaText),
    );
  }
}

/// A heading with a listen button beside it.
class HeadingWithListen extends StatelessWidget {
  final String text;
  final String? spokenText;
  final String? kannadaText;

  const HeadingWithListen({
    super.key,
    required this.text,
    this.spokenText,
    this.kannadaText,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.lora(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF12283F),
            ),
          ),
        ),
        ListenButton(text: spokenText ?? text, kannadaText: kannadaText),
      ],
    );
  }
}
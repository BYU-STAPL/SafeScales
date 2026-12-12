import '../models/question.dart';

/// Text read aloud for a question: the prompt, any background text, then the
/// lettered options. Shared by the pre-quiz, post-quiz, review set and reading
/// checkpoint screens so they all sound the same and their TTS progress bars
/// are computed from exactly the text that is spoken.
String buildQuestionSpeechText(Question question, {String? prefix}) {
  final buffer = StringBuffer();

  final lead = prefix?.trim();
  if (lead != null && lead.isNotEmpty) {
    buffer.write('$lead.\n\n');
  }

  buffer.write('Question: ${question.questionText}');
  if (question.text != null && question.text!.isNotEmpty) {
    buffer.write('. ${question.text}');
  }
  buffer.write('. Options: ');

  for (int i = 0; i < question.options.length; i++) {
    buffer.write('${optionLetter(i)}) ${question.options[i]}. ');
  }

  return buffer.toString();
}

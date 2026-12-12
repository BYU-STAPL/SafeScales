
/*
This file contains code for quiz and review questions and question sets
 */

import 'dart:convert';

enum ActivityType { preQuiz, postQuiz, review, reading }

class Question {
  final String id;
  final String? text; // Text is for extra information or background of a question
  final String questionText; // This is the actual question the user answers
  final List<String> options;
  final List<int> correctAnswerIndices;
  final bool isMultipleAnswer;
  final String explanation;
  // final List<String>? photos; // TODO: Do we need photos in questions?

  Question({
    required this.id,
    this.text,
    required this.questionText,
    required this.options,
    required this.correctAnswerIndices,
    required this.isMultipleAnswer,
    required this.explanation,
  });

  // Factory constructors for convenience
  factory Question.singleAnswer({
    required String id,
    String? text,
    required String questionText,
    required List<String> options,
    required int correctAnswerIndex,
    required String explanation,
  }) {
    return Question(
      id: id,
      text: text,
      questionText: questionText,
      options: options,
      correctAnswerIndices: [correctAnswerIndex],
      isMultipleAnswer: false,
      explanation: explanation,
    );
  }

  factory Question.multipleAnswer({
    required String id,
    String? text,
    required String questionText,
    required List<String> options,
    required List<int> correctAnswerIndices,
    required String explanation,
  }) {
    return Question(
      id: id,
      text: text,
      questionText: questionText,
      options: options,
      correctAnswerIndices: correctAnswerIndices,
      isMultipleAnswer: true,
      explanation: explanation,
    );
  }

  /// True when [selectedIndices] is exactly the set of correct indices.
  ///
  /// Order and duplicates are ignored, and any index (0 up to the option
  /// count) is supported, so this works for any number of options.
  bool isCorrect(List<int> selectedIndices) {
    final selected = selectedIndices.toSet();
    final correct = correctAnswerIndices.toSet();
    return selected.length == correct.length && selected.containsAll(correct);
  }

  /// Text for a set of selected or correct indices, in option order.
  String optionsText(Iterable<int> indices) {
    final sorted = indices.toSet().toList()..sort();
    return sorted
        .where((index) => index >= 0 && index < options.length)
        .map((index) => options[index])
        .join(', ');
  }

  String get correctAnswerLabel => optionsText(correctAnswerIndices);

  /// Authored explanation when present; otherwise a correct-answer fallback.
  String explanationForDisplay() {
    final authored = explanation.trim();
    if (authored.isNotEmpty) return authored;
    return 'Correct answer: $correctAnswerLabel';
  }
}

class QuestionSet {
  final String id;
  final String title;
  final String description;
  final ActivityType activityType;
  final String subject;
  final int passingScore;
  final bool showResults; // Show question set summary after completion
  final bool showCorrectAnswers; // Show answer immediately after answering a question
  final bool showExplanations; // Show explanation immediately after answering a question
  final bool allowRetakes;
  final List<Question> questions;

  QuestionSet({
    required this.id,
    required this.title,
    required this.description,
    required this.activityType,
    required this.subject,
    this.passingScore = 80,
    this.showResults = true,
    this.showExplanations = true,
    this.showCorrectAnswers = true,
    this.allowRetakes = true,
    required this.questions,
  });

  factory QuestionSet.preQuiz({
    required String id,
    required String title,
    required String description,
    required String subject,
    required List<Question> questions,
  }) {
    return QuestionSet(
      id: id,
      title: title,
      description: description,
      activityType: ActivityType.preQuiz,
      subject: subject,
      questions: questions,
      passingScore: 0,
      showResults: false,
      showCorrectAnswers: false,
      showExplanations: false,
      allowRetakes: false,
    );
  }

  factory QuestionSet.postQuiz({
    required String id,
    required String title,
    required String description,
    required String subject,
    required List<Question> questions,
  }) {
    return QuestionSet(
      id: id,
      title: title,
      description: description,
      activityType: ActivityType.postQuiz,
      subject: subject,
      questions: questions,
      passingScore: 80,
      showResults: true,
      showCorrectAnswers: false,
      showExplanations: false,
      allowRetakes: true,
    );
  }

  factory QuestionSet.review({
    required String id,
    required String title,
    required String description,
    required String subject,
    required List<Question> questions,
  }) {
    return QuestionSet(
      id: id,
      title: title,
      description: description,
      activityType: ActivityType.review,
      subject: subject,
      questions: questions,
      passingScore: 0,
      showResults: true,
      showCorrectAnswers: true,
      showExplanations: true,
      allowRetakes: true,
    );
  }

  QuestionSet reviewBatchForCompletionCount(int completedSetCount) {
    if (activityType != ActivityType.review) {
      throw ArgumentError.value(
        activityType,
        'activityType',
        'Only review question sets can be batched',
      );
    }
    if (questions.isEmpty) {
      throw StateError('Cannot select a batch from an empty question bank');
    }
    if (completedSetCount < 0) {
      throw ArgumentError.value(
        completedSetCount,
        'completedSetCount',
        'Must not be negative',
      );
    }

    final batch = selectReviewBatch(questions, completedSetCount);

    return QuestionSet(
      id: id,
      title: title,
      description: description,
      activityType: activityType,
      subject: subject,
      passingScore: passingScore,
      showResults: showResults,
      showCorrectAnswers: showCorrectAnswers,
      showExplanations: showExplanations,
      allowRetakes: allowRetakes,
      questions: batch,
    );
  }
}

/// Letter label for an option position: 0 -> A, 1 -> B, ... 7 -> H.
String optionLetter(int index) => String.fromCharCode(65 + index);

/// Parses one answer index from an int, num or numeric string such as "2".
int? parseAnswerIndex(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

/// Why [ParsedChoices.parse] rejected a question.
enum ChoicesError { noChoices, invalidAnswer }

class ChoicesFormatException implements Exception {
  final ChoicesError error;
  const ChoicesFormatException(this.error);

  @override
  String toString() => 'ChoicesFormatException($error)';
}

/// Options and correct answers read from dashboard question data.
///
/// `choices` may hold any number of entries. `answer` is a string (or int)
/// index into `choices` for a single-answer question, or a list of such
/// indices for a multiple-answer question. Blank choices are dropped and the
/// answer indices are remapped so they keep pointing at the same option text.
class ParsedChoices {
  final List<String> options;
  final List<int> correctIndices;
  final bool isMultipleAnswer;

  const ParsedChoices({
    required this.options,
    required this.correctIndices,
    required this.isMultipleAnswer,
  });

  /// Throws [ChoicesFormatException] when the data cannot make a valid
  /// question.
  factory ParsedChoices.parse(dynamic rawChoices, dynamic rawAnswer) {
    if (rawChoices is! List) {
      throw const ChoicesFormatException(ChoicesError.noChoices);
    }

    // Map each original position to its position after blank choices are
    // removed, so answer indices stay aligned with the option text.
    final options = <String>[];
    final newIndexByOriginal = <int, int>{};
    for (var i = 0; i < rawChoices.length; i++) {
      final text = rawChoices[i]?.toString() ?? '';
      if (text.trim().isEmpty) continue;
      newIndexByOriginal[i] = options.length;
      options.add(text);
    }
    if (options.isEmpty) {
      throw const ChoicesFormatException(ChoicesError.noChoices);
    }

    dynamic answer = rawAnswer;
    if (answer is String && answer.trimLeft().startsWith('[')) {
      try {
        answer = jsonDecode(answer);
      } catch (_) {
        throw const ChoicesFormatException(ChoicesError.invalidAnswer);
      }
    }

    final isMultiple = answer is List;
    final rawIndices = answer is List ? answer : [answer];
    final correct = <int>{};
    for (final raw in rawIndices) {
      final original = parseAnswerIndex(raw);
      final mapped = original == null ? null : newIndexByOriginal[original];
      if (mapped == null) {
        throw const ChoicesFormatException(ChoicesError.invalidAnswer);
      }
      correct.add(mapped);
    }
    if (correct.isEmpty) {
      throw const ChoicesFormatException(ChoicesError.invalidAnswer);
    }

    return ParsedChoices(
      options: options,
      correctIndices: (correct.toList()..sort()),
      isMultipleAnswer: isMultiple,
    );
  }
}

/// Number of questions in every review set.
const int kReviewSetLength = 5;

/// Deterministically selects one review set from a question [pool].
///
/// Rule: the pool is read as a circular list in its stored order. Review set
/// number `completedSetCount` (zero-based) starts at question index
/// `(completedSetCount * kReviewSetLength) % pool.length` and takes the next
/// [kReviewSetLength] questions, wrapping past the end of the pool back to its
/// start. A student therefore sees every question in the pool before any
/// question repeats, and each set is full-length whenever the pool has at
/// least [kReviewSetLength] questions. A smaller pool returns every question
/// once, in stored order. No randomness is involved: the same pool and
/// completion count always produce the same set.
List<Question> selectReviewBatch(List<Question> pool, int completedSetCount) {
  if (completedSetCount < 0) {
    throw ArgumentError.value(
      completedSetCount,
      'completedSetCount',
      'Must not be negative',
    );
  }
  if (pool.length <= kReviewSetLength) {
    return List<Question>.unmodifiable(pool);
  }

  final start = (completedSetCount * kReviewSetLength) % pool.length;
  return List<Question>.unmodifiable([
    for (var offset = 0; offset < kReviewSetLength; offset++)
      pool[(start + offset) % pool.length],
  ]);
}

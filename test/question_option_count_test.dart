import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/services/question_speech.dart';
import 'package:safe_scales/ui/widgets/post_quiz_summary.dart';
import 'package:safe_scales/ui/widgets/question_widget.dart';

const _counts = [2, 3, 4, 6, 8];

List<String> _choices(int count) =>
    List.generate(count, (i) => 'Option ${optionLetter(i)}');

Question _parsed(int count, dynamic answer) {
  final parsed = ParsedChoices.parse(_choices(count), answer);
  return Question(
    id: 'q$count',
    questionText: 'Question with $count options?',
    options: parsed.options,
    correctAnswerIndices: parsed.correctIndices,
    isMultipleAnswer: parsed.isMultipleAnswer,
    explanation: 'Because of option ${parsed.correctIndices.join(',')}.',
  );
}

void main() {
  group('ParsedChoices', () {
    for (final count in _counts) {
      test('single answer on the last of $count options', () {
        final parsed = ParsedChoices.parse(_choices(count), '${count - 1}');
        expect(parsed.options, hasLength(count));
        expect(parsed.correctIndices, [count - 1]);
        expect(parsed.isMultipleAnswer, isFalse);
      });
    }

    test('multiple answers use string indices and ignore order', () {
      final parsed = ParsedChoices.parse(_choices(8), ['7', '0', '3']);
      expect(parsed.correctIndices, [0, 3, 7]);
      expect(parsed.isMultipleAnswer, isTrue);
    });

    test('a one-element answer list is still multiple-answer', () {
      final parsed = ParsedChoices.parse(_choices(3), ['2']);
      expect(parsed.correctIndices, [2]);
      expect(parsed.isMultipleAnswer, isTrue);
    });

    test('accepts int answers and JSON encoded answer lists', () {
      expect(ParsedChoices.parse(_choices(4), 3).correctIndices, [3]);
      expect(
        ParsedChoices.parse(_choices(8), '["1","6"]').correctIndices,
        [1, 6],
      );
    });

    test('rejects out of range, missing and empty answers', () {
      for (final bad in <dynamic>['2', 2, null, 'x', -1, <String>[], ['0', '5']]) {
        expect(
          () => ParsedChoices.parse(_choices(2), bad),
          throwsA(isA<ChoicesFormatException>()),
          reason: 'answer $bad',
        );
      }
    });

    test('rejects missing or empty choices', () {
      expect(
        () => ParsedChoices.parse(null, '0'),
        throwsA(isA<ChoicesFormatException>()),
      );
      expect(
        () => ParsedChoices.parse(['', '  '], '0'),
        throwsA(isA<ChoicesFormatException>()),
      );
    });

    test('blank choices are dropped and the answer keeps its option text', () {
      final parsed = ParsedChoices.parse(['A', '', 'C', 'D'], ['2', '3']);
      expect(parsed.options, ['A', 'C', 'D']);
      expect(parsed.correctIndices, [1, 2]);

      expect(
        () => ParsedChoices.parse(['A', '', 'C'], '1'),
        throwsA(isA<ChoicesFormatException>()),
      );
    });
  });

  group('Question scoring', () {
    test('single answer is correct only for the exact index, up to 7', () {
      final question = _parsed(8, '7');
      expect(question.isCorrect([7]), isTrue);
      expect(question.isCorrect([6]), isFalse);
      expect(question.isCorrect([]), isFalse);
      expect(question.isCorrect([7, 6]), isFalse);
    });

    test('multiple answer compares sets and ignores order', () {
      final question = _parsed(6, ['5', '1', '2']);
      expect(question.isCorrect([2, 5, 1]), isTrue);
      expect(question.isCorrect([1, 2]), isFalse);
      expect(question.isCorrect([1, 2, 5, 0]), isFalse);
      expect(question.isCorrect([1, 2, 4]), isFalse);
    });

    test('labels and summaries are built from option text', () {
      final question = _parsed(8, ['0', '7']);
      expect(question.correctAnswerLabel, 'Option A, Option H');
      expect(question.optionsText([7, 3]), 'Option D, Option H');
      expect(question.optionsText([9]), '');
    });
  });

  test('speech text letters every option up to H', () {
    final text = buildQuestionSpeechText(_parsed(8, '0'));
    for (var i = 0; i < 8; i++) {
      expect(text, contains('${optionLetter(i)}) Option ${optionLetter(i)}.'));
    }
    expect(text, isNot(contains('I)')));

    final two = buildQuestionSpeechText(_parsed(2, '1'));
    expect(two, contains('B) Option B.'));
    expect(two, isNot(contains('C)')));
  });

  group('QuestionWidget', () {
    Future<List<int>> pumpHarness(
      WidgetTester tester,
      Question question, {
      Size size = const Size(360, 640),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder:
                  (context, setState) => QuestionWidget(
                    question: question,
                    selectedAnswers: selected,
                    onAnswerChanged: (answers) {
                      setState(() => selected = answers);
                    },
                    showCorrectAnswer: true,
                    showExplanation: true,
                    isResponseLocked: false,
                  ),
            ),
          ),
        ),
      );
      return selected;
    }

    for (final count in _counts) {
      testWidgets('renders and selects every one of $count options (single)', (
        tester,
      ) async {
        final question = _parsed(count, '${count - 1}');
        await pumpHarness(tester, question);

        for (var i = 0; i < count; i++) {
          final option = find.text('Option ${optionLetter(i)}');
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          expect(option, findsOneWidget);

          await tester.tap(option);
          await tester.pump();
          final widget = tester.widget<QuestionWidget>(
            find.byType(QuestionWidget),
          );
          expect(widget.selectedAnswers, [i]);
          expect(question.isCorrect(widget.selectedAnswers), i == count - 1);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('toggles any of $count options (multiple)', (tester) async {
        final correct = [for (var i = 0; i < count; i += 2) '$i'];
        final question = _parsed(count, correct);
        await pumpHarness(tester, question);

        for (var i = 0; i < count; i++) {
          final option = find.text('Option ${optionLetter(i)}');
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          await tester.tap(option);
          await tester.pump();
        }
        var widget = tester.widget<QuestionWidget>(find.byType(QuestionWidget));
        expect(widget.selectedAnswers, [for (var i = 0; i < count; i++) i]);
        expect(question.isCorrect(widget.selectedAnswers), isFalse);

        // Deselect the odd positions to leave exactly the correct set.
        for (var i = 1; i < count; i += 2) {
          final option = find.text('Option ${optionLetter(i)}');
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          await tester.tap(option);
          await tester.pump();
        }
        widget = tester.widget<QuestionWidget>(find.byType(QuestionWidget));
        expect(question.isCorrect(widget.selectedAnswers), isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('long option text and 8 options scroll without overflow', (
      tester,
    ) async {
      final longText = 'A very long option that wraps over many lines. ' * 6;
      final question = Question.multipleAnswer(
        id: 'long',
        questionText: 'Pick the right ones?',
        options: List.generate(8, (i) => '$i $longText'),
        correctAnswerIndices: const [0, 7],
        explanation: 'Because.',
      );
      await pumpHarness(tester, question, size: const Size(320, 480));

      expect(find.byType(Scrollable), findsWidgets);
      final last = find.textContaining('7 A very long option');
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(last, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final count in [2, 3]) {
      testWidgets('shows the explanation for a locked $count option question', (
        tester,
      ) async {
        final question = _parsed(count, '${count - 1}');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: QuestionWidget(
                question: question,
                selectedAnswers: const [0],
                onAnswerChanged: (_) {},
                showCorrectAnswer: true,
                showExplanation: true,
                isResponseLocked: true,
              ),
            ),
          ),
        );
        expect(find.text('Explanation:'), findsOneWidget);
        expect(find.textContaining('Because of option'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('post-quiz summary handles 2, 3 and 8 option answers', (
    tester,
  ) async {
    final questions = [
      _parsed(2, '1'),
      _parsed(3, ['0', '2']),
      _parsed(8, '7'),
    ];
    final set = QuestionSet.postQuiz(
      id: 'post',
      title: 'Post',
      description: '',
      subject: '',
      questions: questions,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PostQuizSummary(
              questionSet: set,
              userAnswers: const [
                [0],
                [2, 0],
                [6],
              ],
            ),
          ),
        ),
      ),
    );

    // Q2 is answered correctly in a different order; Q1 and Q3 are missed.
    expect(
      find.textContaining('Your Answer', findRichText: true),
      findsNWidgets(2),
    );
    expect(
      find.textContaining('Option H', findRichText: true),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}

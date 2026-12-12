import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/ui/widgets/answer_feedback.dart';
import 'package:safe_scales/ui/widgets/post_quiz_summary.dart';
import 'package:safe_scales/ui/widgets/progress_bar.dart';
import 'package:safe_scales/ui/widgets/question_widget.dart';

void main() {
  const explanation = 'This is why the answer is correct.';

  Question question(String id) => Question.singleAnswer(
    id: id,
    questionText: 'Question $id?',
    options: const ['Correct', 'Incorrect'],
    correctAnswerIndex: 0,
    explanation: explanation,
  );

  testWidgets('question widget hides explanations when disabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestionWidget(
            question: question('pre'),
            selectedAnswers: const [0],
            onAnswerChanged: (_) {},
            showCorrectAnswer: false,
            showExplanation: false,
            isResponseLocked: true,
          ),
        ),
      ),
    );

    expect(find.text(explanation), findsNothing);
    expect(find.text('Explanation:'), findsNothing);
  });

  testWidgets('post-quiz summary shows explanations after submission', (
    tester,
  ) async {
    final questionSet = QuestionSet.postQuiz(
      id: 'post',
      title: 'Post-quiz',
      description: '',
      subject: '',
      questions: [question('one'), question('two')],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PostQuizSummary(
              questionSet: questionSet,
              userAnswers: const [
                [0],
                [1],
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Explanation:'), findsNWidgets(2));
    expect(find.text(explanation), findsNWidgets(2));
  });

  testWidgets('review feedback includes the explanation for either result', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const ReviewAnswerFeedback(
                isCorrect: true,
                explanation: explanation,
              ),
              const ReviewAnswerFeedback(
                isCorrect: false,
                explanation: explanation,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Correct!'), findsOneWidget);
    expect(find.text('Incorrect, try again.'), findsOneWidget);
    expect(find.text(explanation), findsNWidgets(2));
  });

  testWidgets('question widget shows correct-answer fallback explanation', (
    tester,
  ) async {
    final blankExplanationQuestion = Question.singleAnswer(
      id: 'blank',
      questionText: 'Question blank?',
      options: const ['Correct', 'Incorrect'],
      correctAnswerIndex: 0,
      explanation: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestionWidget(
            question: blankExplanationQuestion,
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
    expect(find.text('Correct answer: Correct'), findsOneWidget);
  });

  testWidgets(
    'post-quiz summary uses correct-answer fallback when explanation empty',
    (tester) async {
      final questionSet = QuestionSet.postQuiz(
        id: 'post',
        title: 'Post-quiz',
        description: '',
        subject: '',
        questions: [
          Question.singleAnswer(
            id: 'empty',
            questionText: 'Question empty?',
            options: const ['Yes', 'No'],
            correctAnswerIndex: 0,
            explanation: '',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PostQuizSummary(
                questionSet: questionSet,
                userAnswers: const [
                  [1],
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Explanation:'), findsOneWidget);
      expect(find.text('Correct answer: Yes'), findsOneWidget);
    },
  );

  testWidgets(
    'checkpoint-style question scrolls without overflow on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final longQuestion = Question.singleAnswer(
        id: 'long',
        questionText: 'A long checkpoint question? ' * 6,
        options: List.generate(5, (i) => 'Option $i ' * 8),
        correctAnswerIndex: 0,
        explanation: explanation,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 30),
                    child: QuestionWidget(
                      question: longQuestion,
                      selectedAnswers: const [0],
                      onAnswerChanged: (_) {},
                      showCorrectAnswer: true,
                      showExplanation: true,
                      isResponseLocked: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    },
  );

  testWidgets('reading progress bar renders completed checkpoint marker', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingProgressBar(
            progress: 0.5,
            currentSlideIndex: 1,
            slideLength: 4,
            checkpointIndices: const [1, 3],
            completedCheckpoints: const {1},
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('2 of 4 pages'), findsOneWidget);
  });
}

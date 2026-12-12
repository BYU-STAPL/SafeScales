import 'package:flutter_test/flutter_test.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/repositories/course_repository.dart';
import 'package:safe_scales/services/course_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final questions = List.generate(
    15,
    (index) => {
      'question': 'Question $index?',
      'choices': ['Yes', 'No'],
      'answer': 0,
      'explanation': 'Explanation $index',
    },
  );

  test('loads the full review question bank in its persisted order', () async {
    final service = CourseService(
      repository: _InMemoryCourseRepository([
        _module(reviewSetQuestions: questions),
      ]),
    );

    final lessons = await service.getLessonsForClass('class-1');
    final review = lessons['module-1']!.review!;

    expect(review.questions, hasLength(15));
    expect(
      review.questions.map((question) => question.questionText),
      List.generate(15, (index) => 'Question $index?'),
    );
    expect(review.showResults, isFalse);
    expect(review.showCorrectAnswers, isTrue);
    expect(review.showExplanations, isTrue);
  });

  test(
    'selects consecutive five-question batches and cycles to the start',
    () async {
      final service = CourseService(
        repository: _InMemoryCourseRepository([
          _module(reviewSetQuestions: questions),
        ]),
      );
      final lessons = await service.getLessonsForClass('class-1');
      final bank = lessons['module-1']!.review!;

      for (var completedSets = 0; completedSets < 4; completedSets++) {
        final batch = bank.reviewBatchForCompletionCount(completedSets);
        final batchStart = (completedSets % 3) * 5;
        expect(
          batch.questions.map((question) => question.questionText),
          List.generate(5, (index) => 'Question ${batchStart + index}?'),
        );
      }
    },
  );

  group('review batch selection', () {
    List<Question> pool(int size) => List.generate(
      size,
      (index) => Question.singleAnswer(
        id: 'question-$index',
        questionText: 'Question $index?',
        options: const ['Yes', 'No'],
        correctAnswerIndex: 0,
        explanation: '',
      ),
    );

    List<String> ids(List<Question> batch) =>
        batch.map((question) => question.id).toList();

    List<String> expectedIds(Iterable<int> indexes) =>
        indexes.map((index) => 'question-$index').toList();

    QuestionSet bank(int size) => QuestionSet.review(
      id: 'rev_module-1',
      title: 'Module 1 Review',
      description: 'Review',
      subject: 'General',
      questions: pool(size),
    );

    test('review set length is five', () {
      expect(kReviewSetLength, 5);
    });

    test('tops up the final batch from the start of the pool', () {
      final questions = bank(12);

      expect(
        ids(questions.reviewBatchForCompletionCount(0).questions),
        expectedIds([0, 1, 2, 3, 4]),
      );
      expect(
        ids(questions.reviewBatchForCompletionCount(1).questions),
        expectedIds([5, 6, 7, 8, 9]),
      );
      expect(
        ids(questions.reviewBatchForCompletionCount(2).questions),
        expectedIds([10, 11, 0, 1, 2]),
      );
      expect(
        ids(questions.reviewBatchForCompletionCount(3).questions),
        expectedIds([3, 4, 5, 6, 7]),
      );
    });

    test('every set has exactly five distinct questions for pools of 5+', () {
      for (var size = 5; size <= 23; size++) {
        for (var completed = 0; completed < size * 2; completed++) {
          final batch = selectReviewBatch(pool(size), completed);
          expect(batch, hasLength(kReviewSetLength));
          expect(ids(batch).toSet(), hasLength(kReviewSetLength));
        }
      }
    });

    test('shows every question before any question repeats', () {
      for (final size in [5, 6, 7, 12, 15, 17]) {
        final setsToCoverPool = size ~/ _gcd(size, kReviewSetLength);
        final seenIds = <String>[];
        for (var completed = 0; completed < setsToCoverPool; completed++) {
          seenIds.addAll(ids(selectReviewBatch(pool(size), completed)));
        }
        expect(seenIds.toSet(), hasLength(size));
      }
    });

    test('is deterministic and does not reorder the pool', () {
      final questions = pool(17);
      for (var completed = 0; completed < 10; completed++) {
        final first = ids(selectReviewBatch(questions, completed));
        final second = ids(selectReviewBatch(questions, completed));
        expect(second, first);
      }
      expect(ids(questions), expectedIds(List.generate(17, (i) => i)));
    });

    test('uses every available question when the pool is smaller than five', () {
      for (var size = 1; size < kReviewSetLength; size++) {
        for (var completed = 0; completed < 8; completed++) {
          expect(
            ids(selectReviewBatch(pool(size), completed)),
            expectedIds(List.generate(size, (i) => i)),
          );
        }
      }
    });

    test('an empty pool yields an empty selection', () {
      expect(selectReviewBatch(const [], 3), isEmpty);
    });

    test('exactly five questions returns the same set every time', () {
      for (var completed = 0; completed < 4; completed++) {
        expect(
          ids(selectReviewBatch(pool(5), completed)),
          expectedIds([0, 1, 2, 3, 4]),
        );
      }
    });

    test('rejects a negative completion count', () {
      expect(() => selectReviewBatch(pool(8), -1), throwsArgumentError);
    });
  });

  test(
    'falls back to revision_questions when no saved review_sets row exists',
    () async {
      final service = CourseService(
        repository: _InMemoryCourseRepository([
          _module(
            reviewSetQuestions: null,
            revisionQuestions: {'questions': questions},
          ),
        ]),
      );

      final lessons = await service.getLessonsForClass('class-1');

      expect(lessons['module-1']!.review!.questions, hasLength(15));
    },
  );

  test(
    'keeps banks with fewer than five questions and uses all of them',
    () async {
      final service = CourseService(
        repository: _InMemoryCourseRepository([
          _module(reviewSetQuestions: questions.take(4).toList()),
        ]),
      );

      final lessons = await service.getLessonsForClass('class-1');
      final bank = lessons['module-1']!.review!;

      expect(bank.questions, hasLength(4));
      expect(bank.reviewBatchForCompletionCount(7).questions, hasLength(4));
    },
  );

  test('omits an empty review bank instead of failing', () async {
    final service = CourseService(
      repository: _InMemoryCourseRepository([
        _module(reviewSetQuestions: <dynamic>[]),
      ]),
    );

    final lessons = await service.getLessonsForClass('class-1');

    expect(lessons['module-1']!.review!.questions, isEmpty);
  });
}

int _gcd(int a, int b) => b == 0 ? a : _gcd(b, a % b);

Map<String, dynamic> _module({
  required dynamic reviewSetQuestions,
  dynamic revisionQuestions,
}) => {
  'id': 'module-1',
  'title': 'Module 1',
  'pre_quiz': {'questions': <dynamic>[]},
  'post_quiz': {'questions': <dynamic>[]},
  'minimum_passing_grade': 80,
  'revision': {'slides': <dynamic>[]},
  'revision_questions': revisionQuestions,
  'review_set_questions': reviewSetQuestions,
};

class _InMemoryCourseRepository extends CourseRepository {
  _InMemoryCourseRepository(this.modules)
    : super(supabase: SupabaseClient('http://localhost:54321', 'test-key'));

  final List<Map<String, dynamic>> modules;

  @override
  Future<List<Map<String, dynamic>>> getClassModules(String classId) async =>
      modules;
}

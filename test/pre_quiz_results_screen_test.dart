import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/models/dragon.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/providers/course_provider.dart';
import 'package:safe_scales/providers/dragon_provider.dart';
import 'package:safe_scales/ui/screens/pre_quiz/pre_quiz_results_screen.dart';
import 'package:safe_scales/ui/widgets/dragon_image_widget.dart';

const _eggAsset = 'assets/images/other/egg.png';
const _babyAsset = 'assets/images/other/teen.png';

class _FakeDragonProvider extends ChangeNotifier implements DragonProvider {
  _FakeDragonProvider({this.dragon});

  final Dragon? dragon;
  final List<String> requestedPhases = [];
  final List<String> updatedLessons = [];
  final List<String> namedDragons = [];

  @override
  int get maxNameLength => 10;

  @override
  String? get error => null;

  @override
  Dragon? getDragonByModuleId(String moduleId) =>
      dragon != null && dragon!.moduleId == moduleId ? dragon : null;

  @override
  Dragon? getDragonById(String dragonId) =>
      dragon != null && dragon!.id == dragonId ? dragon : null;

  // The student's unlocked phases have not refreshed yet: only the egg.
  @override
  String getDragonHighestPhase(String dragonId) => 'egg';

  @override
  String getUserPreferredPhase(String dragonId) => 'egg';

  @override
  String getDragonImageUrl(String dragonId, {String? forPhase}) {
    requestedPhases.add(forPhase ?? '');
    return dragon?.phaseImages[forPhase] ?? '';
  }

  // No animated GIF in tests: the static stage image is displayed.
  @override
  String getDragonGifUrl(String dragonId, {String? forPhase}) => '';

  @override
  Future<void> updateDragonPhases(String lessonId) async {
    updatedLessons.add(lessonId);
  }

  @override
  Future<void> updateDragonName(String dragonId, String newName) async {
    namedDragons.add('$dragonId:$newName');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCourseProvider extends ChangeNotifier implements CourseProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Dragon _dragon() => Dragon(
  id: 'dragon-1',
  speciesName: 'Test',
  moduleId: 'lesson-1',
  preferredEnvironment: 'forest',
  favoriteItem: 'ball',
  name: 'Unnamed',
  phaseImages: const {'egg': _eggAsset, 'stage1': _babyAsset},
  phaseOrder: const ['egg', 'stage1', 'stage2', 'final'],
);

QuestionSet _questionSet() => QuestionSet.preQuiz(
  id: 'lesson-1_pre',
  title: 'Survey',
  description: '',
  subject: '',
  questions: const [],
);

class _Host extends StatelessWidget {
  const _Host({required this.onResult});

  final void Function(bool?) onResult;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final result = await Navigator.push<bool>(
              context,
              MaterialPageRoute(
                builder:
                    (_) => PreQuizResultScreen(
                      moduleId: 'lesson-1',
                      questionSet: _questionSet(),
                      score: 50,
                      correctAnswers: 1,
                      totalQuestions: 2,
                      userAnswers: const [
                        [0],
                        [1],
                      ],
                    ),
              ),
            );
            onResult(result);
          },
          child: const Text('open results'),
        ),
      ),
    );
  }
}

Future<void> _openResults(
  WidgetTester tester,
  _FakeDragonProvider dragonProvider,
  void Function(bool?) onResult,
) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<DragonProvider>.value(value: dragonProvider),
        ChangeNotifierProvider<CourseProvider>.value(
          value: _FakeCourseProvider(),
        ),
      ],
      child: MaterialApp(home: _Host(onResult: onResult)),
    ),
  );

  await tester.tap(find.text('open results'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the baby dragon image even before phases refresh', (
    tester,
  ) async {
    final provider = _FakeDragonProvider(dragon: _dragon());
    await _openResults(tester, provider, (_) {});

    expect(find.byType(DragonImageWidget), findsOneWidget);
    expect(provider.requestedPhases, contains('stage1'));

    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(DragonImageWidget),
        matching: find.byType(Image),
      ),
    );
    expect((image.image as AssetImage).assetName, _babyAsset);

    // The newly unlocked phase is persisted for the rest of the app.
    expect(provider.updatedLessons, contains('lesson-1'));
  });

  testWidgets('falls back to the placeholder when the dragon is missing', (
    tester,
  ) async {
    final provider = _FakeDragonProvider();
    await _openResults(tester, provider, (_) {});

    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(DragonImageWidget),
        matching: find.byType(Image),
      ),
    );
    expect(
      (image.image as AssetImage).assetName,
      'assets/images/other/QuestionMark.png',
    );
  });

  testWidgets('go to lesson pops the results screen with true', (
    tester,
  ) async {
    final provider = _FakeDragonProvider(dragon: _dragon());
    bool? result;
    var resultReceived = false;
    await _openResults(tester, provider, (value) {
      result = value;
      resultReceived = true;
    });

    await tester.tap(find.text('GO TO LESSON'));
    await tester.pumpAndSettle();

    expect(resultReceived, isTrue);
    expect(result, isTrue);
    expect(find.byType(PreQuizResultScreen), findsNothing);
  });

  testWidgets('go to lesson saves a typed dragon name before leaving', (
    tester,
  ) async {
    final provider = _FakeDragonProvider(dragon: _dragon());
    bool? result;
    await _openResults(tester, provider, (value) => result = value);

    await tester.enterText(find.byType(TextField), 'Ember');
    await tester.tap(find.text('GO TO LESSON'));
    await tester.pumpAndSettle();

    expect(provider.namedDragons, ['dragon-1:Ember']);
    expect(result, isTrue);
  });
}

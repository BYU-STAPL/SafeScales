import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/providers/theme_provider.dart';
import 'package:safe_scales/services/question_speech.dart';
import 'package:safe_scales/services/tts_service.dart';
import 'package:safe_scales/services/user_state_service.dart';
import 'package:safe_scales/ui/widgets/voice_button.dart';

/// Fake native side of flutter_tts: records every call and lets tests push
/// engine events (completion, error) back into the plugin.
class _FakeTtsEngine {
  final List<MethodCall> calls = [];
  bool failSpeak = false;

  Future<Object?> handle(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'getVoices':
        return <Map<String, String>>[
          {
            'name': 'en-us-x-net',
            'locale': 'en-US',
            'network_required': '1',
            'features': '',
          },
          {
            'name': 'en-us-x-local',
            'locale': 'en-US',
            'network_required': '0',
            'features': '',
          },
          {
            'name': 'fr-fr-x-local',
            'locale': 'fr-FR',
            'network_required': '0',
            'features': '',
          },
        ];
      case 'getLanguages':
        return <String>['en-US'];
      case 'speak':
        if (failSpeak) throw PlatformException(code: 'speak_failed');
        return 1;
      default:
        return 1;
    }
  }

  List<String> get spoken =>
      calls
          .where((c) => c.method == 'speak')
          .map((c) => (c.arguments as String))
          .toList();

  int count(String method) => calls.where((c) => c.method == method).length;

  Future<void> emit(String method, [Object? arguments = true]) async {
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall(method, arguments),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage('flutter_tts', data, (_) {});
  }
}

extension on WidgetTester {
  /// Platform channel replies need the real event loop, which testWidgets'
  /// fake clock does not run, so alternate real delays with frame pumps.
  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await pump(const Duration(milliseconds: 20));
    }
  }
}

class _Harness extends StatefulWidget {
  final String initialText;
  const _Harness({required this.initialText});

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late String text = widget.initialText;
  bool showButton = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (showButton)
            VoiceButton(text: text, margin: EdgeInsets.zero, size: 40),
          TextButton(
            onPressed: () => setState(() => text = 'Different question text'),
            child: const Text('next'),
          ),
          TextButton(
            onPressed: () => setState(() => showButton = false),
            child: const Text('leave'),
          ),
        ],
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeTtsEngine engine;

  setUp(() {
    engine = _FakeTtsEngine();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          engine.handle,
        );
  });

  tearDown(() async {
    await TtsService().stop();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
  });

  Future<void> pumpHarness(WidgetTester tester, String text) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeNotifier>(
        create: (_) => ThemeNotifier(userStateService: UserStateService()),
        child: MaterialApp(home: _Harness(initialText: text)),
      ),
    );
    await tester.settle();
  }

  Finder icon(IconData data) =>
      find.byWidgetPredicate((w) => w is FaIcon && w.icon == data);

  group('TtsService', () {
    test('speak sends cleaned text once and stop resets state', () async {
      final tts = TtsService();
      await tts.speak('**Hello** world', pageIndex: 2);

      expect(engine.spoken, ['Hello world']);
      expect(tts.state, TtsState.playing);
      expect(tts.currentPageIndex, 2);
      expect(tts.sourceText, '**Hello** world');

      await tts.stop();
      expect(tts.state, TtsState.stopped);
      expect(tts.sourceText, isNull);
    });

    test('a new speak replaces the old one instead of overlapping', () async {
      final tts = TtsService();
      await tts.speak('First text');
      await tts.speak('Second text');

      expect(engine.spoken, ['First text', 'Second text']);
      // Each speak stops whatever was playing first.
      expect(engine.count('stop') >= 2, isTrue);
      expect(tts.sourceText, 'Second text');
      expect(tts.state, TtsState.playing);
    });

    test('rapid taps only start the latest request', () async {
      final tts = TtsService();
      final a = tts.speak('Alpha');
      final b = tts.speak('Beta');
      await Future.wait([a, b]);

      expect(engine.spoken.last, 'Beta');
      expect(tts.sourceText, 'Beta');
    });

    test('markup-only text is not sent to the engine', () async {
      final tts = TtsService();
      await tts.speak('![image](http://example.com/a.png)');

      expect(engine.spoken, isEmpty);
      expect(tts.state, TtsState.stopped);
    });

    test('engine completion returns to stopped', () async {
      final tts = TtsService();
      await tts.speak('Some text');
      await engine.emit('speak.onComplete');

      expect(tts.state, TtsState.stopped);
      expect(tts.sourceText, isNull);
    });

    test('same speed re-applied does not interrupt speech', () async {
      final tts = TtsService();
      await tts.setSpeechRate(1.5);
      await tts.speak('Keep talking');
      final stopsBefore = engine.count('stop');

      await tts.setSpeechRate(1.5);

      expect(tts.state, TtsState.playing);
      expect(engine.count('stop'), stopsBefore);
    });

    test('speed change restarts speech and keeps ownership and page', () async {
      final tts = TtsService();
      await tts.setSpeechRate(1.0);
      await tts.speak('Some **text**', pageIndex: 4);

      await tts.setSpeechRate(1.5);

      expect(tts.state, TtsState.playing);
      expect(tts.currentPageIndex, 4);
      expect(tts.sourceText, 'Some **text**');
      await tts.setSpeechRate(1.0);
    });

    test('voice selection skips network-only and non-English voices', () async {
      final tts = TtsService();
      await tts.initialize();
      final voiceCalls = engine.calls.where((c) => c.method == 'setVoice');
      for (final call in voiceCalls) {
        final voice = Map<String, dynamic>.from(call.arguments as Map);
        expect(voice['name'], 'en-us-x-local');
      }
    });

    test('engine failure stops playback and bumps errorCount', () async {
      final tts = TtsService();
      final before = tts.errorCount;
      engine.failSpeak = true;
      await tts.speak('Will fail');
      await Future<void>.delayed(Duration.zero);

      expect(tts.state, TtsState.stopped);
      expect(tts.errorCount, greaterThan(before));
    });
  });

  group('buildQuestionSpeechText', () {
    test('reads question, background text and lettered options', () {
      final question = Question.singleAnswer(
        id: 'q1',
        questionText: 'Which is right?',
        text: 'Some background',
        options: const ['One', 'Two'],
        correctAnswerIndex: 0,
        explanation: '',
      );
      final text = buildQuestionSpeechText(question);
      expect(text, contains('Question: Which is right?'));
      expect(text, contains('Some background'));
      expect(text, contains('A) One.'));
      expect(text, contains('B) Two.'));
    });
  });

  group('VoiceButton', () {
    testWidgets('toggles play, pause, resume and stop', (tester) async {
      await pumpHarness(tester, 'Read this page out loud');

      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      expect(engine.spoken, ['Read this page out loud']);
      expect(icon(FontAwesomeIcons.pause), findsOneWidget);
      expect(icon(FontAwesomeIcons.stop), findsOneWidget);

      await tester.tap(icon(FontAwesomeIcons.pause));
      await tester.settle();
      expect(engine.count('pause'), 1);
      expect(icon(FontAwesomeIcons.play), findsOneWidget);

      await tester.tap(icon(FontAwesomeIcons.play));
      await tester.settle();
      expect(icon(FontAwesomeIcons.pause), findsOneWidget);

      await tester.tap(icon(FontAwesomeIcons.stop));
      await tester.settle();
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
      expect(icon(FontAwesomeIcons.stop), findsNothing);
    });

    testWidgets('returns to idle when speech completes', (tester) async {
      await pumpHarness(tester, 'Short text');

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      expect(icon(FontAwesomeIcons.pause), findsOneWidget);

      await tester.runAsync(() => engine.emit('speak.onComplete'));
      await tester.settle();
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
    });

    testWidgets('stops speech when the text changes (next question)', (
      tester,
    ) async {
      await pumpHarness(tester, 'Question one');

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      expect(TtsService().isPlaying, isTrue);

      await tester.tap(find.text('next'));
      await tester.settle();

      expect(TtsService().isStopped, isTrue);
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
    });

    testWidgets('stops speech when the button leaves the tree', (tester) async {
      await pumpHarness(tester, 'Page one');

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      expect(TtsService().isPlaying, isTrue);

      await tester.tap(find.text('leave'));
      await tester.settle();

      expect(TtsService().isStopped, isTrue);
    });

    testWidgets('does not claim speech that belongs to another text', (
      tester,
    ) async {
      await pumpHarness(tester, 'Mine');
      await tester.runAsync(() => TtsService().speak('Somebody else'));
      await tester.settle();

      // Another source is playing, so this button still offers "read aloud".
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
      expect(icon(FontAwesomeIcons.pause), findsNothing);

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      expect(engine.spoken.last, 'Mine');
      expect(icon(FontAwesomeIcons.pause), findsOneWidget);
    });

    testWidgets('is disabled when there is nothing to read', (tester) async {
      await pumpHarness(tester, '   ');

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();

      expect(engine.spoken, isEmpty);
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
    });

    testWidgets('main button has a 48px touch target even at size 40', (
      tester,
    ) async {
      await pumpHarness(tester, 'Touch target');

      final size = tester.getSize(
        find.ancestor(
          of: icon(FontAwesomeIcons.volumeHigh),
          matching: find.byType(InkWell),
        ),
      );
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('shows a message when the engine reports an error', (
      tester,
    ) async {
      await pumpHarness(tester, 'Will fail');

      await tester.tap(icon(FontAwesomeIcons.volumeHigh));
      await tester.settle();
      await tester.runAsync(
        () => engine.emit('speak.onError', 'engine unavailable'),
      );
      await tester.settle();

      expect(find.textContaining('not available'), findsOneWidget);
      expect(icon(FontAwesomeIcons.volumeHigh), findsOneWidget);
    });
  });
}

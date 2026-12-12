import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter/foundation.dart';
import 'tts_speech_rate.dart';

enum TtsState { playing, paused, stopped }

class TtsService extends ChangeNotifier {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  final FlutterTts _flutterTts = FlutterTts();
  TtsState _state = TtsState.stopped;
  String? _currentText;
  String? _originalText; // Store original text before cleaning
  int? _currentPageIndex;
  /// UI multiplier (see [TtsSpeechRate.options]); mapped to the engine rate by
  /// [TtsSpeechRate.toEngineRate].
  double _currentSpeechRate = TtsSpeechRate.defaultOption;

  // Word position tracking for scrubbing
  int? _currentWordStart;
  int? _currentWordEnd;
  Set<int> _wordsRead =
      {}; // Track read word positions (character indices in clean text)
  int _seekOffset = 0; // Offset when seeking to a position
  bool _isSeeking = false; // True during seek (keeps progress bar visible)
  void Function(int? start, int? end)? onPositionChanged;

  // Raw text of the current read-aloud request, kept across seeks and speed
  // restarts so a VoiceButton can tell whether the active speech is its own.
  String? _sourceText;
  // Incremented by every speak/stop so a stale async speak() can bail out
  // instead of overlapping with a newer request.
  int _speakToken = 0;
  Future<void>? _initFuture;
  int _errorCount = 0;

  // Getters
  /// Raw text most recently passed to [speak] by a caller (null when stopped).
  String? get sourceText => _sourceText;

  /// Increments whenever the engine reports an error or speaking fails.
  int get errorCount => _errorCount;
  TtsState get state => _state;
  bool get isSeeking => _isSeeking;
  String? get currentText => _currentText;
  String? get originalText => _originalText;
  int? get currentPageIndex => _currentPageIndex;
  int? get currentWordStart => _currentWordStart;
  int? get currentWordEnd => _currentWordEnd;
  Set<int> get wordsRead => _wordsRead;
  bool get isPlaying => _state == TtsState.playing;
  bool get isPaused => _state == TtsState.paused;
  bool get isStopped => _state == TtsState.stopped;

  /// Safe to call from every screen: the engine is configured only once and
  /// concurrent callers share the same future.
  Future<void> initialize() => _initFuture ??= _initializeEngine();

  Future<void> _initializeEngine() async {
    try {
      // Android: make stop() clear the plugin's "speaking" flag immediately.
      // Without this a speak() right after stop() is silently dropped until
      // the engine's async onStop callback arrives.
      // These are optional platform tweaks; a failure must not prevent the
      // handlers below from being registered.
      try {
        await _flutterTts.awaitSpeakCompletion(true);

        // iOS: play through the speaker even with the silent switch on.
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          await _flutterTts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playback,
            [
              IosTextToSpeechAudioCategoryOptions.allowBluetooth,
              IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
              IosTextToSpeechAudioCategoryOptions.mixWithOthers,
            ],
            IosTextToSpeechAudioMode.spokenAudio,
          );
        }
      } catch (e) {
        debugPrint('TTS platform setup skipped: $e');
      }

      // Set language
      await _flutterTts.setLanguage("en-US");

      // Note: Speech rate will be set by VoiceButton to respect global speed settings

      // Set volume (0.0 to 1.0)
      await _flutterTts.setVolume(0.9);

      // Set pitch closer to natural human voice
      await _flutterTts.setPitch(0.95);

      // Set up completion handler
      _flutterTts.setCompletionHandler(() {
        _state = TtsState.stopped;
        _currentText = null;
        _originalText = null;
        _sourceText = null;
        _currentPageIndex = null;
        _currentWordStart = null;
        _currentWordEnd = null;
        _seekOffset = 0;
        onPositionChanged?.call(null, null);
        notifyListeners();
      });

      // Set up error handler
      _flutterTts.setErrorHandler((msg) {
        debugPrint('TTS Error: $msg');
        _state = TtsState.stopped;
        _currentText = null;
        _originalText = null;
        _sourceText = null;
        _currentPageIndex = null;
        _errorCount++;
        notifyListeners();
      });

      // Set up pause handler
      _flutterTts.setPauseHandler(() {
        _state = TtsState.paused;
        notifyListeners();
      });

      // Set up continue handler
      _flutterTts.setContinueHandler(() {
        _state = TtsState.playing;
        notifyListeners();
      });

      // Set up progress handler for word-level tracking
      _setupProgressHandler();

      // Apply enhanced speech settings for more natural voice
      await setEnhancedSpeechSettings();
    } catch (e) {
      debugPrint('Error initializing TTS: $e');
    }
  }

  Future<void> speak(String text, {int? pageIndex, int? seekOffset}) async {
    try {
      // Engine must be configured (handlers, language, voice) before speaking.
      await initialize();

      // A seek keeps the original request as the source of this speech.
      final isSeek = seekOffset != null && seekOffset > 0;
      final source = isSeek ? (_sourceText ?? text) : text;

      // Stop any current speech
      await stop();
      final token = ++_speakToken;

      // Ensure speech rate is applied before speaking
      await _flutterTts.setSpeechRate(_toEngineRate(_currentSpeechRate));

      // Clean and enhance the text for more natural speech
      String cleanText = _enhanceTextForNaturalSpeech(text);
      if (cleanText.isEmpty) {
        return;
      }

      // Another speak() or stop() arrived while we were awaiting the engine.
      if (token != _speakToken) return;

      // Store original text for position mapping (the full request, even when
      // seeking, so repeated seeks keep using absolute positions).
      _originalText = isSeek ? source : text;
      _sourceText = source;

      // Reset position tracking
      _currentWordStart = null;
      _currentWordEnd = null;
      _seekOffset = seekOffset ?? 0;

      // If seeking, reset wordsRead after the seek position
      if (seekOffset != null && seekOffset > 0) {
        _wordsRead.removeWhere((pos) => pos >= seekOffset);
      } else {
        _wordsRead.clear();
      }

      _currentText = cleanText;
      _currentPageIndex = pageIndex;
      _state = TtsState.playing;
      notifyListeners();

      // With awaitSpeakCompletion(true) the plugin only resolves this future
      // when speech ends (or is stopped), so do not block callers on it.
      unawaited(
        _flutterTts.speak(cleanText).catchError((Object e) {
          if (token == _speakToken) _handleSpeakFailure(e);
          return null;
        }),
      );
    } catch (e) {
      _handleSpeakFailure(e);
    }
  }

  void _handleSpeakFailure(Object error) {
    debugPrint('Error speaking text: $error');
    _state = TtsState.stopped;
    _currentText = null;
    _originalText = null;
    _sourceText = null;
    _currentPageIndex = null;
    _errorCount++;
    notifyListeners();
  }

  Future<void> pause() async {
    try {
      if (_state == TtsState.playing) {
        await _flutterTts.pause();
        _state = TtsState.paused;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error pausing TTS: $e');
    }
  }

  Future<void> resume() async {
    try {
      if (_state == TtsState.paused) {
        // Ensure speech rate is applied before resuming
        await _flutterTts.setSpeechRate(_toEngineRate(_currentSpeechRate));
        final token = _speakToken;
        _state = TtsState.playing;
        notifyListeners();
        // Do not await: with awaitSpeakCompletion(true) this future only
        // resolves when speech ends.
        unawaited(
          _flutterTts.speak(_currentText ?? '').catchError((Object e) {
            if (token == _speakToken) _handleSpeakFailure(e);
            return null;
          }),
        );
      }
    } catch (e) {
      _handleSpeakFailure(e);
    }
  }

  Future<void> stop() async {
    _speakToken++;
    try {
      await _flutterTts.stop();
      _state = TtsState.stopped;
      _currentText = null;
      _originalText = null;
      _sourceText = null;
      _currentPageIndex = null;
      _currentWordStart = null;
      _currentWordEnd = null;
      _seekOffset = 0;
      _wordsRead.clear();
      onPositionChanged?.call(null, null);
      notifyListeners();
    } catch (e) {
      debugPrint('Error stopping TTS: $e');
    }
  }

  /// Converts a UI speed multiplier to the flutter_tts engine rate.
  static double _toEngineRate(double uiRate) =>
      TtsSpeechRate.toEngineRate(uiRate);

  Future<void> setSpeechRate(double rate) async {
    try {
      final clampedRate = rate.clamp(
        TtsSpeechRate.minOption,
        TtsSpeechRate.maxOption,
      );
      // Re-applying the current rate (every VoiceButton does this on mount)
      // must not interrupt speech that is already in progress.
      if (clampedRate == _currentSpeechRate) return;
      _currentSpeechRate = clampedRate;
      final engineRate = _toEngineRate(clampedRate);

      // If TTS is currently playing, we need to stop and restart with new rate
      // This ensures speed changes apply immediately
      final wasPlaying = _state == TtsState.playing;
      final wasPaused = _state == TtsState.paused;
      final textToRestart =
          wasPlaying || wasPaused ? (_sourceText ?? _currentText) : null;
      // stop() clears the page index, so keep it for the restart.
      final pageToRestart = _currentPageIndex;

      if (wasPlaying || wasPaused) {
        await stop();
      }

      await _flutterTts.setSpeechRate(engineRate);
      debugPrint(
        'TTS Speech rate set to UI $clampedRate (engine $engineRate)',
      );

      // Restart speech with new rate if it was playing
      if (wasPlaying && textToRestart != null) {
        await speak(textToRestart, pageIndex: pageToRestart);
      }
    } catch (e) {
      debugPrint('Error setting speech rate: $e');
    }
  }

  Future<void> setVolume(double volume) async {
    try {
      await _flutterTts.setVolume(volume.clamp(0.0, 1.0));
    } catch (e) {
      debugPrint('Error setting volume: $e');
    }
  }

  Future<void> setPitch(double pitch) async {
    try {
      await _flutterTts.setPitch(pitch.clamp(0.5, 2.0));
    } catch (e) {
      debugPrint('Error setting pitch: $e');
    }
  }

  Future<List<dynamic>> getLanguages() async {
    try {
      return await _flutterTts.getLanguages;
    } catch (e) {
      debugPrint('Error getting languages: $e');
      return [];
    }
  }

  Future<List<dynamic>> getVoices() async {
    try {
      return await _flutterTts.getVoices;
    } catch (e) {
      debugPrint('Error getting voices: $e');
      return [];
    }
  }

  Future<List<Map<String, String>>> getAvailableVoices() async {
    try {
      final voices = await getVoices();
      return voices.map((voice) => Map<String, String>.from(voice)).toList();
    } catch (e) {
      debugPrint('Error getting available voices: $e');
      return [];
    }
  }

  Future<List<Map<String, String>>> getEnhancedVoices() async {
    try {
      final voices = (await getAvailableVoices()).where(_isUsableEnglishVoice);
      final enhancedVoices =
          voices.where((voice) {
            final name = voice['name']?.toLowerCase() ?? '';

            // Look for enhanced, neural, or premium voices (English only; the
            // old filter also matched any locale containing "en")
            return name.contains('enhanced') ||
                name.contains('neural') ||
                name.contains('premium') ||
                name.contains('natural') ||
                name.contains('wave') ||
                name.contains('siri') ||
                name.contains('alex') ||
                _isEnglishLocale(voice['locale']);
          }).toList();

      // Prefer en-US, matching the language configured in initialize().
      enhancedVoices.sort((a, b) {
        int rank(Map<String, String> v) =>
            _normalizeLocale(v['locale']) == 'en-us' ? 0 : 1;
        return rank(a).compareTo(rank(b));
      });

      return enhancedVoices;
    } catch (e) {
      debugPrint('Error getting enhanced voices: $e');
      return [];
    }
  }

  static String _normalizeLocale(String? locale) =>
      (locale ?? '').toLowerCase().replaceAll('_', '-');

  static bool _isEnglishLocale(String? locale) {
    final normalized = _normalizeLocale(locale);
    return normalized == 'en' || normalized.startsWith('en-');
  }

  /// English voice that can actually speak: Android lists voices that need a
  /// network connection or are not downloaded, and selecting one makes
  /// speak() produce no audio.
  static bool _isUsableEnglishVoice(Map<String, String> voice) {
    if (!_isEnglishLocale(voice['locale'])) return false;
    if (voice['network_required'] == '1') return false;
    final features = voice['features'] ?? '';
    return !features.contains('notInstalled');
  }

  Future<void> setLanguage(String language) async {
    try {
      await _flutterTts.setLanguage(language);
    } catch (e) {
      debugPrint('Error setting language: $e');
    }
  }

  Future<void> setVoice(Map<String, String> voice) async {
    try {
      await _flutterTts.setVoice(voice);
    } catch (e) {
      debugPrint('Error setting voice: $e');
    }
  }

  Future<void> setEnhancedSpeechSettings() async {
    try {
      // More natural settings for human-like speech
      // Note: Speech rate will be set separately to respect global speed settings
      await _flutterTts.setPitch(0.95); // Slightly lower pitch
      await _flutterTts.setVolume(0.9); // Higher volume

      // Try to set a more natural voice if available
      final enhancedVoices = await getEnhancedVoices();
      if (enhancedVoices.isNotEmpty) {
        // Use the first enhanced voice found
        final voice = enhancedVoices.first;
        await setVoice(voice);
        debugPrint('Using enhanced voice: ${voice['name']}');
      } else {
        // Fallback to any available English voice
        final allVoices = await getAvailableVoices();
        final englishVoices = allVoices.where(_isUsableEnglishVoice).toList();

        if (englishVoices.isNotEmpty) {
          await setVoice(englishVoices.first);
          debugPrint('Using English voice: ${englishVoices.first['name']}');
        }
      }
    } catch (e) {
      debugPrint('Error setting enhanced speech settings: $e');
    }
  }

  @override
  // ignore: must_call_super
  void dispose() {
    // Singleton - do not call super.dispose() to allow reuse across screens.
    // Fire-and-forget cleanup when screen disposes.
    stop();
  }

  /// Returns text cleaned for TTS (used by TtsProgressBar for progress calculation)
  static String cleanTextForProgress(String text) {
    // Remove markdown formatting while preserving natural pauses
    String enhanced = text
        .replaceAll(RegExp(r'!\[[^\]]*\]\s*\([^)]*\)'), ' ') // Images
        // replaceAll does not expand $1 (that printed a literal "$1" instead
        // of the text), so keep the captured group via replaceAllMapped.
        .replaceAllMapped(RegExp(r'\*\*(.*?)\*\*'), (m) => m[1] ?? '') // Bold
        .replaceAllMapped(RegExp(r'\*(.*?)\*'), (m) => m[1] ?? '') // Italic
        .replaceAllMapped(RegExp(r'`(.*?)`'), (m) => m[1] ?? '') // Code
        .replaceAllMapped(
          RegExp(r'\[(.*?)\]\(.*?\)'),
          (m) => m[1] ?? '',
        ) // Links
        .replaceAll(RegExp(r'#{1,6}\s*'), '') // Headers
        .replaceAll(RegExp(r'^[-*+]\s*'), '') // List items
        .replaceAll(RegExp(r'^\d+\.\s*'), '') // Numbered lists
        .replaceAll(RegExp(r'\n\s*\n'), '. ') // Multiple newlines to periods
        .replaceAll(RegExp(r'\n'), ' ') // Single newlines to spaces
        .replaceAll(RegExp(r'\s+'), ' '); // Multiple spaces to single space

    // Add natural pauses and improve readability
    enhanced =
        enhanced
            // Add pauses after sentences
            .replaceAll(RegExp(r'\.\s+'), '. ')
            .replaceAll(RegExp(r'!\s+'), '! ')
            .replaceAll(RegExp(r'\?\s+'), '? ')
            // Add pauses after colons
            .replaceAll(RegExp(r':\s+'), ': ')
            // Add pauses after semicolons
            .replaceAll(RegExp(r';\s+'), '; ')
            // Handle common abbreviations for better pronunciation
            .replaceAll(RegExp(r'\bMr\.\b', caseSensitive: false), 'Mister')
            .replaceAll(RegExp(r'\bMrs\.\b', caseSensitive: false), 'Misses')
            .replaceAll(RegExp(r'\bDr\.\b', caseSensitive: false), 'Doctor')
            .replaceAll(
              RegExp(r'\bProf\.\b', caseSensitive: false),
              'Professor',
            )
            .replaceAll(RegExp(r'\bvs\.\b', caseSensitive: false), 'versus')
            .replaceAll(RegExp(r'\betc\.\b', caseSensitive: false), 'etcetera')
            // Handle numbers for better pronunciation
            // (ordinals like 1st/5th are left alone; the engines read them
            // correctly and the old rewrites printed a literal "\1")
            .replaceAllMapped(
              RegExp(r'\b(\d+)%'),
              (m) => '${m[1]} percent',
            )
            // Clean up any remaining artifacts
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();

    return enhanced;
  }

  /// Enhance text for more natural speech synthesis
  String _enhanceTextForNaturalSpeech(String text) {
    return cleanTextForProgress(text);
  }

  /// Set up progress handler for word-level position tracking
  void _setupProgressHandler() {
    try {
      _flutterTts.setProgressHandler((
        String text,
        int start,
        int end,
        String word,
      ) {
        // Adjust positions based on seek offset
        final adjustedStart = _seekOffset + start;
        final adjustedEnd = _seekOffset + end;

        _currentWordStart = adjustedStart;
        _currentWordEnd = adjustedEnd;

        // Track all character positions in the current word range as read
        for (int i = adjustedStart; i < adjustedEnd; i++) {
          _wordsRead.add(i);
        }

        // Notify listeners of position change
        onPositionChanged?.call(adjustedStart, adjustedEnd);
        notifyListeners();
      });
    } catch (e) {
      debugPrint('Error setting up progress handler: $e');
      // ProgressHandler may not be supported on all platforms/versions
      // Continue without it
    }
  }

  /// Seek to a specific position in the original text
  /// Position should be in the cleaned text (as returned by _enhanceTextForNaturalSpeech)
  Future<void> seekToPosition(int position, {int? pageIndex}) async {
    if (_currentText == null || _originalText == null) {
      debugPrint('Cannot seek: no text is currently loaded');
      return;
    }

    _isSeeking = true;
    notifyListeners();
    try {
      // Get the cleaned text to find the position
      final cleanedOriginal = cleanTextForProgress(_originalText!);

      // Ensure position is within bounds
      if (position < 0 || position >= cleanedOriginal.length) {
        debugPrint(
          'Seek position $position is out of bounds (0-${cleanedOriginal.length - 1})',
        );
        return;
      }

      // Extract text from the seek position
      final textFromPosition = cleanedOriginal.substring(position);

      if (textFromPosition.isEmpty) {
        debugPrint('No text remaining from position $position');
        return;
      }

      // Stop current playback
      await _flutterTts.stop();

      // Speak from the new position with seek offset
      await speak(textFromPosition, pageIndex: pageIndex, seekOffset: position);
    } catch (e) {
      debugPrint('Error seeking to position: $e');
    } finally {
      _isSeeking = false;
      notifyListeners();
    }
  }
}

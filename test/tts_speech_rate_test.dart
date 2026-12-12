import 'package:flutter_test/flutter_test.dart';
import 'package:safe_scales/services/tts_speech_rate.dart';

void main() {
  group('TtsSpeechRate options', () {
    test('are exactly 0.75, 1.0, 1.25, 1.5, 2.0 with 1.0 default', () {
      expect(TtsSpeechRate.options, [0.75, 1.0, 1.25, 1.5, 2.0]);
      expect(TtsSpeechRate.defaultOption, 1.0);
      expect(TtsSpeechRate.options, contains(TtsSpeechRate.defaultOption));
    });

    test('labels', () {
      expect(TtsSpeechRate.options.map(TtsSpeechRate.formatLabel).toList(), [
        '0.75x',
        '1.0x',
        '1.25x',
        '1.5x',
        '2.0x',
      ]);
    });
  });

  group('TtsSpeechRate.toEngineRate', () {
    test('native mapping is base rate times option', () {
      expect(
        TtsSpeechRate.toEngineRate(0.75, isWeb: false),
        closeTo(0.3, 1e-9),
      );
      expect(TtsSpeechRate.toEngineRate(1.0, isWeb: false), closeTo(0.4, 1e-9));
      expect(
        TtsSpeechRate.toEngineRate(1.25, isWeb: false),
        closeTo(0.5, 1e-9),
      );
      expect(TtsSpeechRate.toEngineRate(1.5, isWeb: false), closeTo(0.6, 1e-9));
      expect(TtsSpeechRate.toEngineRate(2.0, isWeb: false), closeTo(0.8, 1e-9));
    });

    test('web mapping is base rate times option', () {
      expect(TtsSpeechRate.toEngineRate(1.0, isWeb: true), closeTo(0.8, 1e-9));
      expect(TtsSpeechRate.toEngineRate(2.0, isWeb: true), closeTo(1.6, 1e-9));
    });

    test('1.0x is slower than the platform normal rate', () {
      // Native normal is 0.5 (Android x2 -> 1.0, iOS default 0.5); web is 1.0.
      expect(TtsSpeechRate.toEngineRate(1.0, isWeb: false), lessThan(0.5));
      expect(TtsSpeechRate.toEngineRate(1.0, isWeb: true), lessThan(1.0));
    });

    test('every option stays within each platform range and is increasing', () {
      for (final web in [false, true]) {
        double previous = 0;
        for (final option in TtsSpeechRate.options) {
          final rate = TtsSpeechRate.toEngineRate(option, isWeb: web);
          expect(rate, greaterThan(previous));
          expect(rate, greaterThanOrEqualTo(TtsSpeechRate.minRate));
          expect(rate, lessThanOrEqualTo(TtsSpeechRate.maxRateFor(isWeb: web)));
          previous = rate;
        }
      }
    });

    test('out of range multipliers are clamped', () {
      expect(
        TtsSpeechRate.toEngineRate(10.0, isWeb: false),
        TtsSpeechRate.toEngineRate(2.0, isWeb: false),
      );
      expect(
        TtsSpeechRate.toEngineRate(0.0, isWeb: false),
        TtsSpeechRate.toEngineRate(0.75, isWeb: false),
      );
    });

    test('every option is slower than the previous 1.1 engine default', () {
      // Previous behavior passed 0.9-1.2 straight to flutter_tts.
      for (final option in TtsSpeechRate.options) {
        expect(TtsSpeechRate.toEngineRate(option, isWeb: false), lessThan(0.9));
      }
    });
  });

  group('TtsSpeechRate migration', () {
    test('valid saved options are kept', () {
      for (final option in TtsSpeechRate.options) {
        expect(TtsSpeechRate.migrateSavedSpeed(option), option);
      }
    });

    test('legacy or invalid values reset to default', () {
      expect(TtsSpeechRate.migrateSavedSpeed(0.9), 1.0);
      expect(TtsSpeechRate.migrateSavedSpeed(1.1), 1.0);
      expect(TtsSpeechRate.migrateSavedSpeed(1.2), 1.0);
      expect(TtsSpeechRate.migrateSavedSpeed(7), 1.0);
      expect(TtsSpeechRate.migrateSavedSpeed(null), 1.0);
      expect(TtsSpeechRate.migrateSavedSpeed('fast'), 1.0);
    });

    test('integer saved values are handled', () {
      expect(TtsSpeechRate.migrateSavedSpeed(2), 2.0);
    });

    test('snapToNearestOption', () {
      expect(TtsSpeechRate.snapToNearestOption(0.1), 0.75);
      expect(TtsSpeechRate.snapToNearestOption(1.3), 1.25);
      expect(TtsSpeechRate.snapToNearestOption(1.8), 2.0);
      expect(TtsSpeechRate.snapToNearestOption(9), 2.0);
    });
  });
}

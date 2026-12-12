import 'package:flutter/foundation.dart';

/// Single source of truth for read-aloud speed options and for mapping the
/// user-facing multiplier to the flutter_tts `setSpeechRate` value.
///
/// flutter_tts rate scales differ by platform:
/// - Android: plugin passes `rate * 2` to TextToSpeech, so flutter 0.5 is the
///   system normal rate (1.0) and flutter 1.0 is 2x normal.
/// - iOS / macOS: AVSpeechUtterance rate, default 0.5, valid 0.0 to 1.0.
/// - Windows (SAPI): flutter 0.5 is normal, valid up to 1.0.
/// - Web: SpeechSynthesisUtterance.rate, 1.0 is normal.
///
/// The engine rate is `base rate for platform * option`, clamped to the
/// platform maximum.
class TtsSpeechRate {
  TtsSpeechRate._();

  /// User-selectable speed multipliers, slowest to fastest.
  static const List<double> options = [0.75, 1.0, 1.25, 1.5, 2.0];

  static const double defaultOption = 1.0;
  static const double minOption = 0.75;
  static const double maxOption = 2.0;

  /// Engine rate used for 1.0x on Android, iOS, macOS, Windows and other
  /// native platforms. 0.4 is a little slower than the platform "normal"
  /// (0.5) so 1.0x is a comfortable pace for young readers, and 2.0x (0.8)
  /// stays inside the 0.0 to 1.0 native range.
  static const double nativeBaseRate = 0.4;

  /// Engine rate used for 1.0x on web (SpeechSynthesisUtterance, 1.0 normal).
  static const double webBaseRate = 0.8;

  /// Highest engine rate accepted on native platforms.
  static const double nativeMaxRate = 1.0;

  /// Highest engine rate we will send on web (browser limit is 10).
  static const double webMaxRate = 2.0;

  /// Lowest engine rate we will send on any platform.
  static const double minRate = 0.1;

  static double baseRateFor({required bool isWeb}) =>
      isWeb ? webBaseRate : nativeBaseRate;

  static double maxRateFor({required bool isWeb}) =>
      isWeb ? webMaxRate : nativeMaxRate;

  /// Converts a UI multiplier into the value for `FlutterTts.setSpeechRate`.
  ///
  /// [isWeb] defaults to [kIsWeb]; it is a parameter so the mapping can be
  /// tested for both scales.
  static double toEngineRate(double multiplier, {bool? isWeb}) {
    final web = isWeb ?? kIsWeb;
    final clampedMultiplier = multiplier.clamp(minOption, maxOption);
    return (clampedMultiplier * baseRateFor(isWeb: web)).clamp(
      minRate,
      maxRateFor(isWeb: web),
    );
  }

  /// Returns the option closest to [speed].
  static double snapToNearestOption(double speed) {
    double closest = options.first;
    double minDifference = double.infinity;
    for (final option in options) {
      final difference = (speed - option).abs();
      if (difference < minDifference) {
        minDifference = difference;
        closest = option;
      }
    }
    return closest;
  }

  /// True when [speed] is exactly one of the current options.
  static bool isValidOption(double speed) =>
      options.any((option) => (option - speed).abs() < 0.001);

  /// Migrates a previously saved speed preference. Values that are not one of
  /// the current options (for example the old 0.9 to 1.2 scale, which was
  /// calibrated for a faster engine mapping) reset to [defaultOption].
  static double migrateSavedSpeed(Object? saved) {
    if (saved is! num) return defaultOption;
    final value = saved.toDouble();
    return isValidOption(value) ? snapToNearestOption(value) : defaultOption;
  }

  /// Label such as `0.75x`, `1.0x`, `1.25x`.
  static String formatLabel(double speed) {
    final text =
        (speed * 100).round() % 10 == 0
            ? speed.toStringAsFixed(1)
            : speed.toStringAsFixed(2);
    return '${text}x';
  }
}

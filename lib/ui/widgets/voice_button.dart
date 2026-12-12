import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../../services/tts_service.dart';
import '../../services/tts_speech_rate.dart';
import '../../providers/theme_provider.dart';

class VoiceButton extends StatefulWidget {
  final String text;
  final int? pageIndex;
  final VoidCallback? onStateChanged;
  final EdgeInsetsGeometry? margin;
  final double? size;

  const VoiceButton({
    super.key,
    required this.text,
    this.pageIndex,
    this.onStateChanged,
    this.margin,
    this.size,
  });

  @override
  State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton>
    with SingleTickerProviderStateMixin {
  final TtsService _ttsService = TtsService();
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  TtsState _currentState = TtsState.stopped;
  // True after this button asked the service to speak; used to surface
  // engine failures only on the button the user actually pressed.
  bool _requestedSpeech = false;
  int _seenErrorCount = 0;

  // Global speed control - shared across all VoiceButton instances.
  // These are UI multipliers; TtsSpeechRate maps them to flutter_tts engine
  // rates per platform.
  static final List<double> speedOptions = TtsSpeechRate.options;
  static final Set<_VoiceButtonState> _activeInstances = <_VoiceButtonState>{};

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    // Initialize TTS service
    _initializeTts();

    // Follow the shared service so completion, errors and speech started by
    // another button or screen are reflected here.
    _seenErrorCount = _ttsService.errorCount;
    _currentState = _effectiveState();
    _ttsService.addListener(_onServiceChanged);

    // Register this instance for global speed updates
    _activeInstances.add(this);

    // Apply speed from provider after widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _applySpeedFromProvider();
      }
    });
  }

  @override
  void didUpdateWidget(covariant VoiceButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The same button is reused for the next question/page with new text:
    // stop speech that belongs to the old text instead of leaving it playing.
    if (oldWidget.text != widget.text &&
        _ttsService.sourceText == oldWidget.text &&
        !_ttsService.isStopped) {
      _ttsService.stop();
    }
    _syncState(notifyParent: false);
  }

  @override
  void dispose() {
    _ttsService.removeListener(_onServiceChanged);
    // Leaving the screen/page must not leave this button's speech running.
    if (_ownsSpeech && !_ttsService.isStopped) {
      _ttsService.stop();
    }
    _animationController.dispose();
    // Unregister this instance
    _activeInstances.remove(this);
    super.dispose();
  }

  bool get _hasSpeakableText =>
      TtsService.cleanTextForProgress(widget.text).isNotEmpty;

  /// True when the service is currently speaking (or paused on) this
  /// button's text rather than some other button's.
  bool get _ownsSpeech => _ttsService.sourceText == widget.text;

  TtsState _effectiveState() =>
      _ownsSpeech ? _ttsService.state : TtsState.stopped;

  void _onServiceChanged() {
    if (!mounted) return;
    // Notifications can arrive while a frame is building; defer in that case.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onServiceChanged();
      });
      return;
    }
    // Check before syncing: an engine error also flips the state to stopped,
    // which clears the "this button asked for speech" flag.
    final failed =
        _requestedSpeech && _ttsService.errorCount != _seenErrorCount;
    _seenErrorCount = _ttsService.errorCount;
    _syncState();
    if (failed) {
      _requestedSpeech = false;
      _showUnavailableMessage();
    }
  }

  /// Mirrors the service state into this button, rebuilding (and notifying
  /// the parent) only when the visible state actually changed. The service
  /// also notifies on every spoken word, which must not rebuild screens.
  void _syncState({bool notifyParent = true}) {
    final next = _effectiveState();
    if (next == _currentState) return;
    setState(() {
      _currentState = next;
    });
    if (next == TtsState.stopped) _requestedSpeech = false;
    if (notifyParent) widget.onStateChanged?.call();
  }

  void _showUnavailableMessage() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Read aloud is not available on this device right now.'),
      ),
    );
  }

  Future<void> _onButtonPressed() async {
    if (!_hasSpeakableText) return;
    _animationController.forward().then((_) {
      if (mounted) _animationController.reverse();
    });

    final state = _effectiveState();
    switch (state) {
      case TtsState.stopped:
        // Replaces anything else that is currently speaking.
        _requestedSpeech = true;
        _seenErrorCount = _ttsService.errorCount;
        var speed = TtsSpeechRate.defaultOption;
        if (mounted) {
          speed =
              Provider.of<ThemeNotifier>(context, listen: false).readingSpeed;
        }
        await _ttsService.setSpeechRate(speed);
        await _ttsService.speak(widget.text, pageIndex: widget.pageIndex);
        break;
      case TtsState.playing:
        await _ttsService.pause();
        break;
      case TtsState.paused:
        await _ttsService.resume();
        break;
    }

    if (!mounted) return;
    _syncState();
  }

  Future<void> _onStopPressed() async {
    _requestedSpeech = false;
    await _ttsService.stop();
    if (!mounted) return;
    _syncState();
  }

  Future<void> _initializeTts() async {
    // Initialize TTS service (idempotent; speak() also awaits it)
    await _ttsService.initialize();
    if (!mounted) return;
    _syncState(notifyParent: false);
  }

  Future<void> _applySpeedFromProvider() async {
    if (!mounted) return;
    try {
      final themeNotifier = Provider.of<ThemeNotifier>(context, listen: false);
      final speed = themeNotifier.readingSpeed;
      debugPrint('VoiceButton: Applying speed from provider: $speed');
      await _ttsService.setSpeechRate(speed);
    } catch (e) {
      debugPrint('VoiceButton: Error applying speed from provider: $e');
      await _ttsService.setSpeechRate(TtsSpeechRate.defaultOption);
    }
  }

  Future<void> _onSpeedChanged(double newSpeed) async {
    if (!mounted) return;
    final themeNotifier = Provider.of<ThemeNotifier>(context, listen: false);
    themeNotifier.updateReadingSpeed(newSpeed);
    await _ttsService.setSpeechRate(newSpeed);

    // Notify all active instances to update their UI
    _notifyAllInstances();

    setState(() {});
  }

  int _getSpeedIndex(double speed) {
    return speedOptions.indexOf(TtsSpeechRate.snapToNearestOption(speed));
  }

  /// Notify all active VoiceButton instances to update their UI
  static void _notifyAllInstances() {
    for (final instance in _activeInstances) {
      if (instance.mounted) {
        instance.setState(() {});
      }
    }
  }

  static String formatSpeedLabel(double speed) =>
      TtsSpeechRate.formatLabel(speed);

  String _getSpeedText(double speed) => formatSpeedLabel(speed);

  static const double _minTouchTarget = 48.0;

  String _getTooltip() {
    switch (_currentState) {
      case TtsState.playing:
        return 'Pause reading';
      case TtsState.paused:
        return 'Resume reading';
      case TtsState.stopped:
        return 'Read aloud';
    }
  }

  IconData _getIcon() {
    switch (_currentState) {
      case TtsState.playing:
        return FontAwesomeIcons.pause;
      case TtsState.paused:
        return FontAwesomeIcons.play;
      case TtsState.stopped:
        return FontAwesomeIcons.volumeHigh;
    }
  }

  Color _getColor(BuildContext context) {
    final theme = Theme.of(context);
    switch (_currentState) {
      case TtsState.playing:
        return theme.colorScheme.primary;
      case TtsState.paused:
        return theme.colorScheme.secondary;
      case TtsState.stopped:
        return theme.colorScheme.onSurface.withOpacity(0.7);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = widget.size ?? 48.0;

    return Container(
      margin: widget.margin ?? const EdgeInsets.all(16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Stop button (only show when playing or paused)
          // Keep Stop button on left side to avoid accidental stop (most people are right handed, so left side means less likely to press)
          if (_currentState != TtsState.stopped) ...[
            Tooltip(
              message: 'Stop reading',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _onStopPressed,
                  borderRadius: BorderRadius.circular(24),
                  // 48px touch target around the 40px visual.
                  child: SizedBox(
                    width: _minTouchTarget,
                    height: _minTouchTarget,
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.shadow.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: FaIcon(
                          FontAwesomeIcons.stop,
                          color: theme.colorScheme.onErrorContainer,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 30),
          ],

          // Main voice button
          AnimatedBuilder(
            animation: _scaleAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _scaleAnimation.value,
                child: Tooltip(
                  message: _getTooltip(),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      // Null onTap disables the button when there is nothing
                      // to read (empty or markup-only text).
                      onTap: _hasSpeakableText ? _onButtonPressed : null,
                      borderRadius: BorderRadius.circular(
                        math.max(size, _minTouchTarget) / 2,
                      ),
                      // 48px touch target around a visual that may be smaller.
                      child: SizedBox(
                        width: math.max(size, _minTouchTarget),
                        height: math.max(size, _minTouchTarget),
                        child: Center(
                          child: Opacity(
                            opacity: _hasSpeakableText ? 1.0 : 0.4,
                            child: Container(
                              width: size,
                              height: size,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(size / 2),
                                border: Border.all(
                                  color: _getColor(context),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: theme.colorScheme.shadow
                                        .withOpacity(0.1),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: FaIcon(
                                _getIcon(),
                                color: _getColor(context),
                                size: size * 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(width: 20),

          // Speed control dropdown — themed to match circular play/stop controls
          Consumer<ThemeNotifier>(
            builder: (context, themeNotifier, child) {
              final currentSpeed = themeNotifier.readingSpeed;
              final currentIndex = _getSpeedIndex(currentSpeed);
              final colorScheme = theme.colorScheme;

              return Material(
                color: Colors.transparent,
                child: PopupMenuButton<double>(
                  initialValue: speedOptions[currentIndex],
                  onSelected: _onSpeedChanged,
                  tooltip: 'Playback speed',
                  offset: const Offset(0, 8),
                  elevation: 3,
                  shadowColor: colorScheme.shadow.withOpacity(0.18),
                  surfaceTintColor: Colors.transparent,
                  color: colorScheme.surfaceBright,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withOpacity(0.6),
                      width: 1,
                    ),
                  ),
                  menuPadding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 6,
                  ),
                  constraints: const BoxConstraints(minWidth: 132),
                  child: SizedBox(
                    height: _minTouchTarget,
                    child: Center(
                      widthFactor: 1,
                      child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: colorScheme.onSecondaryContainer.withOpacity(0.25),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.shadow.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FaIcon(
                          FontAwesomeIcons.gauge,
                          size: 14,
                          color: colorScheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _getSpeedText(currentSpeed),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down,
                          size: 16,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                  ),
                    ),
                  ),
                  itemBuilder: (BuildContext context) {
                    return speedOptions.map((speed) {
                      final isSelected = (speed - currentSpeed).abs() < 0.01;
                      return PopupMenuItem<double>(
                        value: speed,
                        height: 44,
                        padding: EdgeInsets.zero,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colorScheme.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _getSpeedText(speed),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: isSelected
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurface,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: colorScheme.primary,
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList();
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class VoiceControls extends StatefulWidget {
  final String text;
  final int? pageIndex;
  final VoidCallback? onStateChanged;

  const VoiceControls({
    super.key,
    required this.text,
    this.pageIndex,
    this.onStateChanged,
  });

  @override
  State<VoiceControls> createState() => _VoiceControlsState();
}

class _VoiceControlsState extends State<VoiceControls> {
  final TtsService _ttsService = TtsService();
  double _volume = 0.8;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _ttsService.initialize();
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
  }

  void _updateSpeechRate(double rate) async {
    final closestSpeed = TtsSpeechRate.snapToNearestOption(rate);

    // Update speed in theme provider
    if (mounted) {
      final themeNotifier = Provider.of<ThemeNotifier>(context, listen: false);
      themeNotifier.updateReadingSpeed(closestSpeed);
    }
    await _ttsService.setSpeechRate(closestSpeed);

    // Notify all VoiceButton instances to update their UI
    _VoiceButtonState._notifyAllInstances();

    setState(() {});
  }

  double get _speechRate {
    if (mounted) {
      final themeNotifier = Provider.of<ThemeNotifier>(context, listen: false);
      return themeNotifier.readingSpeed;
    }
    return TtsSpeechRate.defaultOption;
  }

  void _updateVolume(double volume) async {
    setState(() {
      _volume = volume;
    });
    await _ttsService.setVolume(volume);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Main voice button
          VoiceButton(
            text: widget.text,
            pageIndex: widget.pageIndex,
            onStateChanged: widget.onStateChanged,
            margin: const EdgeInsets.all(12),
          ),

          // Expandable controls
          if (_showControls) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Speech rate control
                  Row(
                    children: [
                      FaIcon(
                        FontAwesomeIcons.gauge,
                        size: 16,
                        color: theme.colorScheme.onSurface.withOpacity(0.7),
                      ),
                      const SizedBox(width: 8),
                      Text('Speed', style: theme.textTheme.labelMedium),
                      Expanded(
                        child: Slider(
                          value:
                              TtsSpeechRate.options
                                  .indexOf(
                                    TtsSpeechRate.snapToNearestOption(
                                      _speechRate,
                                    ),
                                  )
                                  .toDouble(),
                          min: 0,
                          max: (TtsSpeechRate.options.length - 1).toDouble(),
                          divisions: TtsSpeechRate.options.length - 1,
                          onChanged:
                              (index) => _updateSpeechRate(
                                TtsSpeechRate.options[index.round()],
                              ),
                        ),
                      ),
                      Text(
                        _VoiceButtonState.formatSpeedLabel(_speechRate),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Voice quality indicator
                  Row(
                    children: [
                      FaIcon(
                        FontAwesomeIcons.microphone,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Enhanced Voice',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      FaIcon(
                        FontAwesomeIcons.checkCircle,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Volume control
                  Row(
                    children: [
                      FaIcon(
                        FontAwesomeIcons.volumeHigh,
                        size: 16,
                        color: theme.colorScheme.onSurface.withOpacity(0.7),
                      ),
                      const SizedBox(width: 8),
                      Text('Volume', style: theme.textTheme.labelMedium),
                      Expanded(
                        child: Slider(
                          value: _volume,
                          min: 0.0,
                          max: 1.0,
                          divisions: 10,
                          onChanged: _updateVolume,
                        ),
                      ),
                      Text(
                        '${(_volume * 100).round()}%',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // Toggle controls button
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _toggleControls,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: FaIcon(
                  _showControls
                      ? FontAwesomeIcons.chevronUp
                      : FontAwesomeIcons.chevronDown,
                  size: 12,
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

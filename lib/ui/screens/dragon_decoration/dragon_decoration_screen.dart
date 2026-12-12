// --- Dragon Dress Up Page ---
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:safe_scales/models/dragon_placement.dart';
import 'package:safe_scales/providers/dragon_decoration_provider.dart';
import 'package:safe_scales/ui/widgets/dragon_image_widget.dart';
import 'package:safe_scales/ui/widgets/habitat_tutorial/habitat_tutorial_dialog.dart';
import 'package:safe_scales/ui/widgets/habitat_tutorial/habitat_tutorial_spotlight.dart';
import 'package:safe_scales/ui/widgets/habitat_tutorial/habitat_tutorial_steps.dart';
import 'package:safe_scales/ui/widgets/sticker_collection_widget.dart';
import 'package:safe_scales/models/sticker_item_model.dart';
import 'package:safe_scales/services/activity_event_service.dart';
import 'package:safe_scales/services/user_state_service.dart';
import '../../../providers/dragon_provider.dart';

class DragonDressUpPage extends StatefulWidget {
  final String dragonId;
  final String currentPhase;

  const DragonDressUpPage({
    super.key,
    required this.dragonId,
    required this.currentPhase,
  });

  @override
  _DragonDressUpPageState createState() => _DragonDressUpPageState();
}

class _DragonDressUpPageState extends State<DragonDressUpPage>
    with WidgetsBindingObserver {
  String selectedPhase = '';
  bool _dragonEditMode = false;
  double _dragonGestureStartScale = 1.0;
  final GlobalKey _habitatKey = GlobalKey();
  final GlobalKey _trayKey = GlobalKey();
  final GlobalKey _practiceStickerKey = GlobalKey();
  final GlobalKey _practiceLayerKey = GlobalKey();
  final ActivityEventService _activityEvents = ActivityEventService();
  final Stopwatch _gameStopwatch = Stopwatch();
  String? _userId;
  DateTime? _gameStartedAt;
  bool _isAppForeground = true;
  int? _practiceStepIndex;
  Rect? _practiceTargetRect;
  String _practiceTooltip = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    selectedPhase = widget.currentPhase;
    _userId = UserStateService().currentUser?.id;
    _gameStartedAt = DateTime.now();
    _gameStopwatch.start();
    if (_userId != null) {
      unawaited(
        _activityEvents.recordBestEffort(
          userId: _userId!,
          eventType: 'dragon_game_session_started',
          contextType: 'dragon',
          contextId: widget.dragonId,
          occurredAt: _gameStartedAt,
          details: {'phase': selectedPhase},
        ),
      );
    }

    // Use addPostFrameCallback to ensure initialization happens after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeData();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gameStopwatch.stop();
    final userId = _userId;
    final startedAt = _gameStartedAt;
    if (userId != null && startedAt != null) {
      unawaited(
        _activityEvents.recordBestEffort(
          userId: userId,
          eventType: 'dragon_game_session_ended',
          contextType: 'dragon',
          contextId: widget.dragonId,
          details: {
            'phase': selectedPhase,
            'active_duration_ms': _gameStopwatch.elapsedMilliseconds,
          },
        ),
      );
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppForeground = state == AppLifecycleState.resumed;
    if (_isAppForeground) {
      _gameStopwatch.start();
    } else {
      _gameStopwatch.stop();
    }
  }

  Future<void> _initializeData() async {
    final dragonDecorationProvider = Provider.of<DragonDecorationProvider>(
      context,
      listen: false,
    );
    final dragonProvider = Provider.of<DragonProvider>(context, listen: false);
    final screenSize = MediaQuery.sizeOf(context);
    final areaWidth =
        (screenSize.width * 0.75 * 1.25)
            .clamp(0.0, screenSize.width * 0.95)
            .toDouble();
    final areaHeight =
        (screenSize.width * 0.75 * 1.8)
            .clamp(0.0, screenSize.height * 0.6)
            .toDouble();

    try {
      if (!dragonProvider.isInitialized) {
        await dragonProvider.initialize();
      }
      if (!mounted) return;
      final dragon = dragonProvider.getDragonById(widget.dragonId);

      // Initialize the decoration provider if not already done
      if (!dragonDecorationProvider.isInitialized) {
        await dragonDecorationProvider.initialize(
          widget.dragonId,
          defaultItemId: dragon?.favoriteItem,
          defaultHabitatId: dragon?.preferredEnvironment,
          defaultStickerPosition: Offset(
            (areaWidth - 48) / 2,
            (areaHeight - 48) / 2,
          ),
        );
      }

      await _loadCurrentPhase();
    } catch (e) {
      debugPrint('Initialization error: $e');
    }
  }

  Future<void> _loadCurrentPhase() async {
    final dragonProvider = Provider.of<DragonProvider>(context, listen: false);
    final phase = dragonProvider.getUserPreferredPhase(widget.dragonId);

    try {
      final availablePhases =
          dragonProvider.unlockedDragonPhases[widget.dragonId];
      if (availablePhases != null && availablePhases.contains(phase)) {
        setState(() => selectedPhase = phase);
      }
    } catch (e) {
      debugPrint('Error loading current phase: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final double dragonSize = screenWidth * 0.75;

    // Ensure environment size doesn't exceed screen bounds
    final environmentWidth = (dragonSize * 1.25).clamp(0.0, screenWidth * 0.95);
    final environmentHeight = (dragonSize * 1.8).clamp(0.0, screenHeight * 0.6);

    final environmentSize = (
      width: environmentWidth,
      height: environmentHeight,
    );

    return Consumer2<DragonDecorationProvider, DragonProvider>(
      builder: (context, dragonDecorationProvider, dragonProvider, child) {
        // Show loading indicator if still initializing
        if (dragonDecorationProvider.isLoading) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Play'),
              centerTitle: true,
              backgroundColor: colorScheme.surface,
            ),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Show error if there's an error
        if (dragonDecorationProvider.error != null) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Play'),
              centerTitle: true,
              backgroundColor: colorScheme.surface,
            ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error, size: 64, color: colorScheme.error),
                  SizedBox(height: 16),
                  Text(
                    'Error: ${dragonDecorationProvider.error}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colorScheme.error),
                  ),
                  SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => dragonDecorationProvider.refresh(),
                    child: Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final dragonName =
            dragonProvider.getDragonById(widget.dragonId)?.name ??
            'Unnamed Dragon';

        final practiceStickerId = _practiceTargetStickerId(
          dragonDecorationProvider,
        );

        if (_practiceStepIndex != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _practiceStepIndex == null) return;
            _refreshPracticeTarget(dragonDecorationProvider);
          });
        }

        return Stack(
          children: [
            Scaffold(
              appBar: AppBar(
                title: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showNameDialog(dragonProvider),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          dragonName,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                ),
                centerTitle: true,
                backgroundColor: colorScheme.surface,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                actions: [
                  IconButton(
                    tooltip: 'Help',
                    onPressed:
                        _practiceStepIndex == null
                            ? () => _showTutorialDialog(
                              decorationProvider: dragonDecorationProvider,
                            )
                            : null,
                    icon: Icon(
                      Icons.help_outline_rounded,
                      size: 24,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              body: Column(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(
                                colorScheme.primaryContainer,
                                colorScheme.surface,
                                theme.brightness == Brightness.light
                                    ? 0.45
                                    : 0.35,
                              ) ??
                              colorScheme.surface,
                          colorScheme.surface,
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
                      child: Row(
                        children: [
                          Expanded(
                            child: _decorationQuickAction(
                              theme: theme,
                              colorScheme: colorScheme,
                              label: 'Clear',
                              detail: 'Items',
                              iconBuilder:
                                  (color) => Icon(
                                    Icons.cancel_outlined,
                                    size: 20,
                                    color: color,
                                  ),
                              onTap: _clearAllStickers,
                              active: true,
                              destructive: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _decorationQuickAction(
                              theme: theme,
                              colorScheme: colorScheme,
                              label: 'Phase',
                              detail: dragonProvider.getPhaseDisplayName(
                                selectedPhase,
                              ),
                              iconBuilder:
                                  (color) => FaIcon(
                                    FontAwesomeIcons.dragon,
                                    size: 20,
                                    color: color,
                                  ),
                              onTap: _showPhaseDialog,
                              active: true,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: _decorationQuickAction(
                              theme: theme,
                              colorScheme: colorScheme,
                              label: 'Habitat',
                              iconBuilder:
                                  (color) => Icon(
                                    Icons.cottage_outlined,
                                    size: 20,
                                    color: color,
                                  ),
                              onTap: _showEnvironmentDialog,
                              active:
                                  dragonDecorationProvider
                                      .getCurrentEnvironment() !=
                                  null,
                              detail:
                                  dragonDecorationProvider
                                              .getCurrentEnvironment() !=
                                          null
                                      ? _getEnvironmentDisplayName(
                                        dragonDecorationProvider,
                                      )
                                      : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Dragon area with drop zone - wrapped in SizedBox for habitat-local coordinates
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const framePadding = 9.0;
                        final maxSceneWidth =
                            (constraints.maxWidth - framePadding * 2)
                                .clamp(0.0, constraints.maxWidth)
                                .toDouble();
                        final maxSceneHeight =
                            (constraints.maxHeight - framePadding * 2)
                                .clamp(0.0, constraints.maxHeight)
                                .toDouble();
                        final playAreaSize = (
                          width:
                              environmentSize.width
                                  .clamp(0.0, maxSceneWidth)
                                  .toDouble(),
                          height: maxSceneHeight,
                        );
                        final sceneLimit =
                            (playAreaSize.width < playAreaSize.height
                                ? playAreaSize.width
                                : playAreaSize.height) *
                            0.82;
                        final dragonImageSize =
                                (dragonSize * 0.75)
                                .clamp(0.0, sceneLimit)
                                .toDouble();
                        final habitatSize = Size(
                          playAreaSize.width,
                          playAreaSize.height,
                        );
                        final dragonPlacement = (dragonDecorationProvider
                                    .dragonPlacement ??
                                DragonPlacement.defaultPlacement)
                            .clamped(
                              baseSize: dragonImageSize,
                              habitatSize: habitatSize,
                            );
                        final dragonDrawSize =
                            dragonImageSize * dragonPlacement.scale;
                        final dragonRect = Rect.fromCenter(
                          center: Offset(
                            dragonPlacement.x * habitatSize.width,
                            dragonPlacement.y * habitatSize.height,
                          ),
                          width: dragonDrawSize,
                          height: dragonDrawSize,
                        );
                        return Center(
                          child: Container(
                            width: playAreaSize.width + framePadding * 2,
                            height: playAreaSize.height + framePadding * 2,
                            padding: const EdgeInsets.all(framePadding),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: colorScheme.outlineVariant.withValues(
                                  alpha: 0.65,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: colorScheme.shadow.withValues(
                                    alpha: 0.12,
                                  ),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              key: _habitatKey,
                              borderRadius: BorderRadius.circular(21),
                              child: Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.hardEdge,
                                children: [
                                  // Tap outside items to deselect; fill always so it works with or without habitat art
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap:
                                          () => dragonDecorationProvider
                                              .selectSticker(null),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: colorScheme.primaryContainer
                                              .withValues(alpha: 0.22),
                                          image:
                                              dragonDecorationProvider
                                                          .getCurrentEnvironment() !=
                                                      null
                                                  ? DecorationImage(
                                                    image: NetworkImage(
                                                      dragonDecorationProvider
                                                          .getCurrentEnvironment()!
                                                          .imageUrl,
                                                    ),
                                                    fit: BoxFit.cover,
                                                  )
                                                  : null,
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Stickers behind the dragon
                                  ...dragonDecorationProvider.placedStickers
                                      .where(
                                        (sticker) => sticker.isBehindDragon,
                                      )
                                      .map((sticker) {
                                        final isSelected =
                                            dragonDecorationProvider
                                                .selectedStickerId ==
                                            sticker.id;
                                        final isPracticeTarget =
                                            sticker.id == practiceStickerId;

                                        return _buildSticker(
                                          sticker,
                                          isSelected,
                                          playAreaSize,
                                          dragonDecorationProvider,
                                          isPracticeTarget: isPracticeTarget,
                                        );
                                      }),

                                  // Drop zone for dragon
                                  // Wrapped in IgnorePointer when not dragging to allow stickers behind to receive touches
                                  DragTarget<Map<String, dynamic>>(
                                    hitTestBehavior:
                                        HitTestBehavior.translucent,
                                    builder: (
                                      context,
                                      candidateData,
                                      rejectedData,
                                    ) {
                                      return IgnorePointer(
                                        ignoring: candidateData.isEmpty,
                                        child: Container(
                                          width: playAreaSize.width,
                                          height: playAreaSize.height,
                                          decoration: BoxDecoration(
                                            color:
                                                candidateData.isNotEmpty
                                                    ? colorScheme.primary
                                                        .withValues(alpha: 0.1)
                                                    : Colors.transparent,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color:
                                                  candidateData.isNotEmpty
                                                      ? colorScheme.primary
                                                      : colorScheme.primary
                                                          .withValues(
                                                            alpha: 0.2,
                                                          ),
                                              width:
                                                  candidateData.isNotEmpty
                                                      ? 3
                                                      : 2,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    onAcceptWithDetails: (details) {
                                      _handleStickerDrop(
                                        details,
                                        dragonImageSize / 0.75,
                                        playAreaSize,
                                        dragonDecorationProvider,
                                      );
                                    },
                                  ),

                                  // Dragon Image - wrapped in IgnorePointer so stickers behind can be interacted with
                                  Positioned(
                                    left: dragonRect.left,
                                    top: dragonRect.top,
                                    width: dragonRect.width,
                                    height: dragonRect.height,
                                    child: IgnorePointer(
                                      child: DragonImageWidget(
                                        dragonId: widget.dragonId,
                                        size: dragonDrawSize,
                                        phase: selectedPhase,
                                      ),
                                    ),
                                  ),

                                  // Stickers in front of the dragon
                                  ...dragonDecorationProvider.placedStickers
                                      .where(
                                        (sticker) => !sticker.isBehindDragon,
                                      )
                                      .map((sticker) {
                                        final isSelected =
                                            dragonDecorationProvider
                                                .selectedStickerId ==
                                            sticker.id;
                                        final isPracticeTarget =
                                            sticker.id == practiceStickerId;

                                        return _buildSticker(
                                          sticker,
                                          isSelected,
                                          playAreaSize,
                                          dragonDecorationProvider,
                                          isPracticeTarget: isPracticeTarget,
                                        );
                                      }),

                                  // Dragon move/resize mode. The overlay sits
                                  // above all items so item gestures never
                                  // compete with dragging the dragon.
                                  ..._buildDragonEditLayer(
                                    theme: theme,
                                    provider: dragonDecorationProvider,
                                    dragonRect: dragonRect,
                                    dragonImageSize: dragonImageSize,
                                    currentScale: dragonPlacement.scale,
                                    habitatSize: habitatSize,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // Accessory picker
                  StickerCollectionWidget(
                    key: _trayKey,
                    isLoadingAccessories:
                        dragonDecorationProvider.isLoadingAccessories,
                    userAccessories: dragonDecorationProvider.userItems,
                  ),
                ],
              ),
              backgroundColor: colorScheme.surface,
            ),
            if (_practiceStepIndex != null)
              HabitatTutorialSpotlight(
                targetRect: _practiceTargetRect,
                tooltip: _practiceTooltip,
                onSkip: () => _endPractice(reopenTutorial: true),
                onDone: () => _endPractice(reopenTutorial: true),
              ),
          ],
        );
      },
    );
  }

  String _getEnvironmentDisplayName(DragonDecorationProvider provider) {
    if (provider.isLoadingEnvironments) {
      return 'Loading...';
    }

    if (provider.isNoEnvironmentSelected) {
      return 'None';
    }

    final currentEnv = provider.getCurrentEnvironment();
    return currentEnv?.name ?? 'None';
  }

  Color _lightModeUnselectedSurface(ColorScheme colorScheme) =>
      colorScheme.surfaceContainerHigh;

  Widget _decorationQuickAction({
    required ThemeData theme,
    required ColorScheme colorScheme,
    required String label,
    required Widget Function(Color color) iconBuilder,
    required VoidCallback onTap,
    required bool active,
    String? detail,
    bool destructive = false,
  }) {
    final isLight = theme.brightness == Brightness.light;
    // Shared surface fill for every control; status uses border/foreground only.
    final fillColor =
        isLight ? colorScheme.surfaceBright : colorScheme.surfaceContainerHigh;
    final Color borderColor;
    final Color foreground;

    if (destructive) {
      borderColor = colorScheme.error.withValues(alpha: isLight ? 0.55 : 0.65);
      foreground = colorScheme.error;
    } else {
      borderColor =
          active
              ? colorScheme.primary.withValues(alpha: isLight ? 0.55 : 0.45)
              : colorScheme.outline.withValues(alpha: 0.32);
      foreground = active ? colorScheme.primary : colorScheme.onSurfaceVariant;
    }

    final showEditIcon = !destructive && detail != null && detail.isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.5),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconBuilder(foreground),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail != null && detail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: foreground.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (showEditIcon) ...[
                          const SizedBox(width: 2),
                          Icon(
                            Icons.edit_outlined,
                            size: 12,
                            color: foreground.withValues(alpha: 0.85),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showPhaseDialog() async {
    final dragonProvider = Provider.of<DragonProvider>(context, listen: false);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final unlockedPhases = dragonProvider.unlockedDragonPhases[widget.dragonId];
    if (unlockedPhases == null) {
      return;
    }

    // Get all phases from the dragon
    final dragon = dragonProvider.getDragonById(widget.dragonId);
    if (dragon == null) {
      return;
    }

    final allPhases = dragon.phaseOrder;
    // Display only unlocked phases; locked phases are hidden.
    final visiblePhases =
        allPhases
            .where((phase) => dragonProvider.hasPhase(widget.dragonId, phase))
            .toList();
    if (visiblePhases.isEmpty) {
      return;
    }

    final isLight = theme.brightness == Brightness.light;

    int? choice = await showDialog<int>(
      context: context,
      builder:
          (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: colorScheme.surface,
            child: Container(
              constraints: BoxConstraints(maxWidth: 400, maxHeight: 500),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      FaIcon(
                        FontAwesomeIcons.dragon,
                        color: colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Select Dragon Phase',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Builder(
                    builder: (ctx) {
                      final unselectedBg =
                          isLight
                              ? _lightModeUnselectedSurface(colorScheme)
                              : colorScheme.surfaceContainerHighest;
                      const cellSpacing = 12.0;

                      Widget buildPhaseCell(int i) {
                        if (i >= visiblePhases.length) {
                          return const SizedBox.shrink();
                        }
                        final phase = visiblePhases[i];
                        final isSelected = phase == selectedPhase;
                        final imageUrl = dragon.getImageForPhase(phase);
                        const fallback = 'assets/images/other/QuestionMark.png';
                        Widget imageWidget = Image.asset(
                          fallback,
                          fit: BoxFit.contain,
                        );
                        if (imageUrl.isNotEmpty) {
                          if (imageUrl.startsWith('http')) {
                            imageWidget = Image.network(
                              imageUrl,
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (_, __, ___) => Image.asset(
                                    fallback,
                                    fit: BoxFit.contain,
                                  ),
                            );
                          } else {
                            imageWidget = Image.asset(
                              imageUrl,
                              fit: BoxFit.contain,
                              errorBuilder:
                                  (_, __, ___) => Image.asset(
                                    fallback,
                                    fit: BoxFit.contain,
                                  ),
                            );
                          }
                        }
                        return Container(
                          decoration: BoxDecoration(
                            color:
                                isSelected
                                    ? colorScheme.primaryContainer
                                    : unselectedBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  isSelected
                                      ? colorScheme.primary
                                      : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => Navigator.pop(ctx, i),
                              borderRadius: BorderRadius.circular(16),
                              child: Semantics(
                                label: dragonProvider.getPhaseDisplayName(
                                  phase,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: imageWidget,
                                    ),
                                    if (isSelected)
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: Icon(
                                          Icons.check_circle,
                                          color: colorScheme.primary,
                                          size: 24,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }

                      Widget phaseSlot(int i) {
                        return Expanded(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: buildPhaseCell(i),
                          ),
                        );
                      }

                      final rows = <Widget>[];
                      for (var i = 0; i < visiblePhases.length; i += 2) {
                        if (rows.isNotEmpty) {
                          rows.add(const SizedBox(height: cellSpacing));
                        }
                        rows.add(
                          Row(
                            children: [
                              phaseSlot(i),
                              const SizedBox(width: cellSpacing),
                              phaseSlot(i + 1),
                            ],
                          ),
                        );
                      }

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: rows,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
    );

    if (choice != null && choice < visiblePhases.length) {
      final selectedPhaseValue = visiblePhases[choice];
      setState(() => selectedPhase = selectedPhaseValue);
      await dragonProvider.updateUserPreferredPhase(
        widget.dragonId,
        selectedPhaseValue,
      );
    }
  }

  void _showEnvironmentDialog() async {
    final decorationProvider = Provider.of<DragonDecorationProvider>(
      context,
      listen: false,
    );
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (decorationProvider.isLoadingEnvironments) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Loading habitats...')));
      return;
    }

    final currentEnv = decorationProvider.getCurrentEnvironment();
    final currentEnvId = currentEnv?.id ?? '';

    final isLight = theme.brightness == Brightness.light;
    final unselectedBg =
        isLight
            ? _lightModeUnselectedSurface(colorScheme)
            : colorScheme.surfaceContainerHighest;

    int? choice = await showDialog<int>(
      context: context,
      builder:
          (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: colorScheme.surface,
            child: Container(
              constraints: BoxConstraints(maxWidth: 400, maxHeight: 500),
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.landscape,
                        color: colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Select Habitat',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          // None option
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color:
                                  decorationProvider.isNoEnvironmentSelected
                                      ? colorScheme.primaryContainer
                                      : unselectedBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    decorationProvider.isNoEnvironmentSelected
                                        ? colorScheme.primary
                                        : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => Navigator.pop(context, -1),
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                  child: Row(
                                    children: [
                                      if (decorationProvider
                                          .isNoEnvironmentSelected)
                                        Icon(
                                          Icons.check_circle,
                                          color: colorScheme.primary,
                                          size: 24,
                                        )
                                      else
                                        Icon(
                                          Icons.circle_outlined,
                                          color: colorScheme.onSurfaceVariant,
                                          size: 24,
                                        ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Text(
                                          'None',
                                          style: theme.textTheme.bodyLarge?.copyWith(
                                            color:
                                                decorationProvider
                                                        .isNoEnvironmentSelected
                                                    ? colorScheme
                                                        .onPrimaryContainer
                                                    : colorScheme.onSurface,
                                            fontWeight:
                                                decorationProvider
                                                        .isNoEnvironmentSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Environment options
                          ...List.generate(
                            decorationProvider.userEnvironments.length,
                            (i) {
                              final env =
                                  decorationProvider.userEnvironments[i];
                              final isSelected = env.id == currentEnvId;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color:
                                      isSelected
                                          ? colorScheme.primaryContainer
                                          : unselectedBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color:
                                        isSelected
                                            ? colorScheme.primary
                                            : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => Navigator.pop(context, i),
                                    borderRadius: BorderRadius.circular(16),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 16,
                                      ),
                                      child: Row(
                                        children: [
                                          if (isSelected)
                                            Icon(
                                              Icons.check_circle,
                                              color: colorScheme.primary,
                                              size: 24,
                                            )
                                          else
                                            Icon(
                                              Icons.circle_outlined,
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                              size: 24,
                                            ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Text(
                                              env.name,
                                              style: theme.textTheme.bodyLarge
                                                  ?.copyWith(
                                                    color:
                                                        isSelected
                                                            ? colorScheme
                                                                .onPrimaryContainer
                                                            : colorScheme
                                                                .onSurface,
                                                    fontWeight:
                                                        isSelected
                                                            ? FontWeight.w600
                                                            : FontWeight.normal,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );

    if (choice != null) {
      decorationProvider.selectEnvironment(choice, choice == -1);

      // Save environment selection
      if (choice != -1 && choice < decorationProvider.userEnvironments.length) {
        final environmentId = decorationProvider.userEnvironments[choice].id;
        await decorationProvider.saveEnvironmentSelection(
          widget.dragonId,
          environmentId,
        );
      } else {
        await decorationProvider.saveEnvironmentSelection(widget.dragonId, "");
      }
    }
  }

  Positioned _buildSticker(
    StickerItem sticker,
    bool isSelected,
    ({double width, double height}) environmentSize,
    DragonDecorationProvider provider, {
    bool isPracticeTarget = false,
  }) {
    ThemeData theme = Theme.of(context);
    final containerSize = Size(environmentSize.width, environmentSize.height);

    return Positioned(
      left: sticker.position.dx,
      top: sticker.position.dy,
      child: GestureDetector(
        key: isPracticeTarget ? _practiceStickerKey : null,
        onTap: () {
          // Only select the sticker, don't toggle
          provider.selectSticker(sticker.id);
        },
        onLongPress: () => _removeSticker(sticker.id, provider),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onPanUpdate: (details) {
                if (isSelected) {
                  final newPosition = Offset(
                    sticker.position.dx + details.delta.dx,
                    sticker.position.dy + details.delta.dy,
                  );
                  provider.updateStickerPosition(
                    stickerId: sticker.id,
                    newPosition: newPosition,
                    containerSize: containerSize,
                  );
                }
              },
              onPanEnd: (_) async {
                final updatedSticker = provider.placedStickers.firstWhere(
                  (candidate) => candidate.id == sticker.id,
                  orElse: () => sticker,
                );
                _recordDecorationEvent('dragon_decoration_moved', {
                  'accessory_id': updatedSticker.accessoryId,
                  'position_x': updatedSticker.position.dx,
                  'position_y': updatedSticker.position.dy,
                });
                await provider.persistDecoration();
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        isSelected
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                    width: isSelected ? 3 : 1,
                  ),
                ),
                child: Image.network(
                  sticker.imageUrl,
                  width: sticker.size,
                  height: sticker.size,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            if (isSelected) ...[
              // Resize handle (bottom-right)
              Positioned(
                right: -8,
                bottom: -8,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    // Calculate new size based on drag distance
                    final newSize = sticker.size + details.delta.dx;
                    provider.updateStickerSize(sticker.id, newSize);
                  },
                  onPanEnd: (_) async {
                    final updatedSticker = provider.placedStickers.firstWhere(
                      (candidate) => candidate.id == sticker.id,
                      orElse: () => sticker,
                    );
                    _recordDecorationEvent('dragon_decoration_resized', {
                      'accessory_id': updatedSticker.accessoryId,
                      'size': updatedSticker.size,
                    });
                    await provider.persistDecoration();
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.open_with,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 24,
                    ),
                  ),
                ),
              ),
              // Layer toggle button (top-left)
              Positioned(
                left: -8,
                top: -8,
                child: GestureDetector(
                  key: isPracticeTarget ? _practiceLayerKey : null,
                  onTap: () {
                    provider.toggleStickerLayer(sticker.id);
                    _recordDecorationEvent('dragon_decoration_layer_changed', {
                      'accessory_id': sticker.accessoryId,
                      'is_behind_dragon': !sticker.isBehindDragon,
                    });
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      sticker.isBehindDragon
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDragonEditLayer({
    required ThemeData theme,
    required DragonDecorationProvider provider,
    required Rect dragonRect,
    required double dragonImageSize,
    required double currentScale,
    required Size habitatSize,
  }) {
    final colorScheme = theme.colorScheme;

    if (!_dragonEditMode) {
      return [
        Positioned(
          top: 8,
          right: 8,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () {
              provider.selectSticker(null);
              setState(() => _dragonEditMode = true);
            },
            icon: const Icon(Icons.open_with, size: 20),
            label: const Text('Move dragon'),
          ),
        ),
      ];
    }

    final maxScale = DragonPlacement.maxScaleFor(
      baseSize: dragonImageSize,
      habitatSize: habitatSize,
    );
    final sliderValue = currentScale.clamp(DragonPlacement.minScale, maxScale);
    final hasCustomPlacement = provider.dragonPlacement != null;

    void applyGesture({Offset delta = Offset.zero, double? scale}) {
      final base = (provider.dragonPlacement ?? DragonPlacement.defaultPlacement)
          .clamped(baseSize: dragonImageSize, habitatSize: habitatSize);
      final next = base
          .copyWith(
            x: base.x + DragonPlacement.normalizeDelta(delta, habitatSize).dx,
            y: base.y + DragonPlacement.normalizeDelta(delta, habitatSize).dy,
            scale: scale ?? base.scale,
          )
          .clamped(baseSize: dragonImageSize, habitatSize: habitatSize);
      provider.updateDragonPlacement(next);
    }

    return [
      // Absorbs touches so items underneath are not selected or dragged.
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: const SizedBox.expand(),
        ),
      ),
      Positioned(
        left: dragonRect.left,
        top: dragonRect.top,
        width: dragonRect.width,
        height: dragonRect.height,
        child: Semantics(
          label: 'Dragon. Drag to move, pinch or use the size slider to resize.',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (_) => _dragonGestureStartScale = currentScale,
            onScaleUpdate: (details) {
              applyGesture(
                delta: details.focalPointDelta,
                scale:
                    details.pointerCount > 1
                        ? _dragonGestureStartScale * details.scale
                        : null,
              );
            },
            onScaleEnd: (_) => _persistDragonPlacement(provider),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.primary, width: 2),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: 8,
        right: 8,
        bottom: 8,
        child: Material(
          color: colorScheme.surface.withValues(alpha: 0.94),
          elevation: 2,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
            child: Row(
              children: [
                Icon(Icons.photo_size_select_large, color: colorScheme.primary),
                Expanded(
                  child: Slider(
                    label: 'Dragon size',
                    value: sliderValue.toDouble(),
                    min: DragonPlacement.minScale,
                    max: maxScale > DragonPlacement.minScale
                        ? maxScale
                        : DragonPlacement.minScale + 0.01,
                    semanticFormatterCallback:
                        (v) => 'Dragon size ${(v * 100).round()} percent',
                    onChanged: (v) => applyGesture(scale: v),
                    onChangeEnd: (_) => _persistDragonPlacement(provider),
                  ),
                ),
                IconButton(
                  tooltip: 'Reset dragon position and size',
                  onPressed:
                      hasCustomPlacement
                          ? () => unawaited(
                            provider.resetDragonPlacement().then((_) {
                              _recordDecorationEvent(
                                'dragon_placement_reset',
                                const {},
                              );
                            }),
                          )
                          : null,
                  icon: const Icon(Icons.restart_alt),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => setState(() => _dragonEditMode = false),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Future<void> _persistDragonPlacement(DragonDecorationProvider provider) async {
    final placement = provider.dragonPlacement;
    _recordDecorationEvent('dragon_placement_changed', {
      if (placement != null) ...placement.toJson(),
    });
    await provider.persistDragonPlacement();
  }

  void _removeSticker(String id, DragonDecorationProvider provider) {
    provider.removeSticker(id);
  }

  void _recordDecorationEvent(String eventType, Map<String, dynamic> details) {
    final userId = UserStateService().currentUser?.id;
    if (userId == null) return;
    unawaited(
      _activityEvents.recordBestEffort(
        userId: userId,
        eventType: eventType,
        contextType: 'dragon',
        contextId: widget.dragonId,
        details: details,
      ),
    );
  }

  void _clearAllStickers() {
    final provider = Provider.of<DragonDecorationProvider>(
      context,
      listen: false,
    );
    provider.clearAllStickers();
  }

  String? _practiceTargetStickerId(DragonDecorationProvider provider) {
    final selectedId = provider.selectedStickerId;
    if (selectedId != null &&
        provider.placedStickers.any((s) => s.id == selectedId)) {
      return selectedId;
    }
    if (provider.placedStickers.isEmpty) return null;
    return provider.placedStickers.first.id;
  }

  Rect? _globalRectForKey(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final topLeft = box.localToGlobal(Offset.zero);
    return topLeft & box.size;
  }

  Future<void> _showTutorialDialog({
    int initialStepIndex = 0,
    DragonDecorationProvider? decorationProvider,
  }) async {
    final result = await showHabitatTutorialDialog(
      context,
      initialStepIndex: initialStepIndex,
    );
    if (!mounted || result == null) return;

    final provider =
        decorationProvider ??
        Provider.of<DragonDecorationProvider>(context, listen: false);
    await _startPractice(result.stepIndex, provider);
  }

  Future<void> _startPractice(
    int stepIndex,
    DragonDecorationProvider provider,
  ) async {
    final step = habitatTutorialSteps[stepIndex];

    // Layer tip needs a selected sticker so the arrow control is visible.
    if (step.spotlightTarget == HabitatTutorialSpotlightTarget.layerButton) {
      final targetId = _practiceTargetStickerId(provider);
      if (targetId != null) {
        provider.selectSticker(targetId);
      }
    }

    setState(() {
      _practiceStepIndex = stepIndex;
      _practiceTargetRect = null;
      _practiceTooltip = step.tooltip;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _practiceStepIndex != stepIndex) return;
      _refreshPracticeTarget(provider);
    });
  }

  void _refreshPracticeTarget(DragonDecorationProvider provider) {
    final stepIndex = _practiceStepIndex;
    if (stepIndex == null) return;
    final step = habitatTutorialSteps[stepIndex];

    GlobalKey key;
    var usingFallback = false;
    final needsSticker =
        step.spotlightTarget == HabitatTutorialSpotlightTarget.sticker ||
        step.spotlightTarget == HabitatTutorialSpotlightTarget.layerButton;

    switch (step.spotlightTarget) {
      case HabitatTutorialSpotlightTarget.habitat:
        key = _habitatKey;
        break;
      case HabitatTutorialSpotlightTarget.tray:
        key = _trayKey;
        break;
      case HabitatTutorialSpotlightTarget.sticker:
        if (provider.placedStickers.isEmpty) {
          key = _trayKey;
          usingFallback = true;
        } else {
          key = _practiceStickerKey;
        }
        break;
      case HabitatTutorialSpotlightTarget.layerButton:
        if (provider.placedStickers.isEmpty) {
          key = _trayKey;
          usingFallback = true;
        } else {
          key = _practiceLayerKey;
        }
        break;
    }

    var resolvedRect = _globalRectForKey(key);
    if (resolvedRect == null &&
        step.spotlightTarget == HabitatTutorialSpotlightTarget.layerButton &&
        provider.placedStickers.isNotEmpty) {
      resolvedRect = _globalRectForKey(_practiceStickerKey);
      usingFallback = resolvedRect == null;
    }
    resolvedRect ??=
        _globalRectForKey(_trayKey) ?? _globalRectForKey(_habitatKey);

    final showFallback =
        usingFallback || (needsSticker && provider.placedStickers.isEmpty);
    final nextTooltip = showFallback ? step.fallbackTooltip : step.tooltip;

    if (_practiceTargetRect == resolvedRect &&
        _practiceTooltip == nextTooltip) {
      return;
    }

    setState(() {
      _practiceTargetRect = resolvedRect;
      _practiceTooltip = nextTooltip;
    });
  }

  Future<void> _endPractice({required bool reopenTutorial}) async {
    final stepIndex = _practiceStepIndex ?? 0;
    setState(() {
      _practiceStepIndex = null;
      _practiceTargetRect = null;
      _practiceTooltip = '';
    });
    if (!reopenTutorial || !mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!mounted) return;
    await _showTutorialDialog(initialStepIndex: stepIndex);
  }

  void _handleStickerDrop(
    DragTargetDetails details,
    double dragonSize,
    ({double height, double width}) environmentSize,
    DragonDecorationProvider provider,
  ) {
    final data = details.data;
    const stickerSize = 48.0;

    // Convert screen drop position to habitat-local coordinates
    Offset dropPosition = Offset.zero;
    final renderBox =
        _habitatKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      final localOffset = renderBox.globalToLocal(details.offset);
      dropPosition = provider.calculateDropPosition(
        screenOffset: localOffset,
        dragonSize: Size(dragonSize, dragonSize),
        environmentSize: Size(environmentSize.width, environmentSize.height),
        screenSize: MediaQuery.of(context).size,
        dragonPosition: Offset.zero,
        stickerSize: stickerSize,
      );
    } else {
      // Fallback: center of habitat, constrained
      dropPosition = provider.calculateDropPosition(
        screenOffset: Offset(
          environmentSize.width / 2 - stickerSize / 2,
          environmentSize.height / 2 - stickerSize / 2,
        ),
        dragonSize: Size(dragonSize, dragonSize),
        environmentSize: Size(environmentSize.width, environmentSize.height),
        screenSize: MediaQuery.of(context).size,
        dragonPosition: Offset.zero,
        stickerSize: stickerSize,
      );
    }

    // Create an Item object from the drag data
    final item = Item(
      id: data['id'].toString(),
      type: ItemType.item,
      name: data['name'],
      imageUrl: data['image'],
      cost: 0,
      // Add other required properties based on your Item model
    );

    // Add the sticker using the provider
    provider.addSticker(item: item, position: dropPosition, size: stickerSize);
  }

  void _showNameDialog(DragonProvider dragonProvider) {
    final TextEditingController nameController = TextEditingController(
      text: dragonProvider.getDragonById(widget.dragonId)?.name ?? '',
    );

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Change Dragon Name'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      // labelText: 'Dragon Name',
                      hintText: 'Enter Your Dragon\'s Name',
                      counterText: '${nameController.text.length}/10',
                      errorText:
                          nameController.text.length > 10
                              ? 'Name cannot be longer than 10 characters'
                              : null,
                    ),
                    autofocus: true,
                    maxLength: 10,
                    onChanged: (value) {
                      setState(() {}); // Update counter and error text
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed:
                      nameController.text.trim().isEmpty ||
                              nameController.text.length > 10
                          ? null // Disable button if name is empty or too long
                          : () async {
                            try {
                              await dragonProvider.updateDragonName(
                                widget.dragonId,
                                nameController.text,
                              );
                              if (mounted) Navigator.pop(context);
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            }
                          },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

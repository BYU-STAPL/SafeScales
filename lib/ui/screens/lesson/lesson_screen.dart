import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/models/lesson_progress.dart';
import 'package:safe_scales/models/question.dart';
import 'package:safe_scales/services/activity_event_service.dart';
import 'package:safe_scales/services/user_state_service.dart';
import 'package:safe_scales/ui/screens/post_quiz/post_quiz_screen.dart';
import 'package:safe_scales/ui/screens/pre_quiz/pre_quiz_screen.dart';
import 'package:safe_scales/ui/screens/reading/reading_activity_screen.dart';
import 'package:safe_scales/ui/screens/review_set/review_screen.dart';

import '../../../models/lesson.dart';
import '../../../themes/app_theme.dart';
import '../../../providers/course_provider.dart';
import '../../../providers/dragon_provider.dart';
import '../../widgets/dragon_image_widget.dart';

class LessonScreen extends StatefulWidget {
  final String moduleId;
  final String? topic; // Keep for backward compatibility

  const LessonScreen({super.key, required this.moduleId, this.topic});

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with WidgetsBindingObserver {
  Lesson? _lesson; // Make nullable
  LessonProgress? _lessonProgress; // Make nullable
  bool _isLoading = true; // Add loading state
  bool _initialized = false;
  final ActivityEventService _activityEvents = ActivityEventService();
  final Stopwatch _lessonPageStopwatch = Stopwatch();
  DateTime? _lessonPageStartedAt;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _initializeData();
    }
  }

  Future<void> _initializeData() async {
    if (!mounted) return;

    final courseProvider = Provider.of<CourseProvider>(context, listen: false);

    // Check if provider is initialized
    if (!courseProvider.isInitialized) {
      await courseProvider.initialize();
    }

    setState(() {
      _lesson = courseProvider.lessons[widget.moduleId];
      _lessonProgress = courseProvider.lessonProgress[widget.moduleId];
    });

    // If either lesson or progress is null, show error
    if (_lesson == null || _lessonProgress == null) {
      if (mounted) {
        // Schedule the SnackBar to show after the current frame
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            // Check mounted again as this runs later
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Lesson not found or not properly initialized',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                backgroundColor: Theme.of(context).colorScheme.errorContainer,
              ),
            );
            Navigator.pop(context);
          }
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
      _startLessonPageTracking();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _finishLessonPageTracking();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _isForeground = false;
      _pauseLessonPageTracking();
    } else if (state == AppLifecycleState.resumed) {
      _isForeground = true;
      _resumeLessonPageTracking();
    }
  }

  void _startLessonPageTracking() {
    if (_lessonPageStartedAt != null) return;
    _lessonPageStartedAt = DateTime.now();
    if (_isForeground) _lessonPageStopwatch.start();
    unawaited(
      _recordLessonPageEvent(
        'lesson_page_opened',
        details: {'lesson_title': _lesson?.title},
        occurredAt: _lessonPageStartedAt,
      ),
    );
  }

  void _pauseLessonPageTracking() {
    if (_lessonPageStopwatch.isRunning) _lessonPageStopwatch.stop();
  }

  void _resumeLessonPageTracking() {
    if (_lessonPageStartedAt != null &&
        _isForeground &&
        !_lessonPageStopwatch.isRunning) {
      _lessonPageStopwatch.start();
    }
  }

  void _finishLessonPageTracking() {
    final startedAt = _lessonPageStartedAt;
    if (startedAt == null) return;
    _pauseLessonPageTracking();
    unawaited(
      _recordLessonPageEvent(
        'lesson_page_duration',
        occurredAt: DateTime.now(),
        details: {
          'started_at': startedAt.toUtc().toIso8601String(),
          'active_duration_ms': _lessonPageStopwatch.elapsedMilliseconds,
        },
      ),
    );
    _lessonPageStartedAt = null;
  }

  Future<void> _recordLessonPageEvent(
    String eventType, {
    required Map<String, dynamic> details,
    DateTime? occurredAt,
  }) async {
    final userId = UserStateService().currentUser?.id;
    if (userId == null) return;
    await _activityEvents.recordBestEffort(
      userId: userId,
      eventType: eventType,
      contextType: 'lesson',
      contextId: widget.moduleId,
      details: details,
      occurredAt: occurredAt,
    );
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);

    return Consumer2<DragonProvider, CourseProvider>(
      builder: (context, dragonProvider, courseProvider, child) {
        if (_isLoading || _lesson == null || _lessonProgress == null) {
          return Scaffold(
            appBar: AppBar(
              title: Text(widget.topic ?? 'Loading...'),
              centerTitle: true,
              backgroundColor: Colors.transparent,
              elevation: 0,
              foregroundColor: theme.colorScheme.onSurface,
            ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        return Scaffold(
          backgroundColor: theme.colorScheme.surface,
          appBar: AppBar(
            title: Text(
              widget.topic ?? _lesson!.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: theme.colorScheme.onSurface,
            scrolledUnderElevation: 0,
          ),
          body:
              courseProvider.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        _buildLessonOverviewCard(dragonProvider),
                        const SizedBox(height: 28),
                        Text(
                          'Activities',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildReadingCard(
                          isUnlocked: _lessonProgress!.isPreQuizComplete,
                        ),
                        const SizedBox(height: 12),
                        _buildActivityCard(
                          title: 'Quiz',
                          description: 'Test what you\'ve learned',
                          isCompleted: _lessonProgress!.isPostQuizComplete(),
                          isUnlocked: _lessonProgress!.isReadingComplete,
                          onTap: () => _startQuiz(_lesson!.postQuiz),
                        ),
                        const SizedBox(height: 24),
                        _buildNextLessonAndReviewSection(courseProvider),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
        );
      },
    );
  }

  Widget _buildLessonOverviewCard(DragonProvider dragonProvider) {
    final theme = Theme.of(context);
    final dragon = dragonProvider.getDragonByModuleId(widget.moduleId);
    final phaseName =
        dragon != null
            ? dragonProvider.getPhaseDisplayName(
              dragonProvider.getDragonHighestPhase(dragon.id),
            )
            : 'Egg';
    final growthCount =
        (_lessonProgress!.isPreQuizComplete ? 1 : 0) +
        (_lessonProgress!.isReadingComplete ? 1 : 0) +
        (_lessonProgress!.isPostQuizComplete() ? 1 : 0);
    final bestScore = _lessonProgress!.getHighestPostQuizScore();
    final hasPostQuizAttempts = _lessonProgress!.postQuizAttempts.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.12),
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final imageSize = constraints.maxWidth * 0.5;
          return Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: imageSize,
                  height: imageSize,
                  child: DragonImageWidget(
                    moduleId: widget.moduleId,
                    size: imageSize,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      phaseName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          'Progress ',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        ...List.generate(3, (i) {
                          final filled = i < growthCount;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    filled
                                        ? theme.colorScheme.primary.withValues(
                                          alpha: 0.7,
                                        )
                                        : theme.colorScheme.outline.withValues(
                                          alpha: 0.25,
                                        ),
                              ),
                            ),
                          );
                        }),
                        Text(
                          '$growthCount/3',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        hasPostQuizAttempts
                            ? 'Best Quiz: ${bestScore.toInt()}%'
                            : 'Best Quiz: --',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildActivityCard({
    required String title,
    required String description,
    required bool isCompleted,
    required bool isUnlocked,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isLocked = !isUnlocked;
    final IconData leadingIcon =
        title == 'Reading' ? Icons.article_outlined : Icons.quiz_outlined;

    final bgColor =
        isCompleted
            ? theme.colorScheme.paleGreen
            : isLocked
            ? theme.colorScheme.surfaceContainerLow
            : theme.colorScheme.surfaceContainerLowest;
    final borderColor =
        isCompleted
            ? theme.colorScheme.green
            : isLocked
            ? theme.colorScheme.outline.withValues(alpha: 0.15)
            : theme.colorScheme.outline.withValues(alpha: 0.2);
    final iconBgColor =
        isLocked
            ? theme.colorScheme.outline.withValues(alpha: 0.12)
            : isCompleted
            ? theme.colorScheme.green
            : theme.colorScheme.primary.withValues(alpha: 0.1);
    final iconColor =
        isLocked
            ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7)
            : isCompleted
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: isCompleted ? 2 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLocked ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isCompleted ? Icons.check_rounded : leadingIcon,
                    size: 18,
                    color: iconColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color:
                              isLocked
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.9,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLocked)
                  Icon(
                    Icons.lock_outline,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.5,
                    ),
                  )
                else
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.6,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNextLessonAndReviewSection(CourseProvider courseProvider) {
    final theme = Theme.of(context);
    final isLessonComplete = courseProvider.isLessonCompleted(widget.moduleId);
    final nextLesson = courseProvider.getNextLesson(widget.moduleId);

    if (!isLessonComplete) {
      return Column(
        children: [
          Text(
            'Complete all activities to unlock the next lesson and review',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _buildLockedActionCard(
            title: 'Next Lesson',
            subtitle: nextLesson?.title ?? 'Next Lesson Name',
          ),
          const SizedBox(height: 12),
          _buildLockedActionCard(
            title: 'Review this Lesson',
            subtitle: 'Test what you\'ve learned',
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildNextLessonButton(courseProvider, nextLesson),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Divider(
                color: theme.colorScheme.outline.withValues(alpha: 0.5),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'OR',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: Divider(
                color: theme.colorScheme.outline.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildReviewButton(),
      ],
    );
  }

  Widget _buildLockedActionCard({
    required String title,
    required String subtitle,
  }) {
    final theme = Theme.of(context);
    final IconData leadingIcon =
        title == 'Next Lesson'
            ? Icons.cast_for_education_outlined
            : Icons.assignment_outlined;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              leadingIcon,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.lock_outline,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildNextLessonButton(
    CourseProvider courseProvider,
    Lesson? nextLesson,
  ) {
    final theme = Theme.of(context);
    final nextLessonId = courseProvider.getNextLessonInSequence(
      widget.moduleId,
    );
    final canNavigate = nextLessonId != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap:
            canNavigate && nextLesson != null
                ? () {
                  final nextProgress =
                      courseProvider.lessonProgress[nextLessonId];
                  final preQuizComplete =
                      nextProgress?.isPreQuizComplete ?? false;

                  if (preQuizComplete) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => LessonScreen(
                              moduleId: nextLessonId,
                              topic: nextLesson.title,
                            ),
                      ),
                    );
                  } else {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder:
                            (context) => PreQuizScreen(
                              moduleId: nextLessonId,
                              questionSet: nextLesson.preQuiz,
                            ),
                      ),
                    );
                  }
                }
                : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                Icons.cast_for_education_outlined,
                color: theme.colorScheme.onPrimary,
                size: 20,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Next Lesson',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nextLesson?.title ?? 'Next Lesson Name',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onPrimary.withValues(
                          alpha: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: theme.colorScheme.onPrimary,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToReview() async {
    final courseProvider = Provider.of<CourseProvider>(context, listen: false);
    final questionSet = await courseProvider.getReviewQuestionSetForLesson(
      widget.moduleId,
    );

    if (!mounted) return;

    if (questionSet == null || questionSet.questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'The Teacher has not created a review set for this lesson',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    _pauseLessonPageTracking();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) =>
                ReviewScreen(
                  questionSet: questionSet,
                  lessonId: widget.moduleId,
                  needToShowShop: true,
                ),
      ),
    );
    _resumeLessonPageTracking();

    if (mounted) {
      final cp = Provider.of<CourseProvider>(context, listen: false);
      await cp.loadSingleLessonProgress(widget.moduleId);
      try {
        await cp.loadReviewSetCompletionCount(widget.moduleId);
      } catch (error) {
        debugPrint('Failed to refresh review-set progress: $error');
      }
      setState(() {
        _lessonProgress = cp.lessonProgress[widget.moduleId];
      });
    }
  }

  Widget _buildReviewButton() {
    final theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _navigateToReview,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.assignment_outlined,
                color: theme.colorScheme.onPrimaryContainer,
                size: 20,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Review this Lesson',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Test what you\'ve learned',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: theme.colorScheme.onPrimaryContainer,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadingCard({required bool isUnlocked}) {
    return _buildActivityCard(
      title: 'Reading',
      description: 'Learn about ${widget.topic ?? _lesson!.title}',
      isCompleted: _lessonProgress!.isReadingComplete,
      isUnlocked: isUnlocked,
      onTap: () => _navigateToReading(),
    );
  }

  void _navigateToReading() async {
    setState(() => _isLoading = true);

    _pauseLessonPageTracking();
    final completed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ReadingActivityScreen(moduleId: widget.moduleId),
      ),
    );
    _resumeLessonPageTracking();

    if (!mounted) return;

    if (completed == true) {
      if (!mounted) return;
      try {
        final courseProvider = Provider.of<CourseProvider>(
          context,
          listen: false,
        );
        final dragonProvider = Provider.of<DragonProvider>(
          context,
          listen: false,
        );
        await courseProvider.loadSingleLessonProgress(widget.moduleId);
        await dragonProvider.updateAllDragonProgress();

        if (mounted) {
          setState(() {
            _lessonProgress = courseProvider.lessonProgress[widget.moduleId];
            _isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error updating progress: $e',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onError,
                ),
              ),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    } else {
      setState(() => _isLoading = false);
    }
  }

  void _startQuiz(QuestionSet quiz) {
    // Check if quiz has no questions
    if (quiz.questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'This quiz is not available yet',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    // Check if quiz is being attempted before reading is completed
    if (quiz.activityType == ActivityType.postQuiz &&
        !_lessonProgress!.isReadingComplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please complete the Reading activity first',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    final quizScreen = PostQuizScreen(
      moduleId: widget.moduleId,
      questionSet: quiz,
    );

    setState(() {
      _isLoading = true; // Show loading state
    });

    _pauseLessonPageTracking();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => quizScreen),
    ).then((completed) async {
      _resumeLessonPageTracking();
      if (completed == true) {
        if (!mounted) return;
        final courseProvider = Provider.of<CourseProvider>(
          context,
          listen: false,
        );
        final dragonProvider = Provider.of<DragonProvider>(
          context,
          listen: false,
        );

        try {
          await courseProvider.loadSingleLessonProgress(widget.moduleId);
          await dragonProvider.updateDragonPhases(widget.moduleId);

          if (mounted) {
            setState(() {
              _lessonProgress = courseProvider.lessonProgress[widget.moduleId];
              _isLoading = false;
            });
          }
        } catch (e) {
          if (mounted) {
            setState(() => _isLoading = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Error updating progress: $e',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onError,
                  ),
                ),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            );
          }
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    });
  }
}

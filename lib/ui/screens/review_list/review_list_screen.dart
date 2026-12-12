import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/models/review_set_entry.dart';
import 'package:safe_scales/providers/course_provider.dart';
import 'package:safe_scales/services/user_state_service.dart';
import 'package:safe_scales/services/activity_event_service.dart';
import 'package:safe_scales/ui/screens/review_set/review_screen.dart';
import 'package:safe_scales/ui/widgets/dragon_image_widget.dart';

class ReviewListScreen extends StatelessWidget {
  const ReviewListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<CourseProvider>(
      builder: (context, courseProvider, _) {
        if (courseProvider.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!courseProvider.isReviewSetProgressLoaded) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Unable to load review-set progress: '
                      '${courseProvider.error ?? 'Please try again.'}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: courseProvider.loadCourseContent,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final entries = courseProvider.getReviewSetEntries();

        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 25,
                vertical: 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    'Complete review sets from finished lessons to reinforce key concepts and improve retention.',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 24),
                  if (entries.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.quiz_outlined,
                              size: 64,
                              color: theme.colorScheme.outline,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No review sets available yet.\nComplete lessons to unlock them.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _ReviewSetCard(
                          entry: entry,
                          onTap: () => _handleTap(context, entry),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleTap(BuildContext context, ReviewSetEntry entry) async {
    if (!entry.isUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Complete this lesson to unlock',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    final questionSet = entry.questionSet;
    if (questionSet == null || questionSet.questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'A review set is not available for this lesson.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onInverseSurface,
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.inverseSurface,
        ),
      );
      return;
    }

    final userId = UserStateService().currentUser?.id;
    if (userId != null) {
      try {
        await ActivityEventService().record(
          userId: userId,
          eventType: 'review_lesson_selected',
          contextType: 'lesson',
          contextId: entry.lessonId,
          details: {
            'review_set_id': questionSet.id,
            'lesson_title': entry.title,
          },
        );
      } catch (error) {
        debugPrint('Failed to log selected review lesson: $error');
      }
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ReviewScreen(
              questionSet: questionSet,
              lessonId: entry.lessonId,
              needToShowShop: true,
            ),
      ),
    );

    if (context.mounted) {
      final courseProvider = Provider.of<CourseProvider>(
        context,
        listen: false,
      );
      await courseProvider.loadSingleLessonProgress(entry.lessonId);
      try {
        await courseProvider.loadReviewSetCompletionCount(entry.lessonId);
      } catch (error) {
        debugPrint('Failed to refresh review-set progress: $error');
      }
    }
  }
}

class _ReviewSetCard extends StatelessWidget {
  final ReviewSetEntry entry;
  final VoidCallback onTap;

  const _ReviewSetCard({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardBg = theme.colorScheme.surface;
    final textColor = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;

    String subtitle;
    if (entry.isUnlocked && entry.questionSet != null) {
      final count = entry.questionSet!.questions.length;
      subtitle = count == 1 ? '1 question' : '$count questions';
    } else {
      subtitle = 'Complete this lesson to unlock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primary.withValues(alpha: 0.5), width: 2),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            children: [
              DragonImageWidget(
                moduleId: entry.lessonId,
                size: 40,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: textColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              if (!entry.isUnlocked)
                Image.asset(
                  'assets/images/other/lock.png',
                  width: 40,
                  height: 40,
                  color: textColor.withValues(alpha: 0.5),
                )
              else
                Icon(
                  Icons.arrow_forward_ios,
                  size: 15,
                  color: textColor.withValues(alpha: 0.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

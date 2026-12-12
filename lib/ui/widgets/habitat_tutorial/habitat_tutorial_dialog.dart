import 'package:flutter/material.dart';

import 'habitat_tutorial_demo.dart';
import 'habitat_tutorial_steps.dart';

/// Result when the user taps Try it on a tutorial card.
class HabitatTutorialTryItResult {
  const HabitatTutorialTryItResult({required this.stepIndex});

  final int stepIndex;
}

Future<HabitatTutorialTryItResult?> showHabitatTutorialDialog(
  BuildContext context, {
  int initialStepIndex = 0,
}) {
  return showDialog<HabitatTutorialTryItResult>(
    context: context,
    builder:
        (context) => HabitatTutorialDialog(initialStepIndex: initialStepIndex),
  );
}

class HabitatTutorialDialog extends StatefulWidget {
  const HabitatTutorialDialog({super.key, this.initialStepIndex = 0});

  final int initialStepIndex;

  @override
  State<HabitatTutorialDialog> createState() => _HabitatTutorialDialogState();
}

class _HabitatTutorialDialogState extends State<HabitatTutorialDialog> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialStepIndex.clamp(
      0,
      habitatTutorialSteps.length - 1,
    );
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    final clamped = index.clamp(0, habitatTutorialSteps.length - 1);
    _pageController.animateToPage(
      clamped,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.85;
    final step = habitatTutorialSteps[_currentIndex];
    final canPrev = _currentIndex > 0;
    final canNext = _currentIndex < habitatTutorialSteps.length - 1;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: colorScheme.surface,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 400, maxHeight: maxDialogHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous tip',
                    onPressed: canPrev ? () => _goTo(_currentIndex - 1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: colorScheme.primary,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.school_outlined,
                              color: colorScheme.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Tutorial',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_currentIndex + 1} of ${habitatTutorialSteps.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next tip',
                    onPressed: canNext ? () => _goTo(_currentIndex + 1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: colorScheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 168,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: habitatTutorialSteps.length,
                          onPageChanged: (index) {
                            setState(() => _currentIndex = index);
                          },
                          itemBuilder: (context, index) {
                            final pageStep = habitatTutorialSteps[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: HabitatTutorialDemo(
                                demoType: pageStep.demoType,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(habitatTutorialSteps.length, (
                          i,
                        ) {
                          final active = i == _currentIndex;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: active ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color:
                                  active
                                      ? colorScheme.primary
                                      : colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        step.title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        step.body,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                  const Spacer(),
                  FilledButton.tonal(
                    onPressed: () {
                      Navigator.pop(
                        context,
                        HabitatTutorialTryItResult(stepIndex: _currentIndex),
                      );
                    },
                    child: const Text('Try it'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

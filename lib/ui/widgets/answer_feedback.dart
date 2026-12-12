import 'package:flutter/material.dart';

import 'styled_markdown.dart';

/// Shared correct/incorrect feedback used by review sets and reading checkpoints.
class ReviewAnswerFeedback extends StatelessWidget {
  const ReviewAnswerFeedback({
    super.key,
    required this.isCorrect,
    required this.explanation,
  });

  final bool isCorrect;
  final String explanation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        isCorrect ? theme.colorScheme.secondary : theme.colorScheme.error;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  isCorrect ? Icons.check_circle : Icons.error,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isCorrect ? 'Correct!' : 'Incorrect, try again.',
                    style: theme.textTheme.labelLarge?.copyWith(color: color),
                  ),
                ),
              ],
            ),
            if (explanation.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              StyledMarkdown(data: explanation),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Confirms abandoning an in-progress quiz, survey, or review.
/// Returns `true` only when the user chooses Leave.
Future<bool> showLeaveActivityDialog(
  BuildContext context, {
  required String title,
}) async {
  final theme = Theme.of(context);

  final result = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text(title),
        backgroundColor: theme.colorScheme.surfaceDim,
        content: Text(
          'Your answers won\'t be saved if you leave now.',
          style: theme.textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Stay',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Leave',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      );
    },
  );

  return result == true;
}

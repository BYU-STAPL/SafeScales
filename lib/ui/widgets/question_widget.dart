import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:safe_scales/models/question.dart';

import '../../themes/app_theme.dart';
import 'styled_markdown.dart';

class QuestionWidget extends StatefulWidget {
  final Question question;
  final List<int> selectedAnswers;
  final Function(List<int>) onAnswerChanged;
  final bool showCorrectAnswer;
  final bool showExplanation;
  final bool isResponseLocked;

  const QuestionWidget({
    super.key,
    required this.question,
    required this.selectedAnswers,
    required this.onAnswerChanged,
    required this.showCorrectAnswer,
    required this.isResponseLocked,
    this.showExplanation = false,
  });

  @override
  _QuestionWidgetState createState() => _QuestionWidgetState();
}

class _QuestionWidgetState extends State<QuestionWidget> {
  final double optionPadding = 15;
  final double optionMargin = 10;

  /// Font scale for quiz question and options (reduced from base for better fit)
  static const double _quizFontScale = 0.88;
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(QuestionWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset scroll position when question changes
    if (oldWidget.question != widget.question) {
      // Use post-frame callback to ensure scroll reset happens after widget rebuilds
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          // Reset main scroll controller if it has clients
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0);
          }
        }
      });
    }
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'copy_explanation':
        _copyToClipboard(widget.question.explanationForDisplay());
        break;
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);

    Question question = widget.question;

    final shouldShowExplanation = _shouldShowExplanation(question);

    final hasImageInText = StyledMarkdown.containsImage(question.text ?? '');
    final hasImageInQuestion = StyledMarkdown.containsImage(question.questionText);
    final hasImage = hasImageInText || hasImageInQuestion;

    final instructionStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontStyle: FontStyle.italic,
      color: theme.colorScheme.outline,
      fontSize: (theme.textTheme.bodySmall?.fontSize ?? 15) * _quizFontScale,
    );
    Text instructionText = Text(
      'Choose one option:',
      style: instructionStyle,
    );

    if (question.isMultipleAnswer) {
      instructionText = Text(
        'Select all that apply:',
        style: instructionStyle,
      );
    }

    // Different layout when images are present
    if (hasImage) {
      return SingleChildScrollView(
        controller: _scrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (question.text != null) ...[
              // Extra Text exists with image
              Container(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: StyledMarkdown(
                  data: question.text!,
                  fontSizeScale: AppTheme.fontSizeScale * _quizFontScale,
                ),
              ),
            ],

            // Question with image - no spacer, better spacing
            Container(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: StyledMarkdown(
                data: question.questionText,
                fontSizeScale: AppTheme.fontSizeScale * _quizFontScale,
              ),
            ),

            SizedBox(height: 24),

            instructionText,

            buildOptions(),

            // Show explanation after user answers (when response is locked or we have answers)
            if (shouldShowExplanation) _buildExplanationSection(),
          ],
        ),
      );
    }

    // Original layout when no images
    return SingleChildScrollView(
      controller: _scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (question.text != null) ...[
            // Extra Text exists, show it first
            Container(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: StyledMarkdown(
                data: question.text!,
                fontSizeScale: AppTheme.fontSizeScale,
              ),
            ),
          ],

          StyledMarkdown(
            data: question.questionText,
            fontSizeScale: AppTheme.fontSizeScale * _quizFontScale,
          ),

          SizedBox(height: 20),

          instructionText,

          buildOptions(),

          // Show explanation after user answers (when response is locked or we have answers)
          if (shouldShowExplanation) _buildExplanationSection(),
        ],
      ),
    );
    //   ),
    // );
  }

  bool _shouldShowExplanation(Question question) {
    if (!widget.showExplanation) return false;
    // Only reveal after the response is locked so learners cannot peek mid-attempt.
    if (!widget.isResponseLocked) return false;
    // Prefer authored text; fall back to correct-answer label when revealing.
    return question.explanation.trim().isNotEmpty || widget.showCorrectAnswer;
  }

  /// Tighter spacing when many options share the screen (up to 8); the
  /// question area scrolls, so nothing is clipped either way.
  double _optionMarginFor(Question question) =>
      question.options.length > 5 ? optionMargin * 0.6 : optionMargin;

  GestureDetector buildOption(
    List<int> selectedAnswers,
    Question question,
    bool isSelected,
    int index,
    String option,
  ) {
    ThemeData theme = Theme.of(context);
    final revealAnswers =
        widget.showCorrectAnswer && widget.isResponseLocked;
    final isCorrectOption = question.correctAnswerIndices.contains(index);

    Color? backgroundColor;
    Color iconColor;
    if (revealAnswers) {
      if (isCorrectOption) {
        backgroundColor = theme.colorScheme.green.withValues(alpha: 0.18);
        iconColor = theme.colorScheme.green;
      } else if (isSelected) {
        backgroundColor = theme.colorScheme.red.withValues(alpha: 0.18);
        iconColor = theme.colorScheme.red;
      } else {
        backgroundColor = theme.colorScheme.surfaceDim;
        iconColor = theme.colorScheme.onSurface.withValues(alpha: 0.4);
      }
    } else if (isSelected) {
      backgroundColor = theme.colorScheme.primaryContainer;
      iconColor = theme.colorScheme.primary;
    } else if (widget.isResponseLocked) {
      backgroundColor = theme.colorScheme.surfaceDim;
      iconColor = theme.colorScheme.onSurface.withValues(alpha: 0.4);
    } else {
      backgroundColor = null;
      iconColor = theme.colorScheme.primary;
    }

    return GestureDetector(
      onTap:
          widget.isResponseLocked
              ? null
              : () {
                List<int> newAnswers = List.from(selectedAnswers);

                if (question.isMultipleAnswer) {
                  if (isSelected) {
                    newAnswers.remove(index);
                  } else {
                    newAnswers.add(index);
                  }
                } else {
                  newAnswers = [index];
                }

                widget.onAnswerChanged(newAnswers);
              },
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: _optionMarginFor(question)),
        padding: EdgeInsets.all(optionPadding),
        // Keep every option a comfortable tap target even for very short
        // text, while letting long text, images and markdown grow the row.
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: backgroundColor,
          border:
              revealAnswers && isCorrectOption
                  ? Border.all(color: theme.colorScheme.green, width: 1.5)
                  : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
                question.isMultipleAnswer
                    ? (isSelected || (revealAnswers && isCorrectOption)
                        ? Icons.check_box
                        : Icons.check_box_outline_blank_rounded)
                    : (isSelected || (revealAnswers && isCorrectOption)
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked),
                color: iconColor,
              ),
            SizedBox(width: 12),
            Expanded(
              child: StyledMarkdown(
                data: option,
                fontSizeScale: AppTheme.fontSizeScale * _quizFontScale,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildOptions() {
    double fontScale = AppTheme.fontSizeScale;

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: 10 * fontScale,
        horizontal: 0,
      ),
      child: Column(
        children: List.generate(
          widget.question.options.length,
          (index) {
            final option = widget.question.options[index];
            final isSelected = widget.selectedAnswers.contains(index);
            return buildOption(
              widget.selectedAnswers,
              widget.question,
              isSelected,
              index,
              option,
            );
          },
        ),
      ),
    );
  }

  Widget _buildExplanationSection() {
    ThemeData theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Explanation:',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert,
                  color: theme.colorScheme.primary.withValues(alpha: 0.6),
                  size: 20,
                ),
                onSelected: (value) {
                  _handleMenuAction(value);
                },
                itemBuilder: (BuildContext context) => [
                  PopupMenuItem<String>(
                    value: 'copy_explanation',
                    child: Row(
                      children: [
                        Icon(Icons.copy, size: 18),
                        SizedBox(width: 8),
                        Text('Copy Explanation'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          StyledMarkdown(
            data: widget.question.explanationForDisplay(),
            fontSizeScale: AppTheme.fontSizeScale,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/providers/shop_provider.dart';
import 'package:safe_scales/themes/app_theme.dart';
import 'package:safe_scales/ui/screens/review_set/review_screen.dart';

import '../../models/lesson.dart';
import '../../models/sticker_item_model.dart';
import '../../providers/course_provider.dart';
import '../widgets/shop_item_card.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool isItemsTabSelected = true;

  int? selectedIndex; // Track selected item index
  String? selectedLessonIndex; // Track selected lesson in popup

  bool showLessonDialog = false;
  bool isLoading = true;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();

    // Use addPostFrameCallback to ensure initialization happens after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeData();
    });
  }

  Future<void> _initializeData() async {
    if (_isInitialized) return;

    final shopProvider = Provider.of<ShopProvider>(context, listen: false);

    try {
      // Only initialize if not already initialized
      // Since AppDependencies already calls initialize(), we might not need this
      if (!shopProvider.isLoading) {
        await shopProvider.initialize();
      }

      _isInitialized = true;
    } catch (e) {
      debugPrint('Initialization error: $e');
    }
  }

  Future<void> _handlePurchase() async {
    if (selectedIndex == null) return;

    // Show completed modules popup first
    setState(() {
      showLessonDialog = true;
      selectedLessonIndex = null;
    });
  }

  Future<void> _completePurchase() async {
    if (selectedIndex == null || selectedLessonIndex == null) return;

    final shopProvider = Provider.of<ShopProvider>(context, listen: false);

    try {
      // Hide module selection dialog before starting the revision quiz
      setState(() {
        showLessonDialog = false;
      });

      // Start the revision quiz for the selected module
      final bool passedReviewSet = await _startReviewSet(selectedLessonIndex!);

      if (!mounted) return;

      if (!passedReviewSet) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 2),
            content: Text('Review set not completed. Unlock cancelled.'),
          ),
        );
        setState(() {
          selectedLessonIndex = null;
        });
        return;
      }

      // Proceed with the purchase using the provider
      final PurchaseResult result = await shopProvider.purchaseItemByIndex(
        selectedIndex!,
        !isItemsTabSelected,
      );

      if (!mounted) return;

      if (result.isSuccess) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));

        // Reset selected index since the item is no longer available
        setState(() {
          selectedIndex = null;
        });
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      }

      setState(() {
        selectedLessonIndex = null;
      });
    } catch (e) {
      debugPrint('Error during purchase: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));

      setState(() {
        selectedLessonIndex = null;
      });
    }
  }

  Future<bool> _startReviewSet(String lessonId) async {
    try {
      final shopProvider = Provider.of<ShopProvider>(context, listen: false);
      final courseProvider = Provider.of<CourseProvider>(
        context,
        listen: false,
      );

      // Get the review question set for the lesson using the course provider/service
      final questionSet = await courseProvider.getReviewQuestionSetForLesson(
        lessonId,
      );

      if (!mounted) return false;

      bool result = false;
      Item? selectedItem = shopProvider.getItemByIndex(
        selectedIndex!,
        !isItemsTabSelected,
      );

      if (questionSet == null || questionSet.questions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: Duration(seconds: 2),
            content: Text(
              'The Teacher has not created a review set for this lesson',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onInverseSurface,
              ),
            ),
            backgroundColor: Theme.of(context).colorScheme.inverseSurface,
          ),
        );

        return false;
      } else {
        result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (context) => ReviewScreen(
                  questionSet: questionSet,
                  lessonId: lessonId,
                  image: selectedItem?.imageUrl,
                  needToShowShop: false,
                ),
          ),
        );
      }

      // ReviewScreen returns true on completion
      if (result == true) {
        try {
          await courseProvider.loadReviewSetCompletionCount(lessonId);
        } catch (error) {
          debugPrint('Failed to refresh review-set progress: $error');
        }
      }
      return result == true;
    } catch (e) {
      debugPrint('Error starting review set: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load review set')),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return Consumer2<ShopProvider, CourseProvider>(
      builder: (context, shopProvider, courseProvider, child) {
        final items =
            isItemsTabSelected
                ? shopProvider.availableItems
                : shopProvider.availableEnvironments;

        return Stack(
          children: [
            Scaffold(
              key: _scaffoldKey,
              backgroundColor: colors.surface,
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildToggleButtons(context, shopProvider),
                      const SizedBox(height: 18),
                      _buildIntroHeader(theme, shopProvider),
                      const SizedBox(height: 18),
                      _buildShop(items, shopProvider.isLoading),
                      if (selectedIndex != null) _buildUnlockBar(theme),
                    ],
                  ),
                ),
              ),
            ),
            if (showLessonDialog) _buildLessonDialog(theme, courseProvider),
          ],
        );
      },
    );
  }

  Widget _buildIntroHeader(ThemeData theme, ShopProvider shopProvider) {
    final ColorScheme colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.22),
                width: 1,
              ),
            ),
            child: Text(
              'Earn items and habitats for your dragons by completing review sets from finished lessons.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onPrimaryContainer,
                height: 1.35,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Material(
            color: Colors.transparent,
            child: Tooltip(
              message: 'Refresh items',
              child: InkWell(
                onTap:
                    shopProvider.isLoading
                        ? null
                        : () => shopProvider.refresh(),
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.surfaceBright,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.shadow.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child:
                      shopProvider.isLoading
                          ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.primary,
                            ),
                          )
                          : Icon(
                            Icons.refresh_rounded,
                            color: colors.primary,
                            size: 22,
                          ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnlockBar(ThemeData theme) {
    final ColorScheme colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _handlePurchase,
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.secondary,
            foregroundColor: colors.onSecondary,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            elevation: 1,
            shadowColor: colors.shadow.withValues(alpha: 0.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            'UNLOCK',
            style: AppTheme.buttonLabelTextStyle(colors).copyWith(
              fontSize: theme.textTheme.bodyMedium?.fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLessonDialog(
    ThemeData theme,
    CourseProvider courseProvider,
  ) {
    final ColorScheme colors = theme.colorScheme;
    final completedLessons = courseProvider.getAllCompletedLessons();

    return Positioned.fill(
      child: GestureDetector(
        onTap: () => setState(() => showLessonDialog = false),
        child: Container(
          color: colors.scrim.withValues(alpha: 0.45),
          child: Center(
            child: GestureDetector(
              onTap: () {}, // Prevent dismiss when tapping dialog
              child: Container(
                width: 340,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                decoration: BoxDecoration(
                  color: colors.surfaceBright,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.65),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.shadow.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Select a lesson to review',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: 18 * AppTheme.fontSizeScale,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap:
                                () =>
                                    setState(() => showLessonDialog = false),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: colors.outlineVariant,
                                  width: 1,
                                ),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Complete a review set to unlock your selection.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.45,
                      ),
                      child:
                          completedLessons.isEmpty
                              ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 28,
                                ),
                                child: Center(
                                  child: Text(
                                    'No completed lessons yet.',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              )
                              : ListView(
                                shrinkWrap: true,
                                children:
                                    completedLessons
                                        .map(_buildLessonCardForReview)
                                        .toList(),
                              ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed:
                              () => setState(() => showLessonDialog = false),
                          child: Text(
                            'CANCEL',
                            style: TextStyle(
                              fontSize: 14 * AppTheme.fontSizeScale,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed:
                              selectedLessonIndex != null
                                  ? _completePurchase
                                  : null,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'SELECT',
                            style: AppTheme.buttonLabelTextStyle(
                              colors,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Expanded _buildShop(List<Item> items, bool isLoading) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return Expanded(
      child:
          isLoading && items.isEmpty
              ? Center(
                child: CircularProgressIndicator(color: colors.primary),
              )
              : items.isEmpty
              ? _buildEmptyState(theme)
              : GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.95,
                ),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  return ShopItemCard(
                    image: items[i].imageUrl,
                    name: items[i].name,
                    onTap: () {
                      setState(() {
                        selectedIndex = selectedIndex == i ? null : i;
                      });
                    },
                    isSelected: selectedIndex == i,
                  );
                },
              ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    final ColorScheme colors = theme.colorScheme;
    final String label =
        isItemsTabSelected ? 'items' : 'habitats';

    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.7),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isItemsTabSelected
                  ? Icons.shopping_bag_outlined
                  : Icons.landscape_outlined,
              size: 40,
              color: colors.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 14),
            Text(
              'No $label available',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Check back later or refresh to see new rewards.',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.35,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButtons(BuildContext context, ShopProvider shopProvider) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.65),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegment(
              theme: theme,
              label: 'Items (${shopProvider.availableItems.length})',
              selected: isItemsTabSelected,
              onTap: () {
                setState(() {
                  isItemsTabSelected = true;
                  selectedIndex = null;
                });
              },
            ),
          ),
          Expanded(
            child: _buildSegment(
              theme: theme,
              label:
                  'Habitats (${shopProvider.availableEnvironments.length})',
              selected: !isItemsTabSelected,
              onTap: () {
                setState(() {
                  isItemsTabSelected = false;
                  selectedIndex = null;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required ThemeData theme,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final ColorScheme colors = theme.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow:
              selected
                  ? [
                    BoxShadow(
                      color: colors.shadow.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                  : null,
        ),
        child: Center(
          child: Text(
            label.toUpperCase(),
            style: theme.textTheme.bodySmall?.copyWith(
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: 0.6,
              fontSize: 13 * AppTheme.fontSizeScale,
            ),
          ),
        ),
      ),
    );
  }

  GestureDetector _buildLessonCardForReview(Lesson lesson) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final bool isSelected = selectedLessonIndex == lesson.lessonId;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedLessonIndex = lesson.lessonId;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
        decoration: BoxDecoration(
          color:
              isSelected
                  ? colors.primaryContainer.withValues(alpha: 0.65)
                  : colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                isSelected
                    ? colors.primary
                    : colors.outlineVariant.withValues(alpha: 0.7),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                lesson.title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color:
                      isSelected
                          ? colors.onPrimaryContainer
                          : colors.onSurface,
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: colors.primary,
              ),
          ],
        ),
      ),
    );
  }
}

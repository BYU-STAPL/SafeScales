import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/sticker_item_model.dart';
import '../../../providers/shop_provider.dart';
import '../../../themes/app_theme.dart';
import '../../widgets/shop_item_card.dart';

class ReviewResultsScreen extends StatefulWidget {
  final String? image;
  final bool needToShowShop;

  const ReviewResultsScreen({
    super.key,
    this.image,
    required this.needToShowShop,
  });

  @override
  State<ReviewResultsScreen> createState() => _ReviewResultsScreen();
}

class _ReviewResultsScreen extends State<ReviewResultsScreen> {
  bool isItemsTabSelected = true;
  int? selectedIndex; // Track selected item index

  @override
  Widget build(BuildContext context) {
    // Reward selection (review tab / lesson) vs chosen-reward reminder (shop)
    final Widget body;
    if (widget.needToShowShop) {
      body = Consumer<ShopProvider>(
        builder: (context, shopProvider, child) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Review Complete'),
              elevation: 0,
              backgroundColor: Colors.transparent,
            ),
            body: _buildShopScreen(context, shopProvider),
          );
        },
      );
    } else {
      body = Scaffold(
        appBar: AppBar(
          title: Text('Review Complete'),
          elevation: 0,
          backgroundColor: Colors.transparent,
        ),
        body: _buildRewardScreen(context),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        Navigator.pop(context, true);
      },
      child: body,
    );
  }

  Widget _buildToggleButtons(BuildContext context, ShopProvider shopProvider) {
    ThemeData theme = Theme.of(context);
    final Color selected = theme.colorScheme.primary;
    final Color unselected = theme.colorScheme.primary.withValues(alpha: 0.5);
    final Color selectedText = theme.colorScheme.onPrimary;
    final Color unselectedText = theme.colorScheme.primary;

    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap:
                () => setState(() {
                  isItemsTabSelected = true;
                  selectedIndex = null;
                }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isItemsTabSelected ? selected : unselected,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  'ITEMS (${shopProvider.availableItems.length})'.toUpperCase(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isItemsTabSelected ? selectedText : unselectedText,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap:
                () => setState(() {
                  isItemsTabSelected = false;
                  selectedIndex = null;
                }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: !isItemsTabSelected ? selected : unselected,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  'HABITATS (${shopProvider.availableEnvironments.length})'
                      .toUpperCase(),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: !isItemsTabSelected ? selectedText : unselectedText,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShop(BuildContext context, List<Item> items) {
    return Expanded(
      child: GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 20,
        crossAxisSpacing: 20,
        childAspectRatio: 0.95,
        children: [
          for (int i = 0; i < items.length; i++)
            ShopItemCard(
              image: items[i].imageUrl,
              name: items[i].name,
              onTap: () {
                setState(() {
                  selectedIndex = selectedIndex == i ? null : i;
                });
              },
              isSelected: selectedIndex == i,
            ),
        ],
      ),
    );
  }

  Widget _buildImageWidget(BuildContext context) {
    double size = 300;

    if (widget.image == null || widget.image == "") {
      return Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surface,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('No reward selected'),
            Icon(
              Icons.shopping_bag,
              size: 250,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ],
        ),
      );
    }

    Widget imageWidget = Image.asset(widget.image!, width: size, height: size);

    if (widget.image!.startsWith('http')) {
      imageWidget = Image.network(
        widget.image!,
        width: size,
        height: size,
        errorBuilder: (context, error, stackTrace) {
          return Image.asset(
            'assets/images/other/QuestionMark.png',
            width: size,
            height: size,
          );
        },
      );
    }

    return imageWidget;
  }

  Widget _buildShopScreen(BuildContext context, ShopProvider shopProvider) {
    ThemeData theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 30, vertical: 25),
        child: Column(
          children: [
            Text(
              'Great job completing the review!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),

            SizedBox(height: 15),

            Text(
              'Pick a item or habitat you\'d like to add to your collection',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),

            SizedBox(height: 15),

            _buildToggleButtons(context, shopProvider),

            SizedBox(height: 15),

            _buildShop(
              context,
              isItemsTabSelected
                  ? shopProvider.availableItems
                  : shopProvider.availableEnvironments,
            ),

            SizedBox(height: 15),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  if (selectedIndex == null) {
                    Navigator.pop(context, true);
                    return;
                  } else {
                    try {
                      final PurchaseResult result = await shopProvider
                          .purchaseItemByIndex(
                            selectedIndex!,
                            !isItemsTabSelected,
                          );

                      if (!mounted) return;

                      ScaffoldMessenger.of(
                        this.context,
                      ).showSnackBar(SnackBar(content: Text(result.message)));

                      if (result.isSuccess) {
                        setState(() {
                          selectedIndex = null;
                        });
                      }
                    } catch (e) {
                      debugPrint(
                        'Purchasing item from Review Results Screen failed: $e',
                      );
                    }
                  }

                  if (!mounted) return;
                  Navigator.pop(this.context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      selectedIndex == null
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                  foregroundColor:
                      selectedIndex == null
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.onSecondary,
                ),
                child: Text(
                  selectedIndex == null
                      ? 'Skip'.toUpperCase()
                      : 'Confirm Item'.toUpperCase(),
                  style: AppTheme.buttonLabelTextStyle(theme.colorScheme)
                      .copyWith(
                        fontSize: theme.textTheme.bodyMedium?.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRewardScreen(BuildContext context) {
    ThemeData theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 30, vertical: 25),
        child: Column(
          children: [
            Text(
              'Great job completing the review!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),

            SizedBox(height: 30),

            Text(
              'Here\'s your new item',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),

            SizedBox(height: 30),

            _buildImageWidget(context),

            SizedBox(height: 30),

            Spacer(),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.secondary,
                  foregroundColor: theme.colorScheme.onSecondary,
                ),
                child: Text(
                  'Return'.toUpperCase(),
                  style: AppTheme.buttonLabelTextStyle(theme.colorScheme)
                      .copyWith(
                        fontSize: theme.textTheme.bodyMedium?.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:safe_scales/extensions/string_extensions.dart';

import '../../themes/app_theme.dart';

class ShopItemCard extends StatelessWidget {
  final String? image;
  final String name;
  final bool isSelected;
  final VoidCallback onTap;

  const ShopItemCard({
    super.key,
    this.image,
    required this.name,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color:
                isSelected
                    ? colors.primaryContainer.withValues(alpha: 0.55)
                    : colors.surfaceBright,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  isSelected
                      ? colors.primary
                      : colors.outlineVariant.withValues(alpha: 0.75),
              width: isSelected ? 2 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.shadow.withValues(
                  alpha: isSelected ? 0.08 : 0.04,
                ),
                blurRadius: isSelected ? 12 : 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final labelFontSize =
                  (constraints.maxWidth * 0.095).clamp(13.0, 17.0) *
                  AppTheme.fontSizeScale;
              final labelHeight = labelFontSize * 2.4;

              return Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ColoredBox(
                          color: colors.surfaceContainerLow.withValues(
                            alpha: 0.65,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child:
                                image != null
                                    ? Image.network(
                                      image!,
                                      fit: BoxFit.contain,
                                      width: double.infinity,
                                      height: double.infinity,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                        return _fallbackIcon(
                                          theme,
                                          constraints,
                                        );
                                      },
                                    )
                                    : _fallbackIcon(theme, constraints),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: labelHeight,
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name.toTitleCase(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontSize: labelFontSize,
                          color:
                              isSelected
                                  ? colors.onPrimaryContainer
                                  : colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _fallbackIcon(ThemeData theme, BoxConstraints constraints) {
    final size =
        (constraints.maxWidth * 0.35).clamp(28.0, 48.0) *
        AppTheme.fontSizeScale;
    return Center(
      child: Icon(
        Icons.shopping_bag_outlined,
        size: size,
        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
      ),
    );
  }
}

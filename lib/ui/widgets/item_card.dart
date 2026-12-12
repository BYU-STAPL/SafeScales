import 'package:flutter/material.dart';
import 'package:safe_scales/extensions/string_extensions.dart';

import '../../themes/app_theme.dart';

class ItemCard extends StatelessWidget {
  final String? image;
  final String name;
  final VoidCallback onTap;

  const ItemCard({
    super.key,
    this.image,
    required this.name,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.2),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.shadow.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final labelFontSize = (constraints.maxWidth * 0.1)
                  .clamp(14.0, 18.0) *
                  AppTheme.fontSizeScale;
              final labelHeight = labelFontSize * 2.4;

              return Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: image != null
                              ? Image.network(
                                  image!,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                  height: double.infinity,
                                  errorBuilder: (context, error, stackTrace) {
                                    return _fallbackIcon(theme, constraints);
                                  },
                                )
                              : _fallbackIcon(theme, constraints),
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
    final size = (constraints.maxWidth * 0.35).clamp(28.0, 48.0) *
        AppTheme.fontSizeScale;
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Center(
        child: Icon(
          Icons.shopping_bag,
          size: size,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}

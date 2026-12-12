import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:safe_scales/themes/app_theme.dart';
import 'package:safe_scales/providers/theme_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingsDrawer extends StatelessWidget {
  SettingsDrawer({
    super.key,
    required this.username,
    required this.email,
    required this.onTutorial,
    required this.onHelp,
    required this.onLogout,
  });

  final String username;
  final String email;
  final VoidCallback onTutorial;
  final VoidCallback onHelp;
  final VoidCallback onLogout;

  static const String _classEmailSuffix = '@class.safescales.internal';

  bool get _isClassAccount =>
      email.toLowerCase().endsWith(_classEmailSuffix);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<ThemeNotifier>(
      builder: (context, themeNotifier, child) {
        return Drawer(
          elevation: 16,
          backgroundColor: colorScheme.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topRight: Radius.circular(24),
              bottomRight: Radius.circular(24),
            ),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(colorScheme),
                        Divider(
                          height: 28,
                          thickness: 1,
                          color: colorScheme.outlineVariant,
                        ),
                        _buildAppearanceRow(colorScheme, themeNotifier),
                        const SizedBox(height: 20),
                        _buildThemeSection(
                          context,
                          colorScheme,
                          themeNotifier,
                        ),
                      ],
                    ),
                  ),
                ),
                _buildFooter(context, colorScheme),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          username,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 22,
            letterSpacing: 0.4,
            height: 1.2,
            color: colorScheme.onSurface,
          ),
        ),
        if (email.isNotEmpty) ...[
          const SizedBox(height: 6),
          _buildAccountSubtitle(colorScheme),
        ],
      ],
    );
  }

  Widget _buildAccountSubtitle(ColorScheme colorScheme) {
    if (_isClassAccount) {
      return Text(
        'Class account',
        style: TextStyle(
          color: colorScheme.onSurfaceVariant,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
      );
    }

    return Text(
      email,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: colorScheme.onSurfaceVariant,
        fontSize: 12,
        height: 1.25,
        fontFamily: 'monospace',
        letterSpacing: -0.1,
      ),
    );
  }

  Widget _buildAppearanceRow(
    ColorScheme colorScheme,
    ThemeNotifier themeNotifier,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            themeNotifier.isDarkMode ? Icons.dark_mode : Icons.light_mode,
            color: colorScheme.primary,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Appearance',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        Switch.adaptive(
          value: themeNotifier.isDarkMode,
          onChanged: (value) => themeNotifier.updateTheme(value),
          activeColor: colorScheme.primary,
          activeTrackColor: colorScheme.primaryContainer,
          inactiveThumbColor: colorScheme.outline,
          inactiveTrackColor: colorScheme.surfaceContainerHigh,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  Widget _buildThemeSection(
    BuildContext context,
    ColorScheme colorScheme,
    ThemeNotifier themeNotifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'App Theme',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        _buildThemeGrid(context, colorScheme, themeNotifier),
      ],
    );
  }

  Widget _buildFooter(BuildContext context, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 8),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const SizedBox(height: 16);
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'v${snapshot.data!.version} (${snapshot.data!.buildNumber})',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            },
          ),
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            minLeadingWidth: 24,
            leading: FaIcon(
              FontAwesomeIcons.rightFromBracket,
              color: colorScheme.error,
              size: 18,
            ),
            title: Text(
              'Logout',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colorScheme.error,
              ),
            ),
            onTap: onLogout,
          ),
        ],
      ),
    );
  }

  static final List<({AppThemeType type, String name, List<Color> colors})>
  _themeOptions = [
    (
      type: AppThemeType.classicBlue,
      name: 'Classic',
      colors: [
        const Color(0xff2E83E8),
        const Color(0xff0DB563),
        const Color(0xff93C5FD),
        const Color(0xffDBEAFE),
      ],
    ),
    (
      type: AppThemeType.forestGreen,
      name: 'Forest Green',
      colors: [
        const Color(0xff059669),
        const Color(0xff10B981),
        const Color(0xffD1FAE5),
        const Color(0xffA7F3D0),
      ],
    ),
    (
      type: AppThemeType.sunsetOrange,
      name: 'Sunset Orange',
      colors: [
        const Color(0xffEA580C),
        const Color(0xffF97316),
        const Color(0xffFED7AA),
        const Color(0xffFEF9C3),
      ],
    ),
    (
      type: AppThemeType.oceanTeal,
      name: 'Ocean Teal',
      colors: [
        const Color(0xff0891B2),
        const Color(0xff06B6D4),
        const Color(0xffCFFAFE),
        const Color(0xffA5F3FC),
      ],
    ),
    (
      type: AppThemeType.royalPurple,
      name: 'Royal Purple',
      colors: [
        const Color(0xff7C3AED),
        const Color(0xff8B5CF6),
        const Color(0xffEDE9FE),
        const Color(0xffDDD6FE),
      ],
    ),
    (
      type: AppThemeType.rosePink,
      name: 'Rose Pink',
      colors: [
        const Color(0xffE11D48),
        const Color(0xffF43F5E),
        const Color(0xffFCE7F3),
        const Color(0xffFDF2F8),
      ],
    ),
    (
      type: AppThemeType.sepiaNeutral,
      name: 'Sepia',
      colors: [
        const Color(0xff6B5B4F),
        const Color(0xff8B7355),
        const Color(0xffE8E2DB),
        const Color(0xffDED6CC),
      ],
    ),
  ];

  Widget _buildThemeGrid(
    BuildContext context,
    ColorScheme colorScheme,
    ThemeNotifier themeNotifier,
  ) {
    const double gap = 10;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - gap) / 2;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.center,
          children:
              _themeOptions.map((opt) {
                return SizedBox(
                  width: cardWidth,
                  child: _buildThemeOption(
                    context,
                    colorScheme,
                    themeNotifier,
                    opt.type,
                    opt.name,
                    opt.colors,
                  ),
                );
              }).toList(),
        );
      },
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    ColorScheme colorScheme,
    ThemeNotifier themeNotifier,
    AppThemeType themeType,
    String themeName,
    List<Color> previewColors,
  ) {
    final isSelected = themeNotifier.themeType == themeType;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => themeNotifier.updateThemeType(themeType),
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? colorScheme.primaryContainer.withValues(alpha: 0.5)
                    : colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isSelected
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
              width: isSelected ? 2.5 : 1,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.2),
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ]
                    : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSwatch(
                        colorScheme,
                        previewColors.isNotEmpty
                            ? previewColors[0]
                            : colorScheme.primary,
                      ),
                      _buildSwatch(
                        colorScheme,
                        previewColors.length > 1
                            ? previewColors[1]
                            : colorScheme.secondary,
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildSwatch(
                        colorScheme,
                        previewColors.length > 2
                            ? previewColors[2]
                            : colorScheme.primary,
                      ),
                      _buildSwatch(
                        colorScheme,
                        previewColors.length > 3
                            ? previewColors[3]
                            : colorScheme.secondary,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                themeName,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color:
                      isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwatch(ColorScheme colorScheme, Color color) {
    return Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: colorScheme.outlineVariant, width: 0.5),
      ),
    );
  }
}

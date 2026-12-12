import 'package:flutter/cupertino.dart';
import 'package:provider/provider.dart';

import '../../models/dragon.dart';
import '../../providers/course_provider.dart';
import '../../providers/dragon_provider.dart';

class DragonImageWidget extends StatelessWidget {
  final String? dragonId;
  final String? moduleId;
  final double size;
  final String? phase;

  const DragonImageWidget({
    super.key,
    this.dragonId,
    this.moduleId,
    required this.size,
    this.phase,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer2<DragonProvider, CourseProvider>(
      builder: (context, dragonProvider, courseProvider, child) {
        Dragon? dragon;
        if (moduleId != null) {
          dragon = dragonProvider.getDragonByModuleId(moduleId!);
        } else if (dragonId != null) {
          dragon = dragonProvider.getDragonById(dragonId!);
        }

        const fallbackAsset = 'assets/images/other/QuestionMark.png';
        String imageUrl = fallbackAsset;
        String gifUrl = '';
        if (dragon != null) {
          final resolvedPhase =
              phase ?? dragonProvider.getDragonHighestPhase(dragon.id);
          final resolved = dragonProvider.getDragonImageUrl(
            dragon.id,
            forPhase: resolvedPhase,
          );
          if (resolved.isNotEmpty) {
            imageUrl = resolved;
          }
          gifUrl = dragonProvider.getDragonGifUrl(
            dragon.id,
            forPhase: resolvedPhase,
          );
        }

        final staticImage = _buildStaticImage(imageUrl, fallbackAsset);

        // Respect the platform "reduce motion" setting by keeping the static
        // image whenever the user has asked for fewer animations.
        final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context);
        if (gifUrl.isEmpty || reduceMotion == true) {
          return staticImage;
        }

        // The static image is shown while the GIF loads and if it fails, so
        // the widget keeps the same size and never shows an empty box.
        return Image.network(
          gifUrl,
          width: size,
          height: size,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return staticImage;
          },
          errorBuilder: (context, error, stackTrace) => staticImage,
        );
      },
    );
  }

  Widget _buildStaticImage(String imageUrl, String fallbackAsset) {
    if (imageUrl.startsWith('http')) {
      return Image.network(
        imageUrl,
        width: size,
        height: size,
        errorBuilder: (context, error, stackTrace) {
          return Image.asset(fallbackAsset, width: size, height: size);
        },
      );
    }

    return Image.asset(imageUrl, width: size, height: size);
  }
}

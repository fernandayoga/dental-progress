import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Platform-safe network image widget that avoids Flutter Web CanvasKit
/// black-box rendering glitches in CachedNetworkImage while keeping
/// disk caching on mobile devices.
class ClinicalNetworkImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final int? cacheWidth;
  final Color placeholderColor;
  final Color iconColor;
  final double errorIconSize;

  const ClinicalNetworkImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.placeholderColor = AppColors.surfaceMuted,
    this.iconColor = AppColors.textTertiary,
    this.errorIconSize = 28,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return _buildFallback();
    }

    if (kIsWeb) {
      return Image.network(
        imageUrl,
        fit: fit,
        gaplessPlayback: true,
        cacheWidth: cacheWidth,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildLoading();
        },
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 120),
      placeholder: (_, __) => _buildLoading(),
      errorWidget: (_, __, ___) => _buildFallback(),
    );
  }

  Widget _buildLoading() {
    return Container(
      color: placeholderColor,
      child: const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      color: placeholderColor,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: iconColor,
          size: errorIconSize,
        ),
      ),
    );
  }
}

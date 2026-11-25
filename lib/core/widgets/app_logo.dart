import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

/// The full TindahanTrack logo (rounded square with name and tagline).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 160});

  final double size;

  static const String assetPath = 'assets/branding/logo_full.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: AppConstants.appName,
    );
  }
}

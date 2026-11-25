import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';

/// Product photo from the phone, or a package icon when there is none
/// (or the file is missing).
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({super.key, required this.path, this.size = 48});

  final String? path;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.green50,
        borderRadius: AppRadius.controlAll,
      ),
      child: Icon(
        AppIcons.package,
        color: AppColors.green700,
        size: size * 0.5,
      ),
    );
    final p = path;
    if (p == null) return placeholder;
    return ClipRRect(
      borderRadius: AppRadius.controlAll,
      child: Image.file(
        File(p),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

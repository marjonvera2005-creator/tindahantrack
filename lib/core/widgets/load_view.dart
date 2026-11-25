import 'package:flutter/material.dart';

import '../../providers/reloading_provider.dart';
import 'error_state.dart';
import 'skeleton_block.dart';

/// Shows the right state for a [ReloadingProvider]: a delayed skeleton while
/// loading, an error with "Try again", or [builder] with the data.
class LoadView<T> extends StatelessWidget {
  const LoadView({
    super.key,
    required this.provider,
    required this.builder,
    required this.errorMessage,
    this.skeleton = const SkeletonList(),
  });

  final ReloadingProvider<T> provider;
  final Widget Function(BuildContext context, T data) builder;
  final String errorMessage;
  final Widget skeleton;

  @override
  Widget build(BuildContext context) {
    final data = provider.data;
    switch (provider.status) {
      case LoadStatus.loading when data == null:
        return DelayedReveal(child: skeleton);
      case LoadStatus.error when data == null:
        return ErrorState(
          message: errorMessage,
          details: provider.errorDetail,
          onRetry: provider.reload,
        );
      default:
        return builder(context, data as T);
    }
  }
}

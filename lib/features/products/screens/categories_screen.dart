import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../models/category.dart';
import '../../../providers/session_provider.dart';
import '../providers/category_list_provider.dart';
import '../widgets/category_name_dialog.dart';

/// Categories (P04): add, rename, delete (products move to Uncategorized).
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          CategoryListProvider(ctx.read<SessionProvider>().session),
      child: const _CategoriesView(),
    );
  }
}

enum _Menu { rename, delete }

class _CategoriesView extends StatelessWidget {
  const _CategoriesView();

  Future<void> _add(BuildContext context) => showCategoryNameDialog(
    context,
    repository: context.read<CategoryListProvider>().session.categories,
  );

  Future<void> _delete(BuildContext context, CategoryWithCount c) async {
    final ok = await ConfirmSheet.show(
      context,
      title: '${AppStrings.deleteCategory}?',
      message: AppStrings.deleteCategoryMessage(
        c.category.name,
        c.productCount,
      ),
      confirmLabel: AppStrings.delete,
      isDanger: true,
    );
    if (!ok || !context.mounted) return;
    final result = await context
        .read<CategoryListProvider>()
        .session
        .categories
        .delete(c.category.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isOk ? AppStrings.categoryDeleted : AppStrings.saveFailed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoryListProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.categoriesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        // No shared-element animation between screens.
        heroTag: null,
        onPressed: () => _add(context),
        icon: const Icon(AppIcons.plus),
        label: Text(AppStrings.addCategory),
      ),
      body: LoadView<List<CategoryWithCount>>(
        provider: provider,
        errorMessage: AppStrings.loadProductsFailed,
        builder: (context, list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.label_outline,
              title: AppStrings.noCategoriesTitle,
              message: AppStrings.noCategoriesMessage,
              actionLabel: AppStrings.addCategory,
              actionIcon: AppIcons.plus,
              onAction: () => _add(context),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, i) {
              final c = list[i];
              return ListTile(
                tileColor: AppColors.surface,
                leading: const Icon(Icons.label_outline),
                title: Text(c.category.name),
                subtitle: Text(
                  AppStrings.productCount(c.productCount),
                  style: AppTypography.caption,
                ),
                trailing: PopupMenuButton<_Menu>(
                  onSelected: (m) => m == _Menu.rename
                      ? showCategoryNameDialog(
                          context,
                          repository: provider.session.categories,
                          existing: c.category,
                        )
                      : _delete(context, c),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _Menu.rename,
                      child: Text(AppStrings.rename),
                    ),
                    PopupMenuItem(
                      value: _Menu.delete,
                      child: Text(AppStrings.delete),
                    ),
                  ],
                ),
                contentPadding: const EdgeInsets.only(
                  left: AppSpacing.screen,
                  right: AppSpacing.xs,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

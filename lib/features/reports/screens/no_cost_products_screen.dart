import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../providers/reloading_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../session/owner_session.dart';
import '../../products/screens/product_form_screen.dart';

typedef _Item = ({String id, String name});

class _NoCostProvider extends ReloadingProvider<List<_Item>> {
  _NoCostProvider(this._session)
    : super(_session.changes, {AppTable.products}) {
    reload();
  }

  final OwnerSession _session;

  @override
  Future<List<_Item>> fetch() => _session.reports.productsWithoutCost();
}

/// Products whose purchase cost is not set, so profit can't be estimated.
/// Tap one to add its cost.
class NoCostProductsScreen extends StatelessWidget {
  const NoCostProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => _NoCostProvider(ctx.read<SessionProvider>().session),
      child: Consumer<_NoCostProvider>(
        builder: (context, provider, _) => Scaffold(
          appBar: AppBar(title: Text(AppStrings.noCostTitle)),
          body: LoadView<List<_Item>>(
            provider: provider,
            errorMessage: AppStrings.loadProductsFailed,
            skeleton: const SkeletonList(),
            builder: (context, items) {
              if (items.isEmpty) {
                return EmptyState(
                  icon: AppIcons.checkCircle,
                  title: AppStrings.noCostDoneTitle,
                  message: AppStrings.noCostDoneMessage,
                );
              }
              return ListView(
                children: [
                  ListTile(
                    title: Text(AppStrings.noCostHint),
                  ),
                  for (final item in items)
                    ListTile(
                      leading: const Icon(AppIcons.package),
                      title: Text(item.name),
                      subtitle: Text(AppStrings.costNotSet),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ProductFormScreen(productId: item.id),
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
}

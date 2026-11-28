import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/staff_mode.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/glow_card.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../models/product_query.dart';
import '../../../providers/session_provider.dart';
import '../../customers/screens/customers_screen.dart';
import '../../inventory/screens/restock_screen.dart';
import '../../inventory/stock_actions.dart';
import '../../notifications/widgets/alert_bell.dart';
import '../../sync/widgets/sync_status_chip.dart';
import '../../products/screens/product_detail_screen.dart';
import '../../products/screens/product_form_screen.dart';
import '../../products/screens/product_list_screen.dart';
import '../../sales/screens/record_sale_screen.dart';
import '../../sales/screens/sale_detail_screen.dart';
import '../../sales/widgets/sale_row.dart';
import '../../shell/app_shell.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/owner_avatar.dart';

/// Home tab (section 5.2): today's sales, stock warnings, quick actions,
/// recent sales and stock activity. All from the phone; works offline.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => DashboardProvider(ctx.read<SessionProvider>().session),
      child: const _DashboardView(),
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final storeName = context.select<SessionProvider, String>(
      (s) => s.settings?.storeName ?? AppConstants.appName,
    );

    // The owner's photo and streak are the owner's; staff see the store name.
    final staff = context.isStaff;
    return Scaffold(
      appBar: AppBar(
        leading: staff ? null : const OwnerAvatar(),
        leadingWidth: staff ? null : 64,
        titleSpacing: staff ? null : AppSpacing.xs,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(storeName, maxLines: 1, overflow: TextOverflow.ellipsis),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.workspace_premium,
                  size: 16,
                  color: AppColors.actionPrimary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    staff ? AppStrings.roleStaff : AppStrings.roleOwner,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.actionPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: const [
          HomeSyncChip(),
          AlertBell(),
          SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: LoadView<DashboardSummary>(
        provider: provider,
        errorMessage: AppStrings.loadDashboardFailed,
        skeleton: const _DashboardSkeleton(),
        builder: (context, data) => RefreshIndicator(
          onRefresh: provider.reload,
          child: _DashboardBody(data: data),
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.data});

  final DashboardSummary data;

  void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final noProducts = data.activeProducts == 0;
    final staff = context.isStaff;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        Padding(
          padding: AppSpacing.screenPadding,
          child: _TodayCard(data: data),
        ),
        const SizedBox(height: AppSpacing.md),

        if (noProducts && !staff)
          Padding(
            padding: AppSpacing.screenPadding,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.firstProductPrompt,
                      style: AppTypography.body,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton.primary(
                      label: AppStrings.addProduct,
                      icon: AppIcons.plus,
                      onPressed: () =>
                          _open(context, const ProductFormScreen()),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (!noProducts) ...[
          Padding(
            padding: AppSpacing.screenPadding,
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: AppIcons.warning,
                    iconColor: AppColors.warning,
                    value: '${data.lowStock}',
                    label: AppStrings.lowStockTile,
                    onTap: () => _open(
                      context,
                      const ProductListScreen(initialStock: StockFilter.low),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatTile(
                    icon: AppIcons.xCircle,
                    iconColor: AppColors.danger,
                    value: '${data.outOfStock}',
                    label: AppStrings.outOfStockTile,
                    onTap: () => _open(
                      context,
                      const ProductListScreen(initialStock: StockFilter.out),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: AppSpacing.screenPadding,
            child: GlowCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(
                  Icons.inventory_2,
                  size: 36,
                  color: AppColors.actionPrimary,
                ),
                title: Text(
                  data.utang == null || data.utang!.totalCentavos == 0
                      ? AppStrings.utangTitle
                      : AppStrings.utangHomeTitle(
                          Money.format(data.utang!.totalCentavos),
                        ),
                ),
                subtitle: Text(
                  data.utang == null
                      ? AppStrings.utangHomeEmpty
                      : AppStrings.utangSummaryLine(
                          data.utang!.customersOwing,
                          Money.format(data.utang!.collectedTodayCentavos),
                        ),
                ),
                trailing: const Icon(
                  AppIcons.caretRight,
                  color: AppColors.actionPrimary,
                ),
                onTap: () => _open(context, const CustomersScreen()),
              ),
            ),
          ),
          if (data.lowStock + data.outOfStock > 0 && !staff) ...[
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: AppSpacing.screenPadding,
              child: GlowCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(
                    Icons.shopping_cart_outlined,
                    size: 32,
                    color: AppColors.actionPrimary,
                  ),
                  title: Text(AppStrings.restockTitle),
                  subtitle: Text(AppStrings.restockSubtitle),
                  trailing: const Icon(
                  AppIcons.caretRight,
                  color: AppColors.actionPrimary,
                ),
                  onTap: () => _open(context, const RestockScreen()),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: AppSpacing.screenPadding,
            child: GlowCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(
                  AppIcons.package,
                  size: 32,
                  color: AppColors.actionPrimary,
                ),
                title: Text(AppStrings.activeProducts(data.activeProducts)),
                trailing: const Icon(
                  AppIcons.caretRight,
                  color: AppColors.actionPrimary,
                ),
                onTap: () =>
                    context.read<ShellTabs>().value = ShellTabs.products,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.section),
        // Staff: one big Record sale button instead of the owner's four.
        if (staff)
          Padding(
            padding: AppSpacing.screenPadding,
            child: AppButton.primary(
              label: AppStrings.quickRecordSale,
              icon: Icons.point_of_sale_outlined,
              onPressed: () => _open(context, const RecordSaleScreen()),
            ),
          )
        else
        Padding(
          padding: AppSpacing.screenPadding,
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 2.4,
            children: [
              _QuickAction(
                icon: AppIcons.plus,
                label: AppStrings.quickAddProduct,
                primary: true,
                onTap: () => _open(context, const ProductFormScreen()),
              ),
              _QuickAction(
                icon: Icons.point_of_sale_outlined,
                label: AppStrings.quickRecordSale,
                onTap: () => _open(context, const RecordSaleScreen()),
              ),
              _QuickAction(
                icon: Icons.add_box_outlined,
                label: AppStrings.quickAddStock,
                onTap: () => StockActions.addStock(context),
              ),
              _QuickAction(
                icon: Icons.indeterminate_check_box_outlined,
                label: AppStrings.quickReduceStock,
                onTap: () => StockActions.reduceStock(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(
          title: AppStrings.recentSales,
          onAction: data.recentSales.isEmpty
              ? null
              : () => context.read<ShellTabs>().value = ShellTabs.sales,
        ),
        if (data.recentSales.isEmpty)
          _EmptyLine(AppStrings.noRecentSales)
        else
          Card(
            margin: AppSpacing.screenPadding,
            child: Column(
              children: [
                for (var i = 0; i < data.recentSales.length; i++)
                  SaleRow(
                    sale: data.recentSales[i],
                    now: now,
                    last: i == data.recentSales.length - 1,
                    onTap: () => _open(
                      context,
                      SaleDetailScreen(saleId: data.recentSales[i].id),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: AppStrings.recentStock),
        if (data.recentMovements.isEmpty)
          _EmptyLine(AppStrings.noRecentStock)
        else
          Card(
            margin: AppSpacing.screenPadding,
            child: Column(
              children: [
                for (var i = 0; i < data.recentMovements.length; i++)
                  InkWell(
                    onTap: () => _open(
                      context,
                      ProductDetailScreen(
                        productId: data.recentMovements[i].movement.productId,
                      ),
                    ),
                    child: MovementRow(
                      movement: data.recentMovements[i].movement,
                      unit: data.recentMovements[i].unit,
                      productName: data.recentMovements[i].productName,
                      now: now,
                      last: i == data.recentMovements.length - 1,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.data});

  final DashboardSummary data;

  @override
  Widget build(BuildContext context) {
    final staff = context.isStaff;
    final count = data.todaySalesCount;
    return GlowCard(
      strong: true,
      child: Stack(
        children: [
          // Rising bars in the corner, like a growing day.
          const Positioned(right: 0, top: 4, child: _RisingBars()),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bar_chart_rounded,
                    color: AppColors.actionPrimary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      AppStrings.todaysSales,
                      style: AppTypography.body,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              MoneyText(
                data.todaySalesCentavos,
                style: AppTypography.display.copyWith(
                  fontSize: 40,
                  height: 48 / 40,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(color: Color(0x55FF9A1F)),
              const SizedBox(height: AppSpacing.sm),
              if (count == 0)
                Text(AppStrings.noSalesToday, style: AppTypography.caption)
              else
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _IconText(
                      icon: Icons.shopping_cart_outlined,
                      text: AppStrings.salesSummary(count),
                    ),
                    // Staff see how many sales, not the profit.
                    if (!staff)
                      _IconText(
                        icon: Icons.trending_up,
                        text: AppStrings.grossProfitLine(
                          Money.format(data.todayGrossProfitCentavos),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20, color: AppColors.actionPrimary),
      const SizedBox(width: AppSpacing.xs),
      Flexible(child: Text(text, style: AppTypography.body)),
    ],
  );
}

/// Four glowing orange bars, tallest on the right.
class _RisingBars extends StatelessWidget {
  const _RisingBars();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 64,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final h in const [18.0, 30.0, 44.0, 60.0])
            Container(
              width: 14,
              height: h,
              margin: const EdgeInsets.only(left: 6),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.actionPrimary.withValues(alpha: 0.95),
                    AppColors.actionPrimaryDeep.withValues(alpha: 0.25),
                  ],
                ),
                boxShadow: const [
                  BoxShadow(color: AppColors.glow, blurRadius: 10),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? AppColors.onActionPrimary : AppColors.textPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.cardAll,
        gradient: primary
            ? const LinearGradient(
                colors: [AppColors.actionPrimary, AppColors.actionPrimaryDeep],
              )
            : const LinearGradient(
                colors: [Color(0xFF1E140B), Color(0xFF0C0806)],
              ),
        border: Border.all(
          color: AppColors.actionPrimary.withValues(alpha: primary ? 0 : 0.7),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(color: AppColors.glow, blurRadius: 16, spreadRadius: -6),
        ],
      ),
      child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        customBorder: const RoundedRectangleBorder(
          borderRadius: AppRadius.cardAll,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: primary ? fg : AppColors.actionPrimary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: AppTypography.label.copyWith(color: fg, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.screen,
      AppSpacing.xs,
      AppSpacing.screen,
      0,
    ),
    child: Text(text, style: AppTypography.caption),
  );
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.screen),
      child: Column(
        children: [
          SkeletonBlock(height: 120, radius: AppRadius.card),
          SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: SkeletonBlock(height: 128, radius: AppRadius.card),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: SkeletonBlock(height: 128, radius: AppRadius.card),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.section),
          SkeletonBlock(height: 140, radius: AppRadius.card),
        ],
      ),
    );
  }
}

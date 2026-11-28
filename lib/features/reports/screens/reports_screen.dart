import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shell/app_shell.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../providers/reloading_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/report_repository.dart';
import '../../../session/owner_session.dart';
import '../../products/screens/product_detail_screen.dart';
import 'no_cost_products_screen.dart';

class ReportsProvider extends ReloadingProvider<ReportData> {
  ReportsProvider(this._session)
    : _period = ReportPeriod.current(ReportPeriodKind.daily, DateTime.now()),
      super(_session.changes, {
        AppTable.sales,
        AppTable.saleItems,
        AppTable.products,
      }) {
    reload();
  }

  final OwnerSession _session;
  ReportPeriod _period;

  ReportPeriod get period => _period;

  set period(ReportPeriod p) {
    _period = p;
    notifyListeners();
    reload();
  }

  @override
  Future<ReportData> fetch() => _session.reports.load(_period);
}

/// Reports tab (section 5.6). Everything is computed on the phone.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ReportsProvider(ctx.read<SessionProvider>().session),
      child: const _ReportsView(),
    );
  }
}

class _ReportsView extends StatelessWidget {
  const _ReportsView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportsProvider>();
    final now = DateTime.now();
    final period = provider.period;

    return Scaffold(
      appBar: AppBar(
        leading: const TabBackButton(),
        title: Text(AppStrings.navReports),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              0,
            ),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ReportPeriodKind>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ReportPeriodKind.daily,
                    label: Text(AppStrings.daily),
                  ),
                  ButtonSegment(
                    value: ReportPeriodKind.weekly,
                    label: Text(AppStrings.weekly),
                  ),
                  ButtonSegment(
                    value: ReportPeriodKind.monthly,
                    label: Text(AppStrings.monthly),
                  ),
                ],
                selected: {period.kind},
                onSelectionChanged: (s) =>
                    provider.period = ReportPeriod.current(s.first, now),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              children: [
                IconButton(
                  tooltip: AppStrings.previousPeriod,
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => provider.period = period.previous,
                ),
                Expanded(
                  child: Text(
                    period.label(now),
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyStrong,
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.nextPeriod,
                  icon: const Icon(Icons.chevron_right),
                  onPressed: period.isCurrentOrLater(now)
                      ? null
                      : () => provider.period = period.next,
                ),
              ],
            ),
          ),
          Expanded(
            child: LoadView<ReportData>(
              provider: provider,
              errorMessage: AppStrings.loadReportsFailed,
              skeleton: const _ReportsSkeleton(),
              builder: (context, data) => RefreshIndicator(
                onRefresh: provider.reload,
                child: _ReportBody(data: data),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.data});

  final ReportData data;

  void _explainProfit(BuildContext context) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppStrings.profitTitle),
      content: Text(AppStrings.profitExplain),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(AppStrings.gotIt),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final margin = data.margin;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.xxl,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Tile(
                title: AppStrings.salesRevenue,
                amount: data.revenueCentavos,
                caption: AppStrings.salesRevenueCaption(data.saleCount),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _Tile(
                title: AppStrings.profitTitle,
                amount: data.profitCentavos,
                caption: margin == null
                    ? AppStrings.profitCaption
                    : AppStrings.marginCaption((margin * 100).round()),
                onInfo: () => _explainProfit(context),
              ),
            ),
          ],
        ),
        if (data.utangSalesCentavos > 0 || data.collectedCentavos > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(
                AppStrings.reportUtangLine(
                  Money.format(data.utangSalesCentavos),
                ),
              ),
              subtitle: Text(
                AppStrings.reportCollectedLine(
                  Money.format(data.collectedCentavos),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        _SalesChart(data: data),
        const SizedBox(height: AppSpacing.section),
        _BestSellers(data: data),
        const SizedBox(height: AppSpacing.section),
        _InventoryCard(value: data.inventory),
        const SizedBox(height: AppSpacing.lg),
        Text(AppStrings.reportsLimits, style: AppTypography.caption),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.title,
    required this.amount,
    required this.caption,
    this.onInfo,
  });

  final String title;
  final int amount;
  final String caption;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.label.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                if (onInfo != null)
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      tooltip: AppStrings.aboutProfit,
                      icon: const Icon(Icons.info_outline),
                      onPressed: onInfo,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: MoneyText(amount, style: AppTypography.title),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(caption, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }
}

class _SalesChart extends StatefulWidget {
  const _SalesChart({required this.data});
  final ReportData data;

  @override
  State<_SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<_SalesChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant _SalesChart old) {
    super.didUpdateWidget(old);
    if (old.data.period.start != widget.data.period.start ||
        old.data.period.kind != widget.data.period.kind) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final p = data.period;
    final values = data.buckets;
    final maxValue = values.fold(0, (m, v) => v > m ? v : m);
    final empty = maxValue == 0;
    final selected = _selected;
    // Daily: label every 6 hours; monthly: every 5 days.
    bool showLabel(int i) => switch (p.kind) {
      ReportPeriodKind.daily => i % 6 == 0,
      ReportPeriodKind.weekly => true,
      ReportPeriodKind.monthly => i == 0 || (i + 1) % 5 == 0,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(
                empty
                    ? AppStrings.noSalesInPeriod
                    : selected == null
                    ? AppStrings.tapBarHint
                    : '${p.bucketTitle(selected)}: '
                          '${Money.format(values[selected])}',
                style: selected == null
                    ? AppTypography.caption
                    : AppTypography.bodyStrong,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 180,
              child: Semantics(
                label: AppStrings.chartLabel,
                child: BarChart(
                  BarChartData(
                    maxY: empty ? 1 : maxValue * 1.15,
                    alignment: BarChartAlignment.spaceBetween,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      topTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: 1,
                          getTitlesWidget: (value, meta) {
                            final i = value.toInt();
                            if (!showLabel(i)) return const SizedBox.shrink();
                            return SideTitleWidget(
                              meta: meta,
                              space: 4,
                              child: Text(
                                p.bucketLabel(i),
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      enabled: !empty,
                      handleBuiltInTouches: false,
                      touchCallback: (event, response) {
                        if (event is! FlTapUpEvent) return;
                        final i = response?.spot?.touchedBarGroupIndex;
                        setState(() => _selected = i == _selected ? null : i);
                      },
                    ),
                    barGroups: [
                      for (var i = 0; i < values.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: values[i].toDouble(),
                              width: p.kind == ReportPeriodKind.weekly
                                  ? 22
                                  : 6,
                              color: i == selected
                                  ? AppColors.mustard500
                                  : AppColors.green700,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BestSellers extends StatefulWidget {
  const _BestSellers({required this.data});
  final ReportData data;

  @override
  State<_BestSellers> createState() => _BestSellersState();
}

class _BestSellersState extends State<_BestSellers> {
  bool _byQuantity = false;

  void _open(String productId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProductDetailScreen(productId: productId),
    ),
  );

  Widget _row(int rank, BestSeller b, {required bool showRevenueFirst}) {
    final qty = Quantity.format(b.quantityMilli, b.unit);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: rank <= 3 ? AppColors.mustard100 : AppColors.green50,
        child: Text(
          '$rank',
          style: AppTypography.caption.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.green700,
          ),
        ),
      ),
      title: Text(
        b.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.body,
      ),
      subtitle: Text(
        showRevenueFirst ? AppStrings.soldQty(qty) : Money.format(b.revenueCentavos),
        style: AppTypography.caption,
      ),
      trailing: showRevenueFirst
          ? MoneyText(b.revenueCentavos)
          : Text(qty, style: AppTypography.numeric(AppTypography.bodyStrong)),
      onTap: () => _open(b.productId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final byUnit = data.topByQuantity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wraps the switch under the heading on narrow screens.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppStrings.bestSellers,
                style: AppTypography.heading,
              ),
            ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
              segments: [
                ButtonSegment(value: false, label: Text(AppStrings.byRevenue)),
                ButtonSegment(value: true, label: Text(AppStrings.byQuantity)),
              ],
              selected: {_byQuantity},
              onSelectionChanged: (s) => setState(() => _byQuantity = s.first),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (data.bestSellers.isEmpty)
          Text(AppStrings.noSalesInPeriod, style: AppTypography.caption)
        else if (!_byQuantity)
          Card(
            child: Column(
              children: [
                for (final (i, b) in data.topByRevenue.indexed)
                  _row(i + 1, b, showRevenueFirst: true),
              ],
            ),
          )
        else
          for (final entry in byUnit.entries) ...[
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.sm,
                bottom: AppSpacing.xs,
              ),
              child: Text(
                AppStrings.soldIn(entry.key.plural),
                style: AppTypography.label.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Card(
              child: Column(
                children: [
                  for (final (i, b) in entry.value.indexed)
                    _row(i + 1, b, showRevenueFirst: false),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _InventoryCard extends StatelessWidget {
  const _InventoryCard({required this.value});
  final InventoryValue value;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, int amount) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTypography.body)),
          const SizedBox(width: AppSpacing.sm),
          Flexible(child: MoneyText(amount, textAlign: TextAlign.end)),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                AppStrings.inventoryValue,
                style: AppTypography.heading,
              ),
            ),
            Text(AppStrings.inventoryValueCaption, style: AppTypography.caption),
            const SizedBox(height: AppSpacing.md),
            line(AppStrings.atCost, value.atCostCentavos),
            line(AppStrings.atSellingPrice, value.atPriceCentavos),
            if (value.productsWithoutCost > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NoCostProductsScreen(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        AppIcons.warning,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          AppStrings.noCostCount(value.productsWithoutCost),
                          style: AppTypography.body.copyWith(
                            color: AppColors.warningText,
                          ),
                        ),
                      ),
                      const Icon(AppIcons.caretRight, size: 20),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportsSkeleton extends StatelessWidget {
  const _ReportsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.screen),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SkeletonBlock(height: 110, radius: AppRadius.card),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: SkeletonBlock(height: 110, radius: AppRadius.card),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.md),
          SkeletonBlock(height: 230, radius: AppRadius.card),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../shell/app_shell.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../models/sale.dart';
import '../../../providers/reloading_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/sales_repository.dart';
import '../../../session/owner_session.dart';
import '../sales_range.dart';
import '../widgets/sale_row.dart';
import 'record_sale_screen.dart';
import 'sale_detail_screen.dart';

/// Sales for the chosen period. Reloads after any sale or reversal.
class SalesHistoryProvider extends ReloadingProvider<SalesPeriod> {
  SalesHistoryProvider(this._session)
    : _range = SalesRange.of(SalesRangeKind.today, DateTime.now()),
      super(_session.changes, {AppTable.sales}) {
    reload();
  }

  final OwnerSession _session;
  SalesRange _range;

  SalesRange get range => _range;

  set range(SalesRange value) {
    _range = value;
    notifyListeners();
    reload();
  }

  @override
  Future<SalesPeriod> fetch() {
    // "Today" moves forward at midnight even if the tab stays open.
    final r = _range.kind == SalesRangeKind.custom
        ? _range
        : SalesRange.of(_range.kind, DateTime.now());
    return _session.sales.period(r.start, r.end);
  }
}

/// SL01: Sales tab.
class SalesHistoryScreen extends StatelessWidget {
  const SalesHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          SalesHistoryProvider(ctx.read<SessionProvider>().session),
      child: const _SalesHistoryView(),
    );
  }
}

class _SalesHistoryView extends StatelessWidget {
  const _SalesHistoryView();

  Future<void> _chooseRange(BuildContext context) async {
    final provider = context.read<SalesHistoryProvider>();
    final kind = await showModalBottomSheet<SalesRangeKind>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.xxl,
                AppSpacing.xxl,
                AppSpacing.sm,
              ),
              child: Text(AppStrings.chooseRange, style: AppTypography.heading),
            ),
            for (final k in SalesRangeKind.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxl,
                ),
                title: Text(SalesRange.kindLabel(k)),
                trailing: provider.range.kind == k
                    ? const Icon(AppIcons.check, color: AppColors.green700)
                    : null,
                onTap: () => Navigator.of(ctx).pop(k),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (kind == null || !context.mounted) return;
    if (kind != SalesRangeKind.custom) {
      provider.range = SalesRange.of(kind, DateTime.now());
      return;
    }
    final now = DateTime.now();
    final current = provider.range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(
        start: current.start,
        end: DateTime(current.end.year, current.end.month, current.end.day - 1),
      ),
    );
    if (picked != null) {
      provider.range = SalesRange.custom(picked.start, picked.end);
    }
  }

  void _record(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const RecordSaleScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesHistoryProvider>();
    return Scaffold(
      appBar: AppBar(
        leading: const TabBackButton(),
        title: Text(AppStrings.salesTitle),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onHeader,
              minimumSize: const Size(0, AppSizes.touchTarget),
            ),
            onPressed: () => _chooseRange(context),
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(provider.range.label),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _record(context),
        icon: const Icon(Icons.point_of_sale_outlined),
        label: Text(AppStrings.recordSale),
      ),
      body: LoadView<SalesPeriod>(
        provider: provider,
        errorMessage: AppStrings.loadSalesFailed,
        skeleton: const SkeletonList(),
        builder: (context, period) => RefreshIndicator(
          onRefresh: provider.reload,
          child: _SalesList(period: period, onRecord: () => _record(context)),
        ),
      ),
    );
  }
}

class _SalesList extends StatefulWidget {
  const _SalesList({required this.period, required this.onRecord});

  final SalesPeriod period;
  final VoidCallback onRecord;

  @override
  State<_SalesList> createState() => _SalesListState();
}

class _SalesListState extends State<_SalesList> {
  static final DateFormat _dayFormat = DateFormat('EEE, MMM d');

  /// Each day shows its newest sales first; the rest behind "See all".
  static const int shownPerDay = 10;

  /// Days opened with "See all".
  final Set<DateTime> _expanded = {};

  /// "Hide reversed sales": the crossed-out sales leave the list (they
  /// stay saved, and totals never count them anyway).
  static bool hideReversed = false;

  SalesPeriod get period => widget.period;
  VoidCallback get onRecord => widget.onRecord;

  String _dayLabel(DateTime day, DateTime now) {
    final today = AppDates.today(now).start;
    if (day == today) return AppStrings.rangeToday;
    if (day == DateTime(today.year, today.month, today.day - 1)) {
      return AppStrings.rangeYesterday;
    }
    return _dayFormat.format(day);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final summary = Padding(
      padding: AppSpacing.screenPadding,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MoneyText(
                      period.totalCentavos,
                      style: AppTypography.title,
                    ),
                    Text(
                      AppStrings.salesSummary(period.count),
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
              const Icon(AppIcons.receipt, color: AppColors.green700),
            ],
          ),
        ),
      ),
    );

    final filter = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilterChip(
          avatar: Icon(
            hideReversed ? Icons.visibility_off_outlined : Icons.undo,
            size: 18,
          ),
          label: Text(AppStrings.hideReversedSales),
          selected: hideReversed,
          onSelected: (v) => setState(() => hideReversed = v),
        ),
      ),
    );
    final sales = hideReversed
        ? period.sales.where((s) => !s.isReversed).toList()
        : period.sales;

    if (sales.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          summary,
          if (period.sales.isNotEmpty) filter,
          const SizedBox(height: AppSpacing.xxl),
          EmptyState(
            icon: AppIcons.receipt,
            title: AppStrings.noSalesTitle,
            message: AppStrings.noSalesInPeriod,
            actionLabel: AppStrings.recordSale,
            actionIcon: Icons.point_of_sale_outlined,
            onAction: onRecord,
          ),
        ],
      );
    }

    // Group by local day (sales are newest first).
    final days = <DateTime, List<Sale>>{};
    for (final s in sales) {
      final t = s.transactionAt.toLocal();
      days.putIfAbsent(DateTime(t.year, t.month, t.day), () => []).add(s);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // Room at the bottom so the button never covers the last sale.
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.lg, 0, 96),
      children: [
        summary,
        filter,
        for (final entry in days.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.section,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      _dayLabel(entry.key, now),
                      style: AppTypography.label.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                Text(
                  Money.format(
                    entry.value
                        .where((s) => !s.isReversed)
                        .fold(0, (sum, s) => sum + s.totalCentavos),
                  ),
                  style: AppTypography.numeric(
                    AppTypography.label.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Builder(builder: (context) {
            final all = entry.value;
            final open = _expanded.contains(entry.key);
            final shown =
                open || all.length <= shownPerDay
                    ? all
                    : all.sublist(0, shownPerDay);
            final more = all.length > shownPerDay;
            return Card(
              margin: AppSpacing.screenPadding,
              child: Column(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    SaleRow(
                      sale: shown[i],
                      now: now,
                      timeOnly: true,
                      last: i == shown.length - 1 && !more,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              SaleDetailScreen(saleId: shown[i].id),
                        ),
                      ),
                    ),
                  if (more)
                    TextButton.icon(
                      onPressed: () => setState(() {
                        if (!_expanded.remove(entry.key)) {
                          _expanded.add(entry.key);
                        }
                      }),
                      icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                      label: Text(
                        open
                            ? AppStrings.showFewerSales
                            : AppStrings.seeAllSales(all.length),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

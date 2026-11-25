import 'package:flutter/material.dart';
import 'package:tindahantrack/core/theme/app_icons.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/stock_state.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/stock_badge.dart';
import '../../../core/widgets/sync_status_chip.dart';
import '../../../models/enums.dart';

/// Developer review screen showing every core widget with sample data.
/// Reached from Settings. Nothing here touches the database.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  final _qtyController = TextEditingController();
  final _moneyController = TextEditingController();
  ProductUnit _unit = ProductUnit.piece;
  String? _qtyError;
  String? _moneyError;
  bool _saving = false;

  @override
  void dispose() {
    _qtyController.dispose();
    _moneyController.dispose();
    super.dispose();
  }

  void _validateQty(String text) {
    final result = Quantity.parse(text, _unit);
    setState(() {
      _qtyError = result.isOk
          ? null
          : AppStrings.quantityError(result.error!, _unit);
    });
  }

  void _validateMoney(String text) {
    final result = Money.parse(text, allowZero: false);
    setState(() {
      _moneyError = result.isOk ? null : AppStrings.moneyError(result.error!);
    });
  }

  Future<void> _fakeSave() async {
    setState(() => _saving = true);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Product saved')));
  }

  Future<void> _showConfirm() async {
    final confirmed = await ConfirmSheet.show(
      context,
      title: 'Add stock?',
      message: 'Add 24 pcs to Coke Mismo 290ml? Stock goes from 6 to 30.',
      confirmLabel: 'Add stock',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(confirmed ? 'Stock updated: 30 pcs' : 'Cancelled'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qtyResult = Quantity.parse(_qtyController.text, _unit);
    final moneyResult = Money.parse(_moneyController.text, allowZero: false);

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.galleryTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
        children: [
          const _Gap(),
          const SectionHeader(title: 'Typography'),
          Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MoneyText(348275, style: AppTypography.display),
                const Text('Screen title', style: AppTypography.title),
                const Text('Section heading', style: AppTypography.heading),
                const Text(
                  'Body text for normal reading, sized for easy use.',
                  style: AppTypography.body,
                ),
                const Text('Product name', style: AppTypography.bodyStrong),
                const Text(
                  'Caption · Today, 2:14 PM',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Buttons'),
          Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              children: [
                AppButton.primary(
                  label: 'Save product',
                  icon: AppIcons.check,
                  isLoading: _saving,
                  onPressed: _fakeSave,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton.secondary(
                  label: 'Reduce stock',
                  icon: AppIcons.minusCircle,
                  onPressed: () {},
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton.danger(label: 'Reverse sale', onPressed: () {}),
                const SizedBox(height: AppSpacing.md),
                const AppButton.primary(label: 'Disabled', onPressed: null),
                const SizedBox(height: AppSpacing.sm),
                AppButton.text(label: 'Text button', onPressed: () {}),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Stock badges'),
          const Padding(
            padding: AppSpacing.screenPadding,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                StockBadge(state: StockState.available),
                StockBadge(state: StockState.low),
                StockBadge(state: StockState.out),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Product rows'),
          const _SampleProductRow(
            name: 'Coke Mismo 290ml',
            category: 'Drinks',
            unit: ProductUnit.bottle,
            priceCentavos: 2000,
            stockMilli: 30000,
            minMilli: 6000,
          ),
          const _SampleProductRow(
            name: 'Lucky Me Pancit Canton Chilimansi',
            category: 'Noodles',
            unit: ProductUnit.pack,
            priceCentavos: 1650,
            stockMilli: 4000,
            minMilli: 10000,
          ),
          const _SampleProductRow(
            name: 'Dinorado rice',
            category: 'Rice',
            unit: ProductUnit.kilogram,
            priceCentavos: 6200,
            stockMilli: 0,
            minMilli: 5000,
          ),

          const _Gap(),
          const SectionHeader(title: 'Stat tiles'),
          Padding(
            padding: AppSpacing.screenPadding,
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: AppIcons.warning,
                    iconColor: AppColors.warning,
                    iconBackground: AppColors.warningTint,
                    value: '7',
                    label: AppStrings.stockLow,
                    onTap: () {},
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: StatTile(
                    icon: AppIcons.xCircle,
                    iconColor: AppColors.danger,
                    iconBackground: AppColors.dangerTint,
                    value: '2',
                    label: AppStrings.stockOut,
                    onTap: () {},
                  ),
                ),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Inputs'),
          Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final unit in ProductUnit.values)
                      ChoiceChip(
                        label: Text(unit.plural),
                        selected: unit == _unit,
                        onSelected: (_) {
                          setState(() => _unit = unit);
                          _validateQty(_qtyController.text);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                QuantityInput(
                  label: 'Quantity to add',
                  controller: _qtyController,
                  unit: _unit,
                  errorText: _qtyError,
                  helperText: qtyResult.isOk
                      ? 'Stored as ${qtyResult.value} milli-units '
                            '(${Quantity.format(qtyResult.value!, _unit)})'
                      : 'Use the buttons or type a number.',
                  onChanged: _validateQty,
                ),
                const SizedBox(height: AppSpacing.xl),
                MoneyInput(
                  label: 'Selling price',
                  isRequired: true,
                  controller: _moneyController,
                  errorText: _moneyError,
                  helperText: moneyResult.isOk
                      ? 'Stored as ${moneyResult.value} centavos '
                            '(${Money.format(moneyResult.value!)})'
                      : 'Price for one unit.',
                  onChanged: _validateMoney,
                ),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Sync status chip'),
          Container(
            margin: AppSpacing.screenPadding,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: const BoxDecoration(
              color: AppColors.bgHeader,
              borderRadius: AppRadius.cardAll,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                SyncStatusChip(
                  indicator: SyncIndicator.backedUp,
                  lastBackedUpAt: DateTime(2026, 11, 25, 14, 14),
                ),
                const SyncStatusChip(
                  indicator: SyncIndicator.offline,
                  pendingCount: 12,
                ),
                const SyncStatusChip(indicator: SyncIndicator.syncing),
                const SyncStatusChip(indicator: SyncIndicator.problem),
              ],
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Confirmation sheet'),
          Padding(
            padding: AppSpacing.screenPadding,
            child: AppButton.secondary(
              label: 'Show confirmation',
              onPressed: _showConfirm,
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Empty state'),
          _Frame(
            child: EmptyState(
              icon: AppIcons.package,
              title: 'No products yet',
              message: 'Add your first product to start tracking stock.',
              actionLabel: 'Add product',
              actionIcon: AppIcons.plus,
              onAction: () {},
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Error state'),
          _Frame(
            child: ErrorState(
              message:
                  'Products could not be loaded. Your data is safe on '
                  'this phone.',
              details: 'DatabaseException: sample error for review',
              onRetry: () {},
            ),
          ),

          const _Gap(),
          const SectionHeader(title: 'Loading placeholder'),
          const _Frame(height: 260, child: SkeletonList(count: 3)),
        ],
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: AppSpacing.section);
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.height = 380});

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: AppSpacing.screenPadding,
      child: SizedBox(height: height, child: child),
    );
  }
}

class _SampleProductRow extends StatelessWidget {
  const _SampleProductRow({
    required this.name,
    required this.category,
    required this.unit,
    required this.priceCentavos,
    required this.stockMilli,
    required this.minMilli,
  });

  final String name;
  final String category;
  final ProductUnit unit;
  final int priceCentavos;
  final int stockMilli;
  final int minMilli;

  @override
  Widget build(BuildContext context) {
    final state = evaluateStockState(
      stockMilli: stockMilli,
      minStockMilli: minMilli,
    );
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: () {},
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.listRow),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screen,
            vertical: AppSpacing.md,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$category · per ${unit.singular}',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    StockBadge(state: state),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(priceCentavos),
                  const SizedBox(height: 2),
                  Text(
                    Quantity.format(stockMilli, unit),
                    style: AppTypography.numeric(AppTypography.caption),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

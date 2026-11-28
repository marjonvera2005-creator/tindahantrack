import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../models/sale.dart';
import '../../../repositories/sales_repository.dart';

/// What the sheet did: the new sale for what the customer kept (null when
/// everything came back).
class ReturnDone {
  const ReturnDone(this.kept);
  final Sale? kept;
}

/// "Return some items": how many of each item came back.
Future<ReturnDone?> showReturnItemsSheet(
  BuildContext context, {
  required Sale sale,
  required List<SaleItem> items,
  required SalesRepository sales,
  String? byStaff,
}) => showModalBottomSheet<ReturnDone>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _ReturnSheet(
    sale: sale,
    items: items,
    sales: sales,
    byStaff: byStaff,
  ),
);

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({
    required this.sale,
    required this.items,
    required this.sales,
    this.byStaff,
  });

  final Sale sale;
  final List<SaleItem> items;
  final SalesRepository sales;

  /// The staff member doing the return, or null for the owner.
  final String? byStaff;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  late final Map<String, TextEditingController> _qty = {
    for (final i in widget.items) i.id: TextEditingController(),
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Returned amount for [i] in milli-units; 0 when empty, null when bad.
  int? _back(SaleItem i) {
    final text = _qty[i.id]!.text.trim();
    if (text.isEmpty) return 0;
    final v = Quantity.parse(text, i.unitSnapshot, allowZero: true).value;
    if (v == null || v > i.quantityMilli) return null;
    return v;
  }

  String? _lineError(SaleItem i) {
    final text = _qty[i.id]!.text.trim();
    if (text.isEmpty) return null;
    final r = Quantity.parse(text, i.unitSnapshot, allowZero: true);
    if (!r.isOk) return AppStrings.quantityError(r.error!, i.unitSnapshot);
    if (r.value! > i.quantityMilli) {
      return AppStrings.returnTooMany(
        Quantity.format(i.quantityMilli, i.unitSnapshot),
      );
    }
    return null;
  }

  int get _refund => widget.items.fold(0, (sum, i) {
    final b = _back(i) ?? 0;
    return sum + Money.lineTotal(i.unitPriceCentavos, b);
  });

  bool get _anything => widget.items.any((i) => (_back(i) ?? 0) > 0);
  bool get _valid => widget.items.every((i) => _back(i) != null);

  Future<void> _save() async {
    if (!_valid || !_anything) {
      setState(() => _error = AppStrings.returnChooseItems);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await widget.sales.returnItems(
      widget.sale.id,
      {for (final i in widget.items) i.id: _back(i)!},
      byStaff: widget.byStaff,
    );
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        Navigator.of(context).pop(ReturnDone(value));
      case Err(:final failure):
        setState(() {
          _saving = false;
          _error = failure == AppFailure.notFound
              ? AppStrings.returnProductGone
              : AppStrings.returnFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final refund = _refund;
    final newTotal = widget.sale.totalCentavos - refund;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          AppSpacing.lg,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(AppStrings.returnTitle, style: AppTypography.title),
            const SizedBox(height: AppSpacing.xs),
            Text(AppStrings.returnHint, style: AppTypography.caption),
            const SizedBox(height: AppSpacing.lg),
            for (final i in widget.items) ...[
              Text(i.productNameSnapshot, style: AppTypography.bodyStrong),
              Text(
                AppStrings.returnBought(
                  Quantity.format(i.quantityMilli, i.unitSnapshot),
                  Money.format(i.unitPriceCentavos),
                ),
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.xs),
              QuantityInput(
                label: AppStrings.returnHowMany,
                controller: _qty[i.id]!,
                unit: i.unitSnapshot,
                isRequired: false,
                errorText: _lineError(i),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(AppStrings.returnRefund, style: AppTypography.body),
                ),
                MoneyText(
                  refund,
                  style: AppTypography.heading,
                  color: AppColors.successText,
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.returnNewTotal,
                    style: AppTypography.caption,
                  ),
                ),
                MoneyText(newTotal),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _error!,
                  style: AppTypography.body.copyWith(
                    color: AppColors.dangerText,
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            AppButton.primary(
              label: AppStrings.returnSave,
              icon: Icons.assignment_return_outlined,
              isLoading: _saving,
              onPressed: _anything && _valid ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}

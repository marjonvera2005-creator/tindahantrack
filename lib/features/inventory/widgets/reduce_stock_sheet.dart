import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/utils/stock_state.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../repositories/inventory_repository.dart';
import '../../../repositories/sales_repository.dart';
import 'stock_sheet_frame.dart';

/// Reduce stock (I02). "Sold to customer" records a real sale.
/// Returns the saved change, or null if cancelled.
Future<StockChange?> showReduceStockSheet(
  BuildContext context, {
  required Product product,
  required InventoryRepository inventory,
  required SalesRepository sales,
}) => showModalBottomSheet<StockChange>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _ReduceStockSheet(
    product: product,
    inventory: inventory,
    saleId: sales.newSaleId(),
  ),
);

class _ReduceStockSheet extends StatefulWidget {
  const _ReduceStockSheet({
    required this.product,
    required this.inventory,
    required this.saleId,
  });

  final Product product;
  final InventoryRepository inventory;

  /// Made when the sheet opens: a double tap can never record two sales.
  final String saleId;

  @override
  State<_ReduceStockSheet> createState() => _ReduceStockSheetState();
}

class _ReduceStockSheetState extends State<_ReduceStockSheet> {
  final _qty = TextEditingController();
  late final _price = TextEditingController(
    text: Money.toInputString(widget.product.sellingPriceCentavos),
  );
  final _note = TextEditingController();
  ReduceReason? _reason;
  bool _attempted = false;
  bool _saving = false;
  String? _saveError;

  Product get p => widget.product;
  bool get _isSale => _reason == ReduceReason.soldToCustomer;

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  int? get _qtyMilli {
    final v = Quantity.parse(_qty.text, p.unit).value;
    return v != null && v <= p.stockQtyMilli ? v : null;
  }

  String? get _qtyError {
    final r = Quantity.parse(_qty.text, p.unit);
    if (!r.isOk) {
      return _attempted ? AppStrings.quantityError(r.error!, p.unit) : null;
    }
    if (r.value! > p.stockQtyMilli) {
      return AppStrings.onlyInStock(Quantity.format(p.stockQtyMilli, p.unit));
    }
    return null;
  }

  ({int? value, String? error}) get _priceValue {
    final r = Money.parse(_price.text, max: AppConstants.maxPriceCentavos);
    return r.isOk
        ? (value: r.value, error: null)
        : (value: null, error: AppStrings.moneyError(r.error!));
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _saveError = null;
    });
    final reason = _reason;
    final qty = _qtyMilli;
    final price = _priceValue;
    if (reason == null || qty == null || _qtyError != null) return;
    if (_isSale && price.error != null) return;
    if (!_isSale && _note.text.trim().length > AppConstants.noteMax) return;

    final qtyText = Quantity.format(qty, p.unit);
    final from = Quantity.format(p.stockQtyMilli, p.unit, withUnit: false);
    final to = Quantity.format(p.stockQtyMilli - qty, p.unit, withUnit: false);
    final ok = _isSale
        ? await ConfirmSheet.show(
            context,
            title: AppStrings.confirmSaleTitle,
            message: AppStrings.confirmSale(
              qtyText,
              p.name,
              Money.format(Money.lineTotal(price.value!, qty)),
              from,
              to,
            ),
            confirmLabel: AppStrings.recordSale,
          )
        : await ConfirmSheet.show(
            context,
            title: AppStrings.confirmReduceTitle,
            message: AppStrings.confirmReduce(
              qtyText,
              p.name,
              reason.label.toLowerCase(),
              from,
              to,
            ),
            confirmLabel: AppStrings.reduceStock,
          );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final result = await widget.inventory.reduceStock(
      p.id,
      qty,
      reason,
      unitPriceCentavos: _isSale ? price.value : null,
      note: _isSale ? null : _note.text,
      saleId: widget.saleId,
    );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err(:final failure):
        setState(() {
          _saving = false;
          _saveError = failure == AppFailure.insufficientStock
              ? AppStrings.notEnoughStock(p.name)
              : AppStrings.saveFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final qty = _qtyMilli;
    final price = _priceValue;
    final noteTooLong = _note.text.trim().length > AppConstants.noteMax;

    String? warning;
    var danger = false;
    if (qty != null) {
      final now = p.stockState;
      final next = evaluateStockState(
        stockMilli: p.stockQtyMilli - qty,
        minStockMilli: p.minStockMilli,
      );
      if (next == StockState.out) {
        warning = AppStrings.willBeOut;
        danger = true;
      } else if (next == StockState.low && now != StockState.low) {
        warning = AppStrings.willBeLow;
      }
    }

    return StockSheetFrame(
      title: '${AppStrings.reduceStock}: ${p.name}',
      subtitle: AppStrings.currentStock(
        Quantity.format(p.stockQtyMilli, p.unit),
      ),
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_saveError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                _saveError!,
                style: AppTypography.label.copyWith(
                  color: AppColors.dangerText,
                ),
              ),
            ),
          AppButton.primary(
            label: _isSale ? AppStrings.recordSale : AppStrings.reduceStock,
            isLoading: _saving,
            onPressed: _submit,
          ),
        ],
      ),
      children: [
        FieldShell(
          label: AppStrings.reasonLabel,
          isRequired: true,
          errorText: _attempted && _reason == null
              ? AppStrings.chooseReason
              : null,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final r in ReduceReason.values)
                ChoiceChip(
                  label: Text(r.label),
                  selected: _reason == r,
                  onSelected: (_) => setState(() => _reason = r),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        QuantityInput(
          label: AppStrings.quantityToRemove,
          controller: _qty,
          unit: p.unit,
          errorText: _qtyError,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (qty != null)
          StockPreview(
            text: AppStrings.stockWillBe(
              Quantity.format(p.stockQtyMilli - qty, p.unit),
            ),
            warning: warning,
            danger: danger,
          ),
        const SizedBox(height: AppSpacing.lg),
        if (_isSale)
          MoneyInput(
            label: AppStrings.salePriceLabel,
            isRequired: true,
            controller: _price,
            errorText: _attempted ? price.error : null,
            helperText: qty != null && price.value != null
                ? AppStrings.saleTotal(
                    Money.format(Money.lineTotal(price.value!, qty)),
                  )
                : AppStrings.priceFor(p.unit.singular),
            onChanged: (_) => setState(() {}),
          )
        else if (_reason != null)
          FieldShell(
            label: AppStrings.noteLabel,
            errorText: noteTooLong ? AppStrings.noteTooLong : null,
            child: TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: appInputDecoration(
                hasError: noteTooLong,
                hintText: AppStrings.reduceNoteHint,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
      ],
    );
  }
}

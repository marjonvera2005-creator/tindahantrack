import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../repositories/inventory_repository.dart';
import 'stock_sheet_frame.dart';

/// Add stock (I01). Returns the saved change, or null if cancelled.
Future<StockChange?> showAddStockSheet(
  BuildContext context, {
  required Product product,
  required InventoryRepository inventory,
}) => showModalBottomSheet<StockChange>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _AddStockSheet(product: product, inventory: inventory),
);

class _AddStockSheet extends StatefulWidget {
  const _AddStockSheet({required this.product, required this.inventory});

  final Product product;
  final InventoryRepository inventory;

  @override
  State<_AddStockSheet> createState() => _AddStockSheetState();
}

class _AddStockSheetState extends State<_AddStockSheet> {
  final _qty = TextEditingController();
  late final _cost = TextEditingController(
    text: widget.product.purchasePriceCentavos == 0
        ? ''
        : Money.toInputString(widget.product.purchasePriceCentavos),
  );
  final _note = TextEditingController();
  bool _updateCost = true;

  /// Tingi: the owner types boxes/packs instead of pieces.
  late bool _byPack = widget.product.hasPack;
  bool _attempted = false;
  bool _saving = false;
  String? _saveError;

  Product get p => widget.product;

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Packs are whole numbers; their size is in the product's unit.
  ProductUnit get _typedUnit => _byPack ? ProductUnit.pack : p.unit;

  /// Pieces (product unit) to add.
  int? get _qtyMilli {
    final typed = Quantity.parse(_qty.text, _typedUnit).value;
    if (typed == null) return null;
    return _byPack ? typed * p.packSizeMilli! ~/ 1000 : typed;
  }

  String? get _qtyError {
    final r = Quantity.parse(_qty.text, _typedUnit);
    if (!r.isOk) {
      return _attempted
          ? AppStrings.quantityError(r.error!, _typedUnit)
          : null;
    }
    if (p.stockQtyMilli + _qtyMilli! > AppConstants.maxQuantityMilli) {
      return AppStrings.stockTooHigh;
    }
    return null;
  }

  /// The cost typed, per piece. In pack mode it is typed per pack.
  int? _perPiece(int? typed) {
    if (typed == null || !_byPack) return typed;
    return (typed * 1000 / p.packSizeMilli!).round();
  }

  /// Null = keep the product's cost; otherwise the typed cost.
  ({int? value, String? error}) get _costValue {
    if (_cost.text.trim().isEmpty) return (value: null, error: null);
    final r = Money.parse(_cost.text, max: AppConstants.maxPriceCentavos);
    return r.isOk
        ? (value: r.value, error: null)
        : (value: null, error: AppStrings.moneyError(r.error!));
  }

  bool get _costChanged {
    final v = _perPiece(_costValue.value);
    return v != null && v != p.purchasePriceCentavos;
  }

  void _switchMode(bool byPack) {
    if (byPack == _byPack) return;
    setState(() {
      _byPack = byPack;
      _qty.clear();
      final cost = p.purchasePriceCentavos;
      _cost.text = cost == 0
          ? ''
          : Money.toInputString(
              byPack ? cost * p.packSizeMilli! ~/ 1000 : cost,
            );
    });
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _saveError = null;
    });
    final qty = _qtyMilli;
    final cost = _costValue;
    if (qty == null || _qtyError != null || cost.error != null) return;
    if (_note.text.trim().length > AppConstants.noteMax) return;

    final from = Quantity.format(p.stockQtyMilli, p.unit, withUnit: false);
    final to = Quantity.format(p.stockQtyMilli + qty, p.unit, withUnit: false);
    final costPerPiece = _perPiece(cost.value);
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.confirmAddTitle,
      message: AppStrings.confirmAdd(
        Quantity.format(qty, p.unit),
        p.name,
        from,
        to,
      ),
      confirmLabel: AppStrings.addStock,
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final result = await widget.inventory.addStock(
      p.id,
      qty,
      unitCostCentavos: costPerPiece,
      updatePurchaseCost: _costChanged && _updateCost,
      note: _note.text,
    );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err():
        setState(() {
          _saving = false;
          _saveError = AppStrings.saveFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final qty = _qtyMilli;
    final cost = _costValue;
    final noteTooLong = _note.text.trim().length > AppConstants.noteMax;

    return StockSheetFrame(
      title: '${AppStrings.addStock}: ${p.name}',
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
            label: AppStrings.addStock,
            isLoading: _saving,
            onPressed: _submit,
          ),
        ],
      ),
      children: [
        if (p.hasPack) ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: true, label: Text(p.packName!)),
              ButtonSegment(value: false, label: Text(p.unit.plural)),
            ],
            selected: {_byPack},
            onSelectionChanged: (s) => _switchMode(s.first),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        QuantityInput(
          label: _byPack
              ? AppStrings.packsToAdd(p.packName!)
              : AppStrings.quantityToAdd,
          controller: _qty,
          unit: _typedUnit,
          autofocus: true,
          errorText: _qtyError,
          helperText: _byPack
              ? AppStrings.packEquals(
                  p.packName!,
                  Quantity.format(p.packSizeMilli!, p.unit),
                )
              : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (qty != null && _qtyError == null)
          StockPreview(
            text: _byPack
                ? AppStrings.packsAddPreview(
                    Quantity.format(qty, p.unit),
                    Quantity.format(p.stockQtyMilli + qty, p.unit),
                  )
                : AppStrings.newStockWillBe(
                    Quantity.format(p.stockQtyMilli + qty, p.unit),
                  ),
          ),
        const SizedBox(height: AppSpacing.lg),
        MoneyInput(
          label: _byPack
              ? AppStrings.costPerPackThisTime(p.packName!)
              : AppStrings.costThisTime,
          controller: _cost,
          errorText: _attempted ? cost.error : null,
          helperText: AppStrings.costThisTimeHelper,
          onChanged: (_) => setState(() {}),
        ),
        if (_costChanged)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _updateCost,
            onChanged: (v) => setState(() => _updateCost = v ?? false),
            title: Text(
              AppStrings.updateProductCost,
              style: AppTypography.body,
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        FieldShell(
          label: AppStrings.noteLabel,
          errorText: noteTooLong ? AppStrings.noteTooLong : null,
          child: TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: appInputDecoration(
              hasError: noteTooLong,
              hintText: AppStrings.restockNoteHint,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}

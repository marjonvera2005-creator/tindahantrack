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
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../models/sale.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/sales_repository.dart';
import '../../../session/owner_session.dart';
import '../../../models/customer.dart';
import '../../customers/widgets/customer_picker_sheet.dart';
import '../../inventory/widgets/product_picker_sheet.dart';
import '../../scanner/barcode_scanner_screen.dart';
import '../../scanner/link_barcode.dart';
import 'sale_detail_screen.dart';

/// SL02: several products in one sale, with editable prices, cash received
/// and change. Saved in one transaction on the phone (works offline).
class RecordSaleScreen extends StatefulWidget {
  const RecordSaleScreen({super.key});

  @override
  State<RecordSaleScreen> createState() => _RecordSaleScreenState();
}

class _Line {
  _Line(this.product)
    : qty = TextEditingController(text: '1'),
      price = TextEditingController(
        text: Money.toInputString(product.sellingPriceCentavos),
      );

  Product product;

  /// Tingi: this line is typed in whole packs (boxes) at a pack price.
  bool byPack = false;
  final TextEditingController qty;
  final TextEditingController price;

  void dispose() {
    qty.dispose();
    price.dispose();
  }
}

/// How one product's stock changed with the saved sale.
class _StockChange {
  const _StockChange(this.product, this.beforeMilli);

  /// The product as saved (stock after the sale).
  final Product product;
  final int beforeMilli;
}

class _RecordSaleScreenState extends State<RecordSaleScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;

  /// Created when the screen opens: saving twice can't make two sales.
  late String _saleId = _session.sales.newSaleId();
  final List<_Line> _lines = [];
  final _cash = TextEditingController();
  bool _attempted = false;
  bool _saving = false;
  String? _formError;
  Sale? _saved;
  List<_StockChange> _stockChanges = const [];
  bool _quickSale = false;

  /// Utang (listahan): the sale is owed by [_customer], no cash now.
  bool _utang = false;
  CustomerWithBalance? _customer;

  @override
  void initState() {
    super.initState();
    _session.settings.quickSale().then((on) {
      if (mounted) setState(() => _quickSale = on);
    });
  }

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _cash.dispose();
    super.dispose();
  }

  // ---- values and validation ----

  /// What the quantity box is counted in: packs, or the product's unit.
  ProductUnit _typedUnit(_Line l) =>
      l.byPack ? ProductUnit.pack : l.product.unit;

  /// Quantity in the product's unit (packs are turned into pieces).
  int? _qtyOf(_Line l) {
    final typed = Quantity.parse(l.qty.text, _typedUnit(l)).value;
    if (typed == null) return null;
    return l.byPack ? typed * l.product.packSizeMilli! ~/ 1000 : typed;
  }

  /// Price of one piece. A pack line is typed per pack and must split
  /// exactly into pieces (the sale is saved per piece).
  int? _priceOf(_Line l) {
    final typed = Money.parse(
      l.price.text,
      max: AppConstants.maxPriceCentavos,
    ).value;
    if (typed == null || !l.byPack) return typed;
    final size = l.product.packSizeMilli!;
    if ((typed * 1000) % size != 0) return null;
    return typed * 1000 ~/ size;
  }

  /// One more on the line: one pack in pack mode, else one piece.
  void _addOne(_Line l) {
    final typed = Quantity.parse(l.qty.text, _typedUnit(l)).value ?? 0;
    l.qty.text = Quantity.toInputString(typed + AppConstants.milliPerUnit);
  }

  int _oneMore(_Line l) =>
      l.byPack ? l.product.packSizeMilli! : AppConstants.milliPerUnit;

  void _setByPack(_Line l, bool byPack) {
    final p = l.product;
    setState(() {
      l.byPack = byPack;
      l.qty.text = '1';
      l.price.text = Money.toInputString(
        byPack
            ? (p.packPriceCentavos ??
                  p.sellingPriceCentavos * p.packSizeMilli! ~/ 1000)
            : p.sellingPriceCentavos,
      );
    });
  }

  String? _qtyError(_Line l) {
    final r = Quantity.parse(l.qty.text, _typedUnit(l));
    if (!r.isOk) return AppStrings.quantityError(r.error!, _typedUnit(l));
    if (_qtyOf(l)! > l.product.stockQtyMilli) {
      return AppStrings.onlyLeft(
        Quantity.format(l.product.stockQtyMilli, l.product.unit),
        l.product.name,
      );
    }
    return null;
  }

  String? _priceError(_Line l) {
    final r = Money.parse(l.price.text, max: AppConstants.maxPriceCentavos);
    if (!r.isOk) return AppStrings.moneyError(r.error!);
    if (l.byPack && _priceOf(l) == null) {
      return AppStrings.packPriceUneven(
        Quantity.format(l.product.packSizeMilli!, l.product.unit),
      );
    }
    return null;
  }

  int? _lineTotal(_Line l) {
    final q = _qtyOf(l), p = _priceOf(l);
    return q == null || p == null ? null : Money.lineTotal(p, q);
  }

  int get _total => _lines.fold(0, (sum, l) => sum + (_lineTotal(l) ?? 0));

  /// Null when empty (cash is optional; none for utang).
  int? get _cashValue => _utang ? null : _cashValueTyped;

  int? get _cashValueTyped =>
      _cash.text.trim().isEmpty ? null : Money.parse(_cash.text).value;

  String? get _cashError {
    if (_utang || _cash.text.trim().isEmpty) return null;
    final r = Money.parse(_cash.text);
    if (!r.isOk) return AppStrings.moneyError(r.error!);
    if (r.value! < _total) return AppStrings.cashTooLow;
    return null;
  }

  bool get _valid =>
      _lines.isNotEmpty &&
      (!_utang || _customer != null) &&
      _lines.every((l) => _qtyError(l) == null && _priceError(l) == null) &&
      _cashError == null;

  // ---- actions ----

  Future<void> _addProduct() async {
    final p = await showProductPicker(
      context,
      products: _session.products,
      disableOutOfStock: true,
    );
    if (p == null || !mounted) return;
    setState(() {
      _formError = null;
      final existing = _lines.where((l) => l.product.id == p.id).firstOrNull;
      if (existing == null) {
        _lines.add(_Line(p));
        return;
      }
      // Same product again: one more on the same line.
      existing.product = p;
      _addOne(existing);
    });
  }

  /// Camera stays open; each scan adds one of that product to the sale.
  /// With Quick sale on, "Finish sale" records it straight away.
  Future<void> _scan() async {
    final finish = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BarcodeScannerScreen(
          title: AppStrings.scanItems,
          onScan: _addByBarcode,
          finishLabel: _quickSale ? AppStrings.finishSale : null,
        ),
      ),
    );
    if (finish == true && mounted && _lines.isNotEmpty) {
      await _submit(confirm: false);
    }
  }

  Future<ScanFeedback> _addByBarcode(String code) async {
    var found = await _session.products.findByBarcode(code);
    if (!mounted) return const ScanFeedback.problem('');
    if (found == null && context.isStaffNow) {
      // Linking a barcode changes the product: the owner does that.
      return ScanFeedback.problem(AppStrings.scanNotLinkedStaff(code));
    }
    if (found == null) {
      // Not linked yet: ask which product it is, then sell it.
      final outcome = await linkUnknownBarcode(
        context,
        products: _session.products,
        code: code,
      );
      if (!mounted) return const ScanFeedback.problem('');
      switch (outcome) {
        case Linked(:final product):
          found = product;
        case LinkCancelled():
          return ScanFeedback.problem(AppStrings.scanNotFound(code));
        case LinkRefused(:final message):
          return ScanFeedback.problem(message);
      }
    }
    final p = found;
    if (!p.isActive) {
      return ScanFeedback.problem(AppStrings.scanArchived(p.name));
    }
    if (p.stockQtyMilli == 0) {
      return ScanFeedback.problem(AppStrings.scanOutOfStock(p.name));
    }
    final existing = _lines.where((l) => l.product.id == p.id).firstOrNull;
    final next = existing == null
        ? AppConstants.milliPerUnit
        : (_qtyOf(existing) ?? 0) + _oneMore(existing);
    if (next > p.stockQtyMilli) {
      return ScanFeedback.problem(
        AppStrings.onlyLeft(Quantity.format(p.stockQtyMilli, p.unit), p.name),
      );
    }
    late final _Line line;
    setState(() {
      _formError = null;
      if (existing == null) {
        line = _Line(p);
        _lines.add(line);
      } else {
        existing.product = p;
        _addOne(existing);
        line = existing;
      }
    });
    return _scanFeedback(line);
  }

  /// "Added Coke (6 pcs)…" plus − 6 + on the scanner, so 6 of the same
  /// item need one scan.
  ScanFeedback _scanFeedback(_Line l) {
    final p = l.product;
    final qty = _qtyOf(l) ?? 0;
    return ScanFeedback.ok(
      AppStrings.scanAdded(
        p.name,
        Quantity.format(qty, p.unit),
        Quantity.format(p.stockQtyMilli - qty, p.unit),
        Money.format(_total),
      ),
      quantity: l.qty.text,
      onStep: (step) async => _changeScanned(l, step),
      onSetCount: (count) async => _setScanned(l, count),
    );
  }

  /// − or + on the scanner. − at 1 takes the item off the sale.
  ScanFeedback _changeScanned(_Line l, int step) {
    if (!_lines.contains(l)) {
      return ScanFeedback.problem(AppStrings.scanRemoved(l.product.name));
    }
    final typed = Quantity.parse(l.qty.text, _typedUnit(l)).value ??
        AppConstants.milliPerUnit;
    final next = typed + step * AppConstants.milliPerUnit;
    if (next <= 0) {
      _remove(l);
      return ScanFeedback.problem(AppStrings.scanRemoved(l.product.name));
    }
    return _setTyped(l, next);
  }

  ScanFeedback _setScanned(_Line l, int count) {
    if (!_lines.contains(l)) {
      return ScanFeedback.problem(AppStrings.scanRemoved(l.product.name));
    }
    return _setTyped(l, count * AppConstants.milliPerUnit);
  }

  /// Sets the typed quantity (pieces, or packs in pack mode) if the stock
  /// allows it; otherwise keeps it and says how many are left.
  ScanFeedback _setTyped(_Line l, int typedMilli) {
    final p = l.product;
    final pieces = l.byPack
        ? typedMilli * p.packSizeMilli! ~/ 1000
        : typedMilli;
    if (pieces > p.stockQtyMilli) {
      final f = _scanFeedback(l);
      return ScanFeedback.ok(
        AppStrings.onlyLeft(Quantity.format(p.stockQtyMilli, p.unit), p.name),
        quantity: f.quantity,
        onStep: f.onStep,
        onSetCount: f.onSetCount,
      );
    }
    setState(() {
      _formError = null;
      l.qty.text = Quantity.toInputString(typedMilli);
    });
    return _scanFeedback(l);
  }

  void _remove(_Line l) {
    setState(() {
      _lines.remove(l);
      _formError = null;
    });
    l.dispose();
  }

  Future<void> _chooseCustomer() async {
    final c = await showCustomerPicker(
      context,
      customers: _session.customers,
    );
    if (c != null && mounted) {
      setState(() {
        _customer = c;
        _formError = null;
      });
    }
  }

  Future<void> _submit({bool confirm = true}) async {
    setState(() {
      _attempted = true;
      _formError = _lines.isEmpty
          ? AppStrings.addOneProduct
          : (_utang && _customer == null)
          ? AppStrings.utangChooseCustomer
          : null;
    });
    if (!_valid) return;
    final customer = _customer;
    final owed = _utang ? customer : null;
    final newBalance = owed == null ? null : owed.balanceCentavos + _total;
    final limit = owed?.customer.creditLimitCentavos;

    final ok = !confirm || await ConfirmSheet.show(
      context,
      title: AppStrings.saleConfirmTitle,
      message: owed == null
          ? AppStrings.saleConfirmMessage(_lines.length, Money.format(_total)) +
                (customer == null
                    ? ''
                    : '\n${AppStrings.customerReceiptLine(customer.customer.name)}')
          : AppStrings.utangConfirmMessage(
              owed.customer.name,
              Money.format(_total),
              Money.format(newBalance!),
            ) +
            (limit != null && newBalance > limit
                ? '\n\n${AppStrings.utangOverLimit(Money.format(limit))}'
                : ''),
      confirmLabel: AppStrings.recordSale,
      details: Column(
        children: [
          for (final l in _lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${Quantity.format(_qtyOf(l)!, l.product.unit)} '
                      '${l.product.name}',
                      style: AppTypography.body,
                    ),
                  ),
                  MoneyText(_lineTotal(l)!),
                ],
              ),
            ),
        ],
      ),
    );
    if (!ok || !mounted) return;

    setState(() => _saving = true);
    final result = await _session.sales.createSale(
      SaleDraft(
        id: _saleId,
        amountReceivedCentavos: _cashValue,
        paymentMethod: _utang ? PaymentMethod.utang : PaymentMethod.cash,
        customerId: customer?.customer.id,
        staffId: context.staffIdNow,
        lines: [
          for (final l in _lines)
            SaleLineDraft(
              productId: l.product.id,
              quantityMilli: _qtyOf(l)!,
              unitPriceCentavos: _priceOf(l)!,
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        // Read the stock back from the saved data, so the screen shows
        // exactly what was taken off the shelf.
        final changes = <_StockChange>[];
        for (final l in _lines) {
          final item = await _session.products.find(l.product.id);
          if (item == null) continue;
          changes.add(
            _StockChange(item.product, item.product.stockQtyMilli + _qtyOf(l)!),
          );
        }
        if (!mounted) return;
        setState(() {
          _saving = false;
          _saved = value;
          _stockChanges = changes;
        });
      case Err(:final failure, :final detail):
        // Stock may have changed since the products were added.
        await _refreshStock();
        if (!mounted) return;
        setState(() {
          _saving = false;
          _formError = switch ((failure, detail)) {
            (AppFailure.insufficientStock, _) => null, // shown on the line
            (_, SaleRule.cashTooLow) => null, // shown under cash
            _ => AppStrings.saleSaveFailed,
          };
        });
    }
  }

  Future<void> _refreshStock() async {
    for (final l in _lines) {
      final item = await _session.products.find(l.product.id);
      if (item != null) l.product = item.product;
    }
  }

  void _newSale() {
    setState(() {
      for (final l in _lines) {
        l.dispose();
      }
      _lines.clear();
      _cash.clear();
      _attempted = false;
      _formError = null;
      _saved = null;
      _stockChanges = const [];
      _utang = false;
      _customer = null;
      _saleId = _session.sales.newSaleId();
    });
  }

  Future<void> _confirmLeave() async {
    final leave = await ConfirmSheet.show(
      context,
      title: AppStrings.discardSaleTitle,
      message: AppStrings.discardSaleMessage,
      confirmLabel: AppStrings.discard,
      cancelLabel: AppStrings.keepEditing,
      isDanger: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return PopScope(
      canPop: saved != null || _lines.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppStrings.recordSaleTitle)),
        body: saved != null ? _successView(saved) : _form(),
      ),
    );
  }

  Widget _form() {
    final cash = _cashValue;
    final cashError = _cashError;
    final showChange = cash != null && cashError == null && _lines.isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              // Who is buying: optional for cash, needed for utang.
              _CustomerChoice(
                customer: _customer,
                total: _total,
                utang: _utang,
                showError: _attempted && _utang && _customer == null,
                onChoose: _saving ? null : _chooseCustomer,
                onClear: _saving || _customer == null
                    ? null
                    : () => setState(() => _customer = null),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_lines.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.shopping_basket_outlined,
                        size: 48,
                        color: AppColors.green700,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        AppStrings.saleEmptyHint,
                        textAlign: TextAlign.center,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final l in _lines) ...[
                _lineCard(l),
                const SizedBox(height: AppSpacing.md),
              ],
              Row(
                children: [
                  Expanded(
                    child: AppButton.secondary(
                      label: AppStrings.scanShort,
                      icon: Icons.qr_code_scanner,
                      onPressed: _saving ? null : _scan,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton.secondary(
                      label: AppStrings.addProductToSale,
                      icon: AppIcons.plus,
                      onPressed: _saving ? null : _addProduct,
                    ),
                  ),
                ],
              ),
              if (_lines.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxl),
                Text(AppStrings.paidWith, style: AppTypography.label),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.payments_outlined),
                      label: Text(AppStrings.paidCash),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.menu_book_outlined),
                      label: Text(AppStrings.paidUtang),
                    ),
                  ],
                  selected: {_utang},
                  onSelectionChanged: _saving
                      ? null
                      : (s) => setState(() {
                          _utang = s.first;
                          _formError = null;
                        }),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_utang)
                  Text(
                    _customer == null
                        ? AppStrings.utangChooseCustomerTop
                        : AppStrings.utangFor(_customer!.customer.name),
                    style: AppTypography.body.copyWith(
                      color: _customer == null && _attempted
                          ? AppColors.dangerText
                          : AppColors.textSecondary,
                    ),
                  )
                else
                  MoneyInput(
                    label: AppStrings.cashReceived,
                    controller: _cash,
                    helperText: AppStrings.cashReceivedHint,
                    errorText: cashError,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                  ),
              ],
            ],
          ),
        ),
        _bottomPanel(showChange ? cash - _total : null),
      ],
    );
  }

  Widget _lineCard(_Line l) {
    final p = l.product;
    final qtyError = _attempted ? _qtyError(l) : null;
    final priceError = _attempted ? _priceError(l) : null;
    final lineTotal = _lineTotal(l);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: AppTypography.bodyStrong),
                      Text(_stockLine(l), style: AppTypography.caption),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '${AppStrings.removeLine} ${p.name}',
                  icon: const Icon(Icons.close),
                  onPressed: _saving ? null : () => _remove(l),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (p.hasPack) ...[
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(p.unit.plural)),
                        ButtonSegment(value: true, label: Text(p.packName!)),
                      ],
                      selected: {l.byPack},
                      onSelectionChanged: _saving
                          ? null
                          : (s) => _setByPack(l, s.first),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  QuantityInput(
                    label: l.byPack
                        ? AppStrings.packsCount(p.packName!)
                        : AppStrings.quantityShort,
                    controller: l.qty,
                    unit: _typedUnit(l),
                    helperText: l.byPack && _qtyOf(l) != null
                        ? AppStrings.packPieces(
                            Quantity.format(_qtyOf(l)!, p.unit),
                          )
                        : null,
                    errorText: qtyError,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: MoneyInput(
                          label: l.byPack
                              ? AppStrings.pricePerPack(p.packName!)
                              : AppStrings.priceEach,
                          controller: l.price,
                          isRequired: true,
                          errorText: priceError,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: lineTotal == null
                            ? const Text('—', style: AppTypography.bodyStrong)
                            : MoneyText(lineTotal),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomPanel(int? change) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      shadowColor: AppColors.shadow,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.md,
            AppSpacing.screen,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.totalLabel,
                      style: AppTypography.heading,
                    ),
                  ),
                  MoneyText(_total, style: AppTypography.title),
                ],
              ),
              if (change != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.changeLabel,
                          style: AppTypography.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      MoneyText(change, color: AppColors.successText),
                    ],
                  ),
                ),
              if (_formError != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    _formError!,
                    style: AppTypography.body.copyWith(
                      color: AppColors.dangerText,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              AppButton.primary(
                label: AppStrings.recordSale,
                icon: Icons.point_of_sale_outlined,
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "In stock: 24 → 23 after this sale" while the quantity is valid.
  String _stockLine(_Line l) {
    final p = l.product;
    final now = Quantity.format(p.stockQtyMilli, p.unit);
    final q = _qtyOf(l);
    if (q == null || q <= 0 || q > p.stockQtyMilli) {
      return AppStrings.inStockNow(now);
    }
    return AppStrings.stockAfterSale(
      now,
      Quantity.format(p.stockQtyMilli - q, p.unit),
    );
  }

  Widget _stockLeft() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.stockLeftTitle,
              style: AppTypography.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            for (final c in _stockChanges)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        '${Quantity.format(c.beforeMilli, c.product.unit)}'
                        ' → '
                        '${Quantity.format(c.product.stockQtyMilli, c.product.unit)}',
                        textAlign: TextAlign.end,
                        style: AppTypography.numeric(AppTypography.bodyStrong),
                      ),
                    ),
                    if (c.product.stockState != StockState.available) ...[
                      const SizedBox(width: AppSpacing.xs),
                      _StateTag(out: c.product.stockState == StockState.out),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _successView(Sale sale) {
    final change = sale.changeCentavos;
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: box.maxHeight - 2 * AppSpacing.xxl,
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: AppColors.successTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      AppIcons.check,
                      size: 40,
                      color: AppColors.successText,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      AppStrings.saleDone(sale.transactionNo),
                      style: AppTypography.title,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppStrings.totalLabel,
                          style: AppTypography.body,
                        ),
                      ),
                      MoneyText(
                        sale.totalCentavos,
                        style: AppTypography.heading,
                      ),
                    ],
                  ),
                  if (change != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppStrings.changeLabel,
                            style: AppTypography.body,
                          ),
                        ),
                        MoneyText(
                          change,
                          style: AppTypography.heading,
                          color: AppColors.successText,
                        ),
                      ],
                    ),
                  ],
                  if (_stockChanges.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _stockLeft(),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: AppStrings.viewSale,
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => SaleDetailScreen(saleId: sale.id),
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  AppButton.primary(
                    label: AppStrings.newSale,
                    icon: AppIcons.plus,
                    onPressed: _newSale,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton.text(
                    label: AppStrings.done,
                    expand: true,
                    large: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Who is buying (top of the sale). For utang it also shows the balance
/// before and after this sale.
class _CustomerChoice extends StatelessWidget {
  const _CustomerChoice({
    required this.customer,
    required this.total,
    required this.utang,
    required this.showError,
    required this.onChoose,
    required this.onClear,
  });

  final CustomerWithBalance? customer;
  final int total;
  final bool utang;
  final bool showError;
  final VoidCallback? onChoose;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final limit = c?.customer.creditLimitCentavos;
    final after = c == null ? null : c.balanceCentavos + total;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardAll,
        side: BorderSide(
          color: showError ? AppColors.danger : AppColors.border,
        ),
      ),
      child: ListTile(
        leading: const Icon(Icons.person_outline),
        title: Text(
          c?.customer.name ??
              (utang
                  ? AppStrings.utangChooseCustomer
                  : AppStrings.customerOptional),
        ),
        subtitle: c == null
            ? Text(AppStrings.customerOptionalHint, style: AppTypography.caption)
            : !utang
            ? null
            : Text(
                AppStrings.utangBalanceAfter(
                  Money.format(c.balanceCentavos),
                  Money.format(after!),
                ) +
                    (limit != null && after > limit
                        ? ' · ${AppStrings.utangOverLimitShort}'
                        : ''),
                style: AppTypography.caption.copyWith(
                  color: limit != null && after > limit
                      ? AppColors.dangerText
                      : null,
                ),
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              c == null ? AppStrings.choose : AppStrings.change,
              style: AppTypography.label.copyWith(color: AppColors.green700),
            ),
            if (onClear != null)
              IconButton(
                tooltip: AppStrings.removeCustomerFromSale,
                icon: const Icon(Icons.close),
                onPressed: onClear,
              ),
          ],
        ),
        onTap: onChoose,
      ),
    );
  }
}

/// Small "Low" / "Out" tag next to a product's new stock.
class _StateTag extends StatelessWidget {
  const _StateTag({required this.out});

  final bool out;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: out ? AppColors.dangerTint : AppColors.warningTint,
        borderRadius: AppRadius.pillAll,
      ),
      child: Text(
        out ? AppStrings.stockNowOut : AppStrings.stockNowLow,
        style: AppTypography.caption.copyWith(
          fontWeight: FontWeight.w700,
          color: out ? AppColors.dangerText : AppColors.warningText,
        ),
      ),
    );
  }
}

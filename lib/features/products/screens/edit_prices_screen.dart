import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../models/product_query.dart';
import '../../../providers/session_provider.dart';
import '../../../session/owner_session.dart';

/// Products > Edit prices: selling price and cost of many products in one
/// list, with "raise all shown". Past sales keep their own prices.
class EditPricesScreen extends StatefulWidget {
  const EditPricesScreen({super.key});

  @override
  State<EditPricesScreen> createState() => _EditPricesScreenState();
}

class _Row {
  _Row(this.item)
    : price = TextEditingController(
        text: Money.toInputString(item.product.sellingPriceCentavos),
      ),
      cost = TextEditingController(
        text: item.product.purchasePriceCentavos == 0
            ? ''
            : Money.toInputString(item.product.purchasePriceCentavos),
      );

  final ProductListItem item;
  final TextEditingController price;
  final TextEditingController cost;

  int? get priceValue => Money.parse(
    price.text,
    allowZero: false,
    max: AppConstants.maxPriceCentavos,
  ).value;

  int? get costValue => cost.text.trim().isEmpty
      ? 0
      : Money.parse(cost.text, max: AppConstants.maxPriceCentavos).value;

  bool get invalid => priceValue == null || costValue == null;

  bool get changed =>
      !invalid &&
      (priceValue != item.product.sellingPriceCentavos ||
          costValue != item.product.purchasePriceCentavos);

  void dispose() {
    price.dispose();
    cost.dispose();
  }
}

enum _RaiseBy { pesos, percent }

class _EditPricesScreenState extends State<EditPricesScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;
  final _search = TextEditingController();
  List<_Row>? _rows;
  String? _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    for (final r in _rows ?? const <_Row>[]) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _session.products.list(const ProductQuery());
    items.sort((a, b) {
      final ca = a.categoryName ?? '￿', cb = b.categoryName ?? '￿';
      final c = ca.toLowerCase().compareTo(cb.toLowerCase());
      return c != 0
          ? c
          : a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase());
    });
    if (!mounted) return;
    for (final r in _rows ?? const <_Row>[]) {
      r.dispose();
    }
    setState(() {
      _rows = [
        for (final i in items)
          _Row(i)
            ..price.addListener(_changed)
            ..cost.addListener(_changed),
      ];
    });
  }

  void _changed() => setState(() {});

  List<_Row> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final r in _rows ?? const <_Row>[])
        if ((_category == null ||
                (r.item.categoryName ?? AppStrings.uncategorized) ==
                    _category) &&
            (q.isEmpty || r.item.product.name.toLowerCase().contains(q)))
          r,
    ];
  }

  Future<void> _raise() async {
    final shown = _shown;
    if (shown.isEmpty) return;
    final choice = await showDialog<({_RaiseBy by, String amount})>(
      context: context,
      builder: (_) => _RaiseDialog(count: shown.length),
    );
    if (choice == null) return;
    final amount = Money.parse(choice.amount).value;
    if (amount == null || amount == 0) return;
    for (final r in shown) {
      final now = r.priceValue;
      if (now == null) continue;
      final next = choice.by == _RaiseBy.pesos
          ? now + amount
          // amount is in centavos: "10" % = 1000 -> 10%.
          : (now * (10000 + amount) / 10000).round();
      r.price.text = Money.toInputString(
        next.clamp(1, AppConstants.maxPriceCentavos),
      );
    }
  }

  Future<void> _save() async {
    final rows = _rows ?? const <_Row>[];
    if (rows.any((r) => r.invalid)) {
      _say(AppStrings.pricesFixFirst);
      return;
    }
    final changed = [for (final r in rows) if (r.changed) r];
    if (changed.isEmpty) {
      _say(AppStrings.pricesNothingChanged);
      return;
    }
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.pricesConfirmTitle(changed.length),
      message: AppStrings.pricesConfirmMessage,
      confirmLabel: AppStrings.pricesSave,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final r = await _session.products.updatePrices({
      for (final row in changed)
        row.item.product.id: (price: row.priceValue!, cost: row.costValue!),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case Ok(:final value):
        _say(AppStrings.pricesSaved(value));
        await _load();
      case Err(:final detail):
        _say(AppStrings.pricesFailed(detail));
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _leave() async {
    final leave = await ConfirmSheet.show(
      context,
      title: AppStrings.countDiscardTitle,
      message: AppStrings.pricesDiscardMessage,
      confirmLabel: AppStrings.discard,
      isDanger: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final shown = _shown;
    final changedCount = rows?.where((r) => r.changed).length ?? 0;
    final dirty = rows?.any((r) => r.changed || r.invalid) ?? false;
    final categories = <String>{
      for (final r in rows ?? const <_Row>[])
        r.item.categoryName ?? AppStrings.uncategorized,
    }.toList();

    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppStrings.pricesTitle),
          actions: [
            IconButton(
              tooltip: AppStrings.pricesRaise,
              icon: const Icon(Icons.trending_up),
              onPressed: rows == null ? null : _raise,
            ),
          ],
        ),
        body: rows == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.md,
                      AppSpacing.screen,
                      AppSpacing.sm,
                    ),
                    child: TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: AppStrings.searchProducts,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen,
                      ),
                      children: [
                        for (final c in [null, ...categories])
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            child: ChoiceChip(
                              label: Text(c ?? AppStrings.allCategories),
                              selected: _category == c,
                              onSelected: (_) => setState(() => _category = c),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
                      itemCount: shown.length,
                      itemBuilder: (context, n) => _PriceRow(row: shown[n]),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: rows == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.sm,
                    AppSpacing.screen,
                    AppSpacing.md,
                  ),
                  child: AppButton.primary(
                    label: changedCount == 0
                        ? AppStrings.pricesSave
                        : AppStrings.pricesSaveN(changedCount),
                    icon: Icons.check,
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                ),
              ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.row});
  final _Row row;

  @override
  Widget build(BuildContext context) {
    final p = row.item.product;
    Widget box(TextEditingController c, String label, bool bad) => SizedBox(
      width: 92,
      child: TextField(
        controller: c,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          prefixText: '₱',
          errorText: bad ? '' : null,
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: row.changed ? AppColors.mustard100 : AppColors.surface,
        border: const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyStrong,
                ),
                Text(
                  AppStrings.perUnit(p.unit.singular),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          box(row.price, AppStrings.pricesPrice, row.priceValue == null),
          const SizedBox(width: AppSpacing.sm),
          box(row.cost, AppStrings.pricesCost, row.costValue == null),
        ],
      ),
    );
  }
}

class _RaiseDialog extends StatefulWidget {
  const _RaiseDialog({required this.count});
  final int count;

  @override
  State<_RaiseDialog> createState() => _RaiseDialogState();
}

class _RaiseDialogState extends State<_RaiseDialog> {
  final _amount = TextEditingController();
  var _by = _RaiseBy.pesos;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppStrings.pricesRaise),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(AppStrings.pricesRaiseHint(widget.count)),
          const SizedBox(height: AppSpacing.md),
          SegmentedButton<_RaiseBy>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _RaiseBy.pesos, label: Text('₱')),
              ButtonSegment(value: _RaiseBy.percent, label: Text('%')),
            ],
            selected: {_by},
            onSelectionChanged: (s) => setState(() => _by = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: AppStrings.pricesRaiseAmount,
              prefixText: _by == _RaiseBy.pesos ? '₱' : null,
              suffixText: _by == _RaiseBy.percent ? '%' : null,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (by: _by, amount: _amount.text)),
          child: Text(AppStrings.pricesApply),
        ),
      ],
    );
  }
}

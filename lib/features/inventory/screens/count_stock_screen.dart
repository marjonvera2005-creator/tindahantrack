import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../models/product_query.dart';
import '../../../providers/session_provider.dart';
import '../../../session/owner_session.dart';

/// Products > Count stock: type what is on the shelf for many products,
/// then save once. Each changed product gets a "Stock count" adjustment.
class CountStockScreen extends StatefulWidget {
  const CountStockScreen({super.key});

  @override
  State<CountStockScreen> createState() => _CountStockScreenState();
}

class _CountStockScreenState extends State<CountStockScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;
  final _search = TextEditingController();
  final Map<String, TextEditingController> _boxes = {};
  List<ProductListItem>? _items;
  String? _category; // null = all
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    for (final c in _boxes.values) {
      c.dispose();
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
    if (mounted) setState(() => _items = items);
  }

  TextEditingController _box(String id) =>
      _boxes.putIfAbsent(id, () {
        final c = TextEditingController();
        c.addListener(() => setState(() {}));
        return c;
      });

  /// Counted value in milli-units, null when empty or not a number.
  int? _counted(ProductListItem i) {
    final text = _boxes[i.product.id]?.text.trim() ?? '';
    if (text.isEmpty) return null;
    return Quantity.parse(text, i.product.unit, allowZero: true).value;
  }

  bool _invalid(ProductListItem i) {
    final text = _boxes[i.product.id]?.text.trim() ?? '';
    return text.isNotEmpty && _counted(i) == null;
  }

  List<ProductListItem> get _changed => [
    for (final i in _items ?? const <ProductListItem>[])
      if (_counted(i) case final c? when c != i.product.stockQtyMilli) i,
  ];

  bool get _hasTyped =>
      _boxes.values.any((c) => c.text.trim().isNotEmpty);

  List<ProductListItem> get _shown {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final i in _items ?? const <ProductListItem>[])
        if ((_category == null ||
                (i.categoryName ?? AppStrings.uncategorized) == _category) &&
            (q.isEmpty || i.product.name.toLowerCase().contains(q)))
          i,
    ];
  }

  Future<void> _save() async {
    final items = _items ?? const <ProductListItem>[];
    if (items.any(_invalid)) {
      _say(AppStrings.countFixNumbers);
      return;
    }
    final changed = _changed;
    if (changed.isEmpty) {
      _say(AppStrings.countNothingChanged);
      return;
    }
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.countConfirmTitle(changed.length),
      message: AppStrings.countConfirmMessage,
      confirmLabel: AppStrings.countSave,
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    final result = await _session.inventory.saveCounts({
      for (final i in changed) i.product.id: _counted(i)!,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    switch (result) {
      case Ok(:final value):
        for (final c in _boxes.values) {
          c.clear();
        }
        _say(AppStrings.countSaved(value));
        await _load();
      case Err(:final detail):
        _say(AppStrings.countFailed(detail));
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _leave() async {
    final leave = await ConfirmSheet.show(
      context,
      title: AppStrings.countDiscardTitle,
      message: AppStrings.countDiscardMessage,
      confirmLabel: AppStrings.discard,
      isDanger: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final shown = _shown;
    final changedCount = _changed.length;
    final categories = <String>{
      for (final i in items ?? const <ProductListItem>[])
        i.categoryName ?? AppStrings.uncategorized,
    }.toList();

    return PopScope(
      canPop: !_hasTyped,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppStrings.countTitle)),
        body: items == null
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.xs,
                      AppSpacing.screen,
                      AppSpacing.xs,
                    ),
                    child: Text(
                      AppStrings.countHint,
                      style: AppTypography.caption,
                    ),
                  ),
                  Expanded(
                    child: shown.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.noMatchingProducts,
                              style: AppTypography.caption,
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.xxxl,
                            ),
                            itemCount: shown.length,
                            itemBuilder: (context, n) {
                              final i = shown[n];
                              final header =
                                  n == 0 ||
                                  shown[n - 1].categoryName != i.categoryName;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (header)
                                    _GroupHeader(
                                      i.categoryName ??
                                          AppStrings.uncategorized,
                                    ),
                                  _CountRow(
                                    item: i,
                                    box: _box(i.product.id),
                                    counted: _counted(i),
                                    invalid: _invalid(i),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                ],
              ),
        bottomNavigationBar: items == null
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
                        ? AppStrings.countSave
                        : AppStrings.countSaveN(changedCount),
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

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.green50,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        title,
        style: AppTypography.label.copyWith(color: AppColors.green700),
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.item,
    required this.box,
    required this.counted,
    required this.invalid,
  });

  final ProductListItem item;
  final TextEditingController box;
  final int? counted;
  final bool invalid;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final diff = counted == null ? null : counted! - p.stockQtyMilli;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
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
                  AppStrings.countNow(Quantity.format(p.stockQtyMilli, p.unit)),
                  style: AppTypography.caption,
                ),
                if (invalid)
                  Text(
                    AppStrings.countBadNumber,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.dangerText,
                    ),
                  )
                else if (diff != null && diff != 0)
                  Text(
                    AppStrings.countDiff(
                      diff > 0 ? '+' : '−',
                      Quantity.format(diff.abs(), p.unit),
                    ),
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w700,
                      color: diff > 0
                          ? AppColors.successText
                          : AppColors.warningText,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          SizedBox(
            width: 96,
            child: TextField(
              controller: box,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(
                decimal: p.unit.allowsDecimal,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: '—',
                isDense: true,
                errorText: invalid ? '' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

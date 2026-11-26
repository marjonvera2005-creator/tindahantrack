import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formats.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/restock_repository.dart';
import '../../products/screens/product_detail_screen.dart';

/// Products > Restock list: what is Low or Out, how much sold lately, and
/// how much to buy. Share sends it as text (Messenger, SMS...).
class RestockScreen extends StatefulWidget {
  const RestockScreen({super.key});

  @override
  State<RestockScreen> createState() => _RestockScreenState();
}

class _RestockScreenState extends State<RestockScreen> {
  List<RestockItem>? _items;
  final Map<String, TextEditingController> _buy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _buy.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final items = await context.read<SessionProvider>().session.restock.load();
    if (!mounted) return;
    for (final i in items) {
      _buy.putIfAbsent(
        i.product.id,
        () => TextEditingController(
          text: i.suggestedMilli == null
              ? ''
              : Quantity.toInputString(i.suggestedMilli!),
        ),
      );
    }
    setState(() => _items = items);
  }

  Future<void> _share() async {
    final items = _items ?? const <RestockItem>[];
    final store = context.read<SessionProvider>().settings?.storeName ?? '';
    final lines = <String>[
      AppStrings.restockShareTitle(
        store,
        AppDateFormats.date.format(DateTime.now()),
      ),
    ];
    String? category;
    for (final i in items) {
      final c = i.categoryName ?? AppStrings.uncategorized;
      if (c != category) {
        lines
          ..add('')
          ..add(c.toUpperCase());
        category = c;
      }
      final text = _buy[i.product.id]?.text.trim() ?? '';
      final qty = Quantity.parse(text, i.product.unit).value;
      lines.add(
        qty == null
            ? '- ${i.product.name}'
            : '- ${i.product.name}: ${Quantity.format(qty, i.product.unit)}',
      );
    }
    await SharePlus.instance.share(ShareParams(text: lines.join('\n')));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.restockTitle)),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? EmptyState(
              icon: Icons.inventory_2_outlined,
              title: AppStrings.restockEmptyTitle,
              message: AppStrings.restockEmptyMessage,
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
              itemCount: items.length + 1,
              itemBuilder: (context, n) {
                if (n == 0) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: Text(
                      AppStrings.restockHint(
                        items.length,
                        RestockRepository.days,
                      ),
                      style: AppTypography.caption,
                    ),
                  );
                }
                final i = items[n - 1];
                final header =
                    n == 1 || items[n - 2].categoryName != i.categoryName;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (header)
                      Container(
                        color: AppColors.green50,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screen,
                          vertical: AppSpacing.sm,
                        ),
                        child: Text(
                          i.categoryName ?? AppStrings.uncategorized,
                          style: AppTypography.label.copyWith(
                            color: AppColors.green700,
                          ),
                        ),
                      ),
                    _RestockRow(item: i, buy: _buy[i.product.id]!),
                  ],
                );
              },
            ),
      bottomNavigationBar: (items == null || items.isEmpty)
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
                  label: AppStrings.restockShare,
                  icon: Icons.share_outlined,
                  onPressed: _share,
                ),
              ),
            ),
    );
  }
}

class _RestockRow extends StatelessWidget {
  const _RestockRow({required this.item, required this.buy});

  final RestockItem item;
  final TextEditingController buy;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    final out = p.stockQtyMilli == 0;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(productId: p.id),
        ),
      ),
      child: Container(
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
                    out
                        ? AppStrings.restockOut
                        : AppStrings.restockLeft(
                            Quantity.format(p.stockQtyMilli, p.unit),
                          ),
                    style: AppTypography.caption.copyWith(
                      color: out ? AppColors.dangerText : AppColors.warningText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    AppStrings.restockSold(
                      Quantity.format(item.soldMilli, p.unit),
                      RestockRepository.days,
                    ),
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: 96,
              child: TextField(
                controller: buy,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: p.unit.allowsDecimal,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  isDense: true,
                  labelText: AppStrings.restockBuy,
                  hintText: '—',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

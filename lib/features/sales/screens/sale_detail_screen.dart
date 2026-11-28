import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/app_lock_provider.dart';
import '../../../providers/staff_mode.dart';
import '../../customers/screens/customers_screen.dart';
import '../widgets/return_items_sheet.dart';
import '../../../models/enums.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formats.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/skeleton_block.dart';
import '../../../models/sale.dart';
import '../../../providers/reloading_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/sales_repository.dart';
import '../../../session/owner_session.dart';
import '../../../core/theme/app_icons.dart';

typedef SaleWithItems = ({Sale? sale, List<SaleItem> items});

class SaleDetailProvider extends ReloadingProvider<SaleWithItems> {
  SaleDetailProvider(this._session, this.saleId)
    : super(_session.changes, {AppTable.sales}) {
    reload();
  }

  final OwnerSession _session;
  final String saleId;

  @override
  Future<SaleWithItems> fetch() async => (
    sale: await _session.sales.find(saleId),
    items: await _session.sales.items(saleId),
  );
}

/// SL03: one sale, receipt style, with "Reverse sale" while completed.
class SaleDetailScreen extends StatelessWidget {
  const SaleDetailScreen({super.key, required this.saleId});

  final String saleId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) =>
          SaleDetailProvider(ctx.read<SessionProvider>().session, saleId),
      child: const _SaleDetailView(),
    );
  }
}

class _SaleDetailView extends StatelessWidget {
  const _SaleDetailView();

  Future<void> _reverse(BuildContext context, Sale sale) async {
    final messenger = ScaffoldMessenger.of(context);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ReverseSheet(
        sale: sale,
        sales: context.read<SessionProvider>().session.sales,
        byStaff: context.read<AppLockProvider>().staff?.name,
      ),
    );
    if (done == true) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppStrings.saleReversed)));
    }
  }

  Future<void> _returnSome(
    BuildContext context,
    Sale sale,
    List<SaleItem> items,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final done = await showReturnItemsSheet(
      context,
      sale: sale,
      items: items,
      sales: context.read<SessionProvider>().session.sales,
      byStaff: context.read<AppLockProvider>().staff?.name,
    );
    if (done == null) return;
    final kept = done.kept;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            kept == null
                ? AppStrings.saleReversed
                : AppStrings.returnSaved(kept.transactionNo),
          ),
        ),
      );
    if (kept != null) {
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SaleDetailScreen(saleId: kept.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SaleDetailProvider>();
    final storeName = context.select<SessionProvider, String>(
      (s) => s.settings?.storeName ?? AppConstants.appName,
    );
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.saleDetailTitle)),
      body: LoadView<SaleWithItems>(
        provider: provider,
        errorMessage: AppStrings.loadSaleFailed,
        skeleton: const Padding(
          padding: EdgeInsets.all(AppSpacing.screen),
          child: SkeletonBlock(height: 320, radius: AppRadius.card),
        ),
        builder: (context, data) {
          final sale = data.sale;
          if (sale == null) {
            return EmptyState(
              icon: AppIcons.receipt,
              title: AppStrings.saleDetailTitle,
              message: AppStrings.saleNotFound,
            );
          }
          return _Receipt(
            sale: sale,
            items: data.items,
            storeName: storeName,
            onReverse: () => _reverse(context, sale),
            onReturnSome: () => _returnSome(context, sale, data.items),
          );
        },
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({
    required this.sale,
    required this.items,
    required this.storeName,
    required this.onReverse,
    required this.onReturnSome,
  });

  final Sale sale;
  final List<SaleItem> items;
  final String storeName;
  final VoidCallback onReverse;
  final VoidCallback onReturnSome;

  @override
  Widget build(BuildContext context) {
    final profit = items.fold(0, (sum, i) => sum + i.profitCentavos);
    final reversedAt = sale.reversedAt;
    final received = sale.amountReceivedCentavos;
    final change = sale.changeCentavos;
    // Staff can't see profit or undo sales; they ask the owner.
    final staff = context.isStaff;

    Widget totalRow(String label, int centavos, {bool strong = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: strong ? AppTypography.heading : AppTypography.body,
                ),
              ),
              MoneyText(
                centavos,
                style: strong ? AppTypography.heading : AppTypography.body,
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        if (sale.isReversed && reversedAt != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: const BoxDecoration(
              color: AppColors.dangerTint,
              borderRadius: AppRadius.cardAll,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(AppIcons.warningCircle, color: AppColors.danger),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    AppStrings.reversedBanner(
                      AppDateFormats.dateTime(reversedAt.toLocal()),
                      sale.reversalReason ?? '',
                    ),
                    style: AppTypography.body.copyWith(
                      color: AppColors.dangerText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(storeName, style: AppTypography.heading),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sale.transactionNo,
                        style: AppTypography.numeric(AppTypography.bodyStrong),
                      ),
                    ),
                    Text(
                      sale.isReversed
                          ? AppStrings.statusReversed
                          : AppStrings.statusCompleted,
                      style: AppTypography.label.copyWith(
                        color: sale.isReversed
                            ? AppColors.dangerText
                            : AppColors.successText,
                      ),
                    ),
                  ],
                ),
                Text(
                  AppDateFormats.dateTime(sale.transactionAt.toLocal()),
                  style: AppTypography.caption,
                ),
                if (sale.staffId case final staffId?)
                  _StaffLine(staffId: staffId),
                const Divider(height: AppSpacing.xxl),
                for (final i in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                i.productNameSnapshot,
                                style: AppTypography.body,
                              ),
                              Text(
                                '${Quantity.format(i.quantityMilli, i.unitSnapshot)}'
                                ' × ${Money.format(i.unitPriceCentavos)}',
                                style: AppTypography.caption,
                              ),
                            ],
                          ),
                        ),
                        MoneyText(i.subtotalCentavos),
                      ],
                    ),
                  ),
                const Divider(height: AppSpacing.xxl),
                totalRow(AppStrings.totalLabel, sale.totalCentavos,
                    strong: true),
                if (sale.customerId != null)
                  _UtangLine(
                    customerId: sale.customerId!,
                    utang: sale.paymentMethod == PaymentMethod.utang,
                  ),
                if (received != null)
                  totalRow(AppStrings.cashReceived, received),
                if (change != null) totalRow(AppStrings.changeLabel, change),
                if (!staff) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    AppStrings.profitEstimate(Money.format(profit)),
                    style: AppTypography.caption,
                  ),
                ],
              ],
            ),
          ),
        ),
        // Staff can take back returned items too; the receipt says who.
        if (!sale.isReversed) ...[
          const SizedBox(height: AppSpacing.xxl),
          // Part of the sale came back (only when there's more than one).
          if (items.length > 1 ||
              items.any((i) => i.quantityMilli > AppConstants.milliPerUnit)) ...[
            AppButton(
              label: AppStrings.returnTitle,
              variant: AppButtonVariant.secondary,
              icon: Icons.assignment_return_outlined,
              onPressed: onReturnSome,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: AppStrings.reverseSale,
            variant: AppButtonVariant.secondary,
            icon: Icons.undo,
            onPressed: onReverse,
          ),
        ],
      ],
    );
  }
}

/// SL04: reason chips, then one transaction returning every item to stock.
class _ReverseSheet extends StatefulWidget {
  const _ReverseSheet({
    required this.sale,
    required this.sales,
    this.byStaff,
  });

  final Sale sale;
  final SalesRepository sales;

  /// Staff may only reverse because the customer returned everything.
  final String? byStaff;

  @override
  State<_ReverseSheet> createState() => _ReverseSheetState();
}

class _ReverseSheetState extends State<_ReverseSheet> {
  late ReverseReason? _reason =
      widget.byStaff == null ? null : ReverseReason.customerReturned;
  final _note = TextEditingController();
  bool _attempted = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String? get _reasonError =>
      _attempted && _reason == null ? AppStrings.chooseReason : null;

  String? get _noteError => _attempted &&
          _reason == ReverseReason.other &&
          _note.text.trim().isEmpty
      ? AppStrings.reverseNoteRequired
      : null;

  Future<void> _confirm() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    final reason = _reason;
    if (reason == null || _noteError != null) return;
    setState(() => _saving = true);
    final result = await widget.sales.reverseSale(
      widget.sale.id,
      reason,
      note: _note.text,
      byStaff: widget.byStaff,
    );
    if (!mounted) return;
    if (result is Ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = AppStrings.reverseFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sale;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.reverseSale, style: AppTypography.title),
            const SizedBox(height: AppSpacing.md),
            Text(
              AppStrings.reverseConfirm(s.transactionNo, s.itemCount),
              style: AppTypography.body,
            ),
            const SizedBox(height: AppSpacing.xxl),
            FieldShell(
              label: AppStrings.reverseReasonLabel,
              isRequired: true,
              errorText: _reasonError,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final r in ReverseReason.values)
                    if (widget.byStaff == null ||
                        r == ReverseReason.customerReturned)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: _reason == r,
                      onSelected: _saving
                          ? null
                          : (_) => setState(() => _reason = r),
                    ),
                ],
              ),
            ),
            if (_reason != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FieldShell(
                label: AppStrings.reverseNoteLabel,
                isRequired: _reason == ReverseReason.other,
                errorText: _noteError,
                child: TextField(
                  controller: _note,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: appInputDecoration(
                    hasError: _noteError != null,
                  ).copyWith(counterText: ''),
                  onChanged: (_) {
                    if (_attempted) setState(() {});
                  },
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: AppTypography.body.copyWith(
                  color: AppColors.dangerText,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            AppButton.danger(
              label: AppStrings.reverseSale,
              isLoading: _saving,
              onPressed: _confirm,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: AppStrings.cancel,
              expand: true,
              large: true,
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Utang: Aling Rosa" on an utang receipt; tap to open the customer.
/// "Sold by: Ana" on sales a staff member recorded.
class _StaffLine extends StatelessWidget {
  const _StaffLine({required this.staffId});
  final String staffId;

  @override
  Widget build(BuildContext context) {
    final staff = context.read<SessionProvider>().session.staff;
    return FutureBuilder(
      future: staff.find(staffId),
      builder: (context, snap) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          children: [
            const Icon(Icons.badge_outlined, size: 16),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                AppStrings.soldBy(snap.data?.name ?? '…'),
                style: AppTypography.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UtangLine extends StatelessWidget {
  const _UtangLine({required this.customerId, this.utang = true});
  final String customerId;

  /// False for a cash sale that names its customer.
  final bool utang;

  @override
  Widget build(BuildContext context) {
    final customers = context.read<SessionProvider>().session.customers;
    return FutureBuilder(
      future: customers.find(customerId),
      builder: (context, snap) {
        final name = snap.data?.customer.name ?? '…';
        return InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CustomerDetailScreen(customerId: customerId),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: 18,
                  color: AppColors.warningText,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    utang
                        ? AppStrings.utangReceiptLine(name)
                        : AppStrings.customerReceiptLine(name),
                    style: AppTypography.bodyStrong.copyWith(
                      color: AppColors.warningText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

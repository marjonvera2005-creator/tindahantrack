import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../providers/staff_mode.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../models/customer.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/customer_repository.dart';
import '../../../session/owner_session.dart';
import '../../sales/screens/sale_detail_screen.dart';

/// Utang / listahan: everyone who buys on credit, who owes most first.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;
  final _search = TextEditingController();
  StreamSubscription<Set<AppTable>>? _changes;
  Timer? _debounce;
  List<CustomerWithBalance>? _items;
  UtangSummary? _summary;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = _session.changes
        .watch({
          AppTable.customers,
          AppTable.customerPayments,
          AppTable.sales,
        })
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _changes?.cancel();
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _session.customers.list(search: _search.text);
    final summary = await _session.customers.summary();
    if (mounted) {
      setState(() {
        _items = items;
        _summary = summary;
      });
    }
  }

  Future<void> _add() async {
    final c = await showCustomerForm(context, customers: _session.customers);
    if (c != null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CustomerDetailScreen(customerId: c.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.utangTitle)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: Text(AppStrings.addCustomer),
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (summary != null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: _UtangSummaryCard(summary: summary),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: AppStrings.customerSearchHint,
                    ),
                    onChanged: (_) {
                      _debounce?.cancel();
                      _debounce = Timer(
                        const Duration(milliseconds: 200),
                        _load,
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (items.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: AppSpacing.xxl),
                    child: EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: AppStrings.noCustomersTitle,
                      message: AppStrings.noCustomersYet,
                    ),
                  )
                else
                  for (final c in items)
                    _CustomerRow(
                      item: c,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CustomerDetailScreen(customerId: c.customer.id),
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}

class _UtangSummaryCard extends StatelessWidget {
  const _UtangSummaryCard({required this.summary});
  final UtangSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.utangTotalLabel,
              style: AppTypography.label.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            MoneyText(summary.totalCentavos, style: AppTypography.display),
            Text(
              AppStrings.utangSummaryLine(
                summary.customersOwing,
                Money.format(summary.collectedTodayCentavos),
              ),
              style: AppTypography.caption,
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerRow extends StatelessWidget {
  const _CustomerRow({required this.item, required this.onTap});
  final CustomerWithBalance item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = item.customer;
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screen,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppColors.green50,
                child: Text(
                  c.name.characters.first.toUpperCase(),
                  style: AppTypography.bodyStrong.copyWith(
                    color: AppColors.green700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    if (c.phone != null)
                      Text(c.phone!, style: AppTypography.caption),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    item.balanceCentavos == 0
                        ? Text(AppStrings.utangPaidUp,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.successText,
                              fontWeight: FontWeight.w600,
                            ))
                        : MoneyText(
                            item.balanceCentavos,
                            textAlign: TextAlign.end,
                            color: item.overLimit
                                ? AppColors.dangerText
                                : AppColors.warningText,
                          ),
                    if (item.overLimit)
                      Text(
                        AppStrings.utangOverLimitShort,
                        style: AppTypography.caption.copyWith(
                          color: AppColors.dangerText,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One customer: balance, payment, reminder, history.
class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final String customerId;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

enum _Menu { edit, remove }

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;
  StreamSubscription<Set<AppTable>>? _changes;
  CustomerWithBalance? _item;
  List<UtangEntry>? _history;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = _session.changes
        .watch({
          AppTable.customers,
          AppTable.customerPayments,
          AppTable.sales,
        })
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final item = await _session.customers.find(widget.customerId);
    final history = await _session.customers.history(widget.customerId);
    if (!mounted) return;
    setState(() {
      _item = item;
      _history = history;
      _missing = item == null;
    });
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pay() async {
    final item = _item;
    if (item == null) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PaymentSheet(
        item: item,
        customers: _session.customers,
      ),
    );
    if (saved == true) _say(AppStrings.paymentSaved);
  }

  Future<void> _remind() async {
    final item = _item;
    if (item == null) return;
    final store = context.read<SessionProvider>().settings?.storeName ?? '';
    await SharePlus.instance.share(
      ShareParams(
        text: AppStrings.utangReminder(
          item.customer.name,
          store,
          Money.format(item.balanceCentavos),
        ),
      ),
    );
  }

  Future<void> _menu(_Menu m) async {
    final item = _item;
    if (item == null) return;
    switch (m) {
      case _Menu.edit:
        await showCustomerForm(
          context,
          customers: _session.customers,
          existing: item.customer,
        );
      case _Menu.remove:
        if (item.balanceCentavos != 0) {
          _say(AppStrings.customerStillOwes);
          return;
        }
        final ok = await ConfirmSheet.show(
          context,
          title: AppStrings.removeCustomerTitle,
          message: AppStrings.removeCustomerMessage(item.customer.name),
          confirmLabel: AppStrings.removeCustomer,
          isDanger: true,
        );
        if (!ok || !mounted) return;
        final r = await _session.customers.remove(item.customer.id);
        if (!mounted) return;
        if (r.isOk) {
          Navigator.of(context).pop();
        } else {
          _say(AppStrings.saveFailed);
        }
    }
  }

  Future<void> _voidPayment(CustomerPayment p) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.voidPaymentTitle,
      message: AppStrings.voidPaymentMessage(Money.format(p.amountCentavos)),
      confirmLabel: AppStrings.voidPayment,
      isDanger: true,
    );
    if (!ok || !mounted) return;
    final r = await _session.customers.voidPayment(p.id);
    if (mounted) _say(r.isOk ? AppStrings.paymentVoided : AppStrings.saveFailed);
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final history = _history;
    // Staff add customers and take payments; editing, removing and voiding
    // a payment are for the owner.
    final staff = context.isStaff;
    return Scaffold(
      appBar: AppBar(
        title: Text(item?.customer.name ?? AppStrings.utangTitle),
        actions: [
          if (item != null && item.customer.deletedAt == null && !staff)
            PopupMenuButton<_Menu>(
              onSelected: _menu,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _Menu.edit,
                  child: Text(AppStrings.editCustomer),
                ),
                PopupMenuItem(
                  value: _Menu.remove,
                  child: Text(AppStrings.removeCustomer),
                ),
              ],
            ),
        ],
      ),
      body: _missing
          ? EmptyState(
              icon: Icons.person_off_outlined,
              title: AppStrings.customerNotFound,
              message: '',
            )
          : item == null || history == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.screen),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.utangBalanceLabel,
                            style: AppTypography.label.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          MoneyText(
                            item.balanceCentavos,
                            style: AppTypography.display,
                            color: item.overLimit
                                ? AppColors.dangerText
                                : null,
                          ),
                          if (item.customer.creditLimitCentavos != null)
                            Text(
                              AppStrings.utangLimitLine(
                                Money.format(
                                  item.customer.creditLimitCentavos!,
                                ),
                              ),
                              style: AppTypography.caption.copyWith(
                                color: item.overLimit
                                    ? AppColors.dangerText
                                    : null,
                              ),
                            ),
                          if (item.customer.phone != null ||
                              item.customer.note != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.sm,
                              ),
                              child: Text(
                                [
                                  ?item.customer.phone,
                                  ?item.customer.note,
                                ].join(' · '),
                                style: AppTypography.caption,
                              ),
                            ),
                          const SizedBox(height: AppSpacing.lg),
                          AppButton.primary(
                            label: AppStrings.recordPayment,
                            icon: Icons.payments_outlined,
                            onPressed: item.balanceCentavos > 0 ? _pay : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppButton.secondary(
                            label: AppStrings.sendReminder,
                            icon: Icons.share_outlined,
                            onPressed: item.balanceCentavos > 0
                                ? _remind
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.sm,
                    AppSpacing.screen,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    AppStrings.utangHistory,
                    style: AppTypography.heading,
                  ),
                ),
                if (history.isEmpty)
                  Padding(
                    padding: AppSpacing.screenPadding,
                    child: Text(
                      AppStrings.utangNoHistory,
                      style: AppTypography.caption,
                    ),
                  )
                else
                  Card(
                    margin: AppSpacing.screenPadding,
                    child: Column(
                      children: [
                        for (final e in history)
                          _HistoryRow(
                            entry: e,
                            onTap: e.isSale
                                ? () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          SaleDetailScreen(saleId: e.saleId!),
                                    ),
                                  )
                                : e.cancelled || staff
                                ? null
                                : () => _voidPayment(e.payment!),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry, required this.onTap});
  final UtangEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final color = e.cancelled || e.paidCash
        ? AppColors.textSecondary
        : e.isSale
        ? AppColors.warningText
        : AppColors.successText;
    final title = e.isSale
        ? (e.paidCash
              ? AppStrings.cashSaleLine(e.transactionNo!)
              : AppStrings.utangSaleLine(e.transactionNo!))
        : AppStrings.utangPaymentLine;
    return ListTile(
      onTap: onTap,
      leading: Icon(
        e.isSale ? Icons.shopping_basket_outlined : Icons.payments_outlined,
        color: color,
      ),
      title: Text(
        title,
        style: AppTypography.body.copyWith(
          decoration: e.cancelled ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        [
          AppDates.relative(e.at, DateTime.now()),
          if (e.paidCash) AppStrings.paidCashTag,
          if (e.cancelled)
            e.isSale ? AppStrings.reversedTag : AppStrings.voidedTag,
          if (!e.isSale && e.payment?.note != null) e.payment!.note!,
        ].join(' · '),
        style: AppTypography.caption,
      ),
      trailing: SizedBox(
        width: 110,
        child: Text(
          e.paidCash
              ? Money.format(e.amountCentavos)
              : '${e.isSale ? '+' : '−'}${Money.format(e.amountCentavos)}',
          textAlign: TextAlign.end,
          style: AppTypography.numeric(AppTypography.bodyStrong).copyWith(
            color: color,
            decoration: e.cancelled ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.item, required this.customers});
  final CustomerWithBalance item;
  final CustomerRepository customers;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final r = Money.parse(_amount.text, allowZero: false);
    if (!r.isOk) {
      setState(() => _error = AppStrings.moneyError(r.error!));
      return;
    }
    if (r.value! > widget.item.balanceCentavos) {
      setState(
        () => _error = AppStrings.paymentTooMuch(
          Money.format(widget.item.balanceCentavos),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.customers.recordPayment(
      widget.item.customer.id,
      r.value!,
      note: _note.text,
    );
    if (!mounted) return;
    if (saved.isOk) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = AppStrings.saveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = widget.item.balanceCentavos;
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
            Text(
              AppStrings.paymentFrom(widget.item.customer.name),
              style: AppTypography.heading,
            ),
            Text(
              AppStrings.utangBalanceNow(Money.format(balance)),
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.lg),
            MoneyInput(
              label: AppStrings.paymentAmount,
              controller: _amount,
              isRequired: true,
              autofocus: true,
              errorText: _error,
              onChanged: (_) => setState(() => _error = null),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(
                  () => _amount.text = Money.toInputString(balance),
                ),
                child: Text(AppStrings.payAll(Money.format(balance))),
              ),
            ),
            TextField(
              controller: _note,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: AppStrings.noteOptional,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton.primary(
              label: AppStrings.recordPayment,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Add or edit a customer. Returns the saved customer, or null.
Future<Customer?> showCustomerForm(
  BuildContext context, {
  required CustomerRepository customers,
  Customer? existing,
}) => showModalBottomSheet<Customer>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _CustomerForm(customers: customers, existing: existing),
);

class _CustomerForm extends StatefulWidget {
  const _CustomerForm({required this.customers, this.existing});
  final CustomerRepository customers;
  final Customer? existing;

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _phone = TextEditingController(
    text: widget.existing?.phone ?? '',
  );
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late final _limit = TextEditingController(
    text: widget.existing?.creditLimitCentavos == null
        ? ''
        : Money.toInputString(widget.existing!.creditLimitCentavos!),
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _note, _limit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    int? limit;
    if (_limit.text.trim().isNotEmpty) {
      final r = Money.parse(_limit.text, allowZero: false);
      if (!r.isOk) {
        setState(() => _error = AppStrings.moneyError(r.error!));
        return;
      }
      limit = r.value;
    }
    setState(() => _saving = true);
    final existing = widget.existing;
    final r = existing == null
        ? await widget.customers.create(
            name: _name.text,
            phone: _phone.text,
            note: _note.text,
            creditLimitCentavos: limit,
          )
        : await widget.customers.update(
            existing.id,
            name: _name.text,
            phone: _phone.text,
            note: _note.text,
            creditLimitCentavos: limit,
          );
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err(:final failure, :final detail):
        setState(() {
          _saving = false;
          _error = switch ((failure, detail)) {
            (AppFailure.duplicateName, _) => AppStrings.customerNameTaken,
            (_, CustomerRule.name) => AppStrings.customerNameRequired,
            (_, CustomerRule.phone) => AppStrings.customerPhoneTooLong,
            _ => AppStrings.saveFailed,
          };
        });
    }
  }

  @override
  Widget build(BuildContext context) {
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
            Text(
              widget.existing == null
                  ? AppStrings.addCustomer
                  : AppStrings.editCustomer,
              style: AppTypography.heading,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _name,
              autofocus: widget.existing == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: AppStrings.customerName,
              ),
            ),
            TextField(
              controller: _phone,
              maxLength: 20,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: AppStrings.customerPhone,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            MoneyInput(
              label: AppStrings.creditLimit,
              controller: _limit,
              helperText: AppStrings.creditLimitHelper,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _note,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: AppStrings.noteOptional,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  _error!,
                  style: AppTypography.body.copyWith(
                    color: AppColors.dangerText,
                  ),
                ),
              ),
            AppButton.primary(
              label: AppStrings.saveCustomer,
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

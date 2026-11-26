import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/money_text.dart';
import '../../../models/customer.dart';
import '../../../repositories/customer_repository.dart';

/// Choose who the utang is for, or add a new customer by name.
Future<CustomerWithBalance?> showCustomerPicker(
  BuildContext context, {
  required CustomerRepository customers,
}) => showModalBottomSheet<CustomerWithBalance>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _CustomerPicker(customers: customers),
);

class _CustomerPicker extends StatefulWidget {
  const _CustomerPicker({required this.customers});
  final CustomerRepository customers;

  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<CustomerWithBalance>? _items;
  bool _adding = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await widget.customers.list(search: _search.text);
    if (mounted) setState(() => _items = items);
  }

  Future<void> _addNew() async {
    final name = _search.text.trim();
    if (name.isEmpty) {
      setState(() => _error = AppStrings.customerNameFirst);
      return;
    }
    setState(() => _adding = true);
    final r = await widget.customers.create(name: name);
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        Navigator.of(context).pop(CustomerWithBalance(value, 0));
      case Err(:final failure):
        setState(() {
          _adding = false;
          _error = failure == AppFailure.duplicateName
              ? AppStrings.customerNameTaken
              : AppStrings.saveFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final typed = _search.text.trim();
    final exact = items?.any(
          (c) => c.customer.name.toLowerCase() == typed.toLowerCase(),
        ) ??
        false;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                0,
                AppSpacing.xxl,
                AppSpacing.md,
              ),
              child: Text(
                AppStrings.utangForWho,
                style: AppTypography.heading,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                controller: _search,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: AppStrings.customerSearchHint,
                  errorText: _error,
                ),
                onChanged: (_) {
                  setState(() => _error = null);
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 200), _load);
                },
              ),
            ),
            if (typed.isNotEmpty && !exact)
              ListTile(
                leading: const Icon(Icons.person_add_alt_1_outlined),
                title: Text(AppStrings.addCustomerNamed(typed)),
                enabled: !_adding,
                onTap: _addNew,
              ),
            const Divider(height: 1),
            Expanded(
              child: items == null
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        child: Text(
                          AppStrings.noCustomersYet,
                          textAlign: TextAlign.center,
                          style: AppTypography.caption,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final c = items[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.green50,
                            child: Text(
                              c.customer.name.characters.first.toUpperCase(),
                              style: AppTypography.bodyStrong.copyWith(
                                color: AppColors.green700,
                              ),
                            ),
                          ),
                          title: Text(c.customer.name),
                          subtitle: c.customer.phone == null
                              ? null
                              : Text(c.customer.phone!),
                          trailing: c.balanceCentavos == 0
                              ? null
                              : SizedBox(
                                  width: 110,
                                  child: MoneyText(
                                    c.balanceCentavos,
                                    textAlign: TextAlign.end,
                                    color: c.overLimit
                                        ? AppColors.dangerText
                                        : AppColors.warningText,
                                  ),
                                ),
                          onTap: () => Navigator.of(context).pop(c),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app_services.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/quantity.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/field_shell.dart';
import '../../scanner/barcode_scanner_screen.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/quantity_input.dart';
import '../../../models/category.dart';
import '../../../models/enums.dart';
import '../../../models/product.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/product_repository.dart';
import '../../../services/product_image_store.dart';
import '../../../session/owner_session.dart';
import '../product_form_logic.dart';
import '../widgets/category_name_dialog.dart';
import '../widgets/product_photo.dart';
import 'product_detail_screen.dart';

/// Add product, or edit one when [productId] is given (P03).
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.productId});

  final String? productId;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  static const String _newCategory = '__new__';

  late final OwnerSession _session;
  late final ProductImageStore _images;

  final _name = TextEditingController();
  final _selling = TextEditingController();
  final _purchase = TextEditingController();
  final _opening = TextEditingController();
  final _min = TextEditingController();
  final _barcode = TextEditingController();
  String? _barcodeError;
  final _packName = TextEditingController();
  final _packSize = TextEditingController();
  final _packPrice = TextEditingController();
  bool _hasPack = false;

  bool get _creating => widget.productId == null;

  bool _loading = true;
  bool _missing = false;
  Product? _original;
  List<CategoryWithCount> _categories = const [];

  ProductUnit? _unit = ProductUnit.piece;
  String? _categoryId;
  String? _imagePath;
  final Set<String> _pickedThisVisit = {};

  bool _attempted = false;
  bool _saving = false;
  bool _dirty = false;
  String? _nameWarning;
  String? _saveError;
  Timer? _nameCheck;

  @override
  void initState() {
    super.initState();
    _session = context.read<SessionProvider>().session;
    _images = context.read<AppServices>().imageStore;
    _load();
  }

  Future<void> _load() async {
    final categories = await _session.categories.list();
    Product? product;
    if (!_creating) {
      product = (await _session.products.find(widget.productId!))?.product;
      if (product != null) {
        _name.text = product.name;
        _unit = product.unit;
        _categoryId = product.categoryId;
        _imagePath = product.imagePath;
        _barcode.text = product.barcode ?? '';
        _hasPack = product.hasPack;
        _packName.text = product.packName ?? '';
        _packSize.text = product.packSizeMilli == null
            ? ''
            : Quantity.toInputString(product.packSizeMilli!);
        _packPrice.text = product.packPriceCentavos == null
            ? ''
            : Money.toInputString(product.packPriceCentavos!);
        _selling.text = Money.toInputString(product.sellingPriceCentavos);
        _purchase.text = product.purchasePriceCentavos == 0
            ? ''
            : Money.toInputString(product.purchasePriceCentavos);
        _min.text = product.minStockMilli == 0
            ? ''
            : Quantity.toInputString(product.minStockMilli);
      }
    }
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _original = product;
      _missing = !_creating && product == null;
      // A deleted category is no longer selectable.
      if (_categoryId != null &&
          !categories.any((c) => c.category.id == _categoryId)) {
        _categoryId = null;
      }
      _loading = false;
    });
  }

  @override
  void dispose() {
    _nameCheck?.cancel();
    for (final c in [
      _name,
      _selling,
      _purchase,
      _opening,
      _min,
      _barcode,
      _packName,
      _packSize,
      _packPrice,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ProductFormCheck get _check => checkProductForm(
    ProductFormInput(
      name: _name.text,
      unit: _unit,
      sellingPrice: _selling.text,
      purchasePrice: _purchase.text,
      openingStock: _opening.text,
      minStock: _min.text,
      categoryId: _categoryId,
      imagePath: _imagePath,
      barcode: _barcode.text,
      hasPack: _hasPack,
      packName: _packName.text,
      packSize: _packSize.text,
      packPrice: _packPrice.text,
    ),
    creating: _creating,
  );

  void _changed() {
    setState(() {
      _dirty = true;
      _saveError = null;
    });
  }

  void _nameChanged(String text) {
    _changed();
    _nameCheck?.cancel();
    _nameCheck = Timer(const Duration(milliseconds: 400), () async {
      final inUse =
          text.trim().isNotEmpty &&
          await _session.products.nameInUse(text, excludeId: widget.productId);
      if (mounted) {
        setState(
          () => _nameWarning = inUse ? AppStrings.productNameInUse : null,
        );
      }
    });
  }

  Future<void> _pickPhoto(bool fromCamera) async {
    try {
      final path = await _images.pick(fromCamera: fromCamera);
      if (path == null || !mounted) return;
      final previous = _imagePath;
      // Drop a photo picked earlier in this visit; it was never saved.
      if (previous != null && _pickedThisVisit.contains(previous)) {
        await _images.delete(previous);
      }
      _pickedThisVisit.add(path);
      setState(() => _imagePath = path);
      _changed();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppStrings.photoFailed)));
      }
    }
  }

  Future<void> _removePhoto() async {
    final current = _imagePath;
    if (current != null && _pickedThisVisit.contains(current)) {
      await _images.delete(current);
    }
    setState(() => _imagePath = null);
    _changed();
  }

  Future<void> _chooseCategory(String? value) async {
    if (value != _newCategory) {
      setState(() => _categoryId = value);
      _changed();
      return;
    }
    final created = await showCategoryNameDialog(
      context,
      repository: _session.categories,
    );
    final categories = await _session.categories.list();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      if (created != null) _categoryId = created.id;
    });
    _changed();
  }

  Future<void> _scanBarcode() async {
    final code = await scanOneBarcode(context);
    if (code == null || !mounted) return;
    _barcode.text = code;
    // Tell right away if another product already has it.
    final other = await _session.products.findByBarcode(code);
    if (!mounted) return;
    setState(() {
      _barcodeError = other != null && other.id != widget.productId
          ? AppStrings.barcodeUsedBy(other.name)
          : null;
    });
    _changed();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _attempted = true;
      _saveError = null;
    });
    final check = _check;
    final draft = check.draft;
    if (!check.isValid || draft == null) return;

    setState(() => _saving = true);
    final result = _creating
        ? await _session.products.create(draft)
        : await _session.products.update(widget.productId!, draft);
    if (!mounted) return;

    switch (result) {
      case Ok(:final value):
        // The old photo is no longer used once the new one is saved.
        final oldPhoto = _original?.imagePath;
        if (oldPhoto != null && oldPhoto != value.imagePath) {
          await _images.delete(oldPhoto);
        }
        _pickedThisVisit.remove(value.imagePath);
        for (final unused in _pickedThisVisit) {
          await _images.delete(unused);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppStrings.productSaved)));
        final nav = Navigator.of(context);
        if (_creating) {
          nav.pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => ProductDetailScreen(productId: value.id),
            ),
          );
        } else {
          nav.pop();
        }
      case Err(:final failure, :final detail):
        setState(() {
          _saving = false;
          _saveError = switch ((failure, detail)) {
            (AppFailure.invalidInput, ProductRule.unitHasFraction) =>
              AppStrings.unitHasFraction,
            (AppFailure.invalidInput, ProductRule.category) =>
              AppStrings.categoryGone,
            (AppFailure.invalidInput, ProductRule.barcodeInUse) =>
              AppStrings.barcodeInUse,
            (AppFailure.invalidInput, ProductRule.barcode) =>
              AppStrings.barcodeInvalid,
            (AppFailure.invalidInput, ProductRule.pack) =>
              AppStrings.packInvalid,
            (AppFailure.invalidInput, ProductRule.packPrice) =>
              AppStrings.packInvalid,
            (AppFailure.notFound, _) => AppStrings.productNotFound,
            _ => AppStrings.saveFailed,
          };
        });
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await ConfirmSheet.show(
      context,
      title: AppStrings.discardTitle,
      message: AppStrings.discardMessage,
      confirmLabel: AppStrings.discard,
      cancelLabel: AppStrings.keepEditing,
      isDanger: true,
    );
    if (discard) {
      for (final unused in _pickedThisVisit) {
        await _images.delete(unused);
      }
    }
    return discard;
  }

  @override
  Widget build(BuildContext context) {
    final title = _creating
        ? AppStrings.addProductTitle
        : AppStrings.editProduct;

    if (_loading || _missing) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: _missing
            ? EmptyState(
                icon: Icons.inventory_2_outlined,
                title: AppStrings.productNotFound,
                message: '',
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }

    final check = _check;
    String? err(ProductField f) => _attempted ? check.errors[f] : null;
    final unit = _unit ?? ProductUnit.piece;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmDiscard()) {
          _dirty = false;
          if (mounted) nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                  label: AppStrings.saveProduct,
                  isLoading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            _PhotoField(
              path: _imagePath,
              onCamera: () => _pickPhoto(true),
              onGallery: () => _pickPhoto(false),
              onRemove: _imagePath == null ? null : _removePhoto,
            ),
            const SizedBox(height: AppSpacing.xl),
            FieldShell(
              label: AppStrings.productNameLabel,
              isRequired: true,
              errorText: err(ProductField.name),
              helperText: _nameWarning,
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 80,
                decoration: appInputDecoration(
                  hasError: err(ProductField.name) != null,
                  hintText: AppStrings.productNameHint,
                ).copyWith(counterText: ''),
                onChanged: _nameChanged,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FieldShell(
              label: AppStrings.categoryLabel,
              child: DropdownButtonFormField<String?>(
                key: ValueKey('category-$_categoryId-${_categories.length}'),
                initialValue: _categoryId,
                isExpanded: true,
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(AppStrings.noCategory),
                  ),
                  for (final c in _categories)
                    DropdownMenuItem<String?>(
                      value: c.category.id,
                      child: Text(
                        c.category.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  DropdownMenuItem<String?>(
                    value: _newCategory,
                    child: Text('+ ${AppStrings.newCategoryOption}'),
                  ),
                ],
                onChanged: _chooseCategory,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FieldShell(
              label: AppStrings.unitLabel,
              isRequired: true,
              errorText: err(ProductField.unit),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final u in ProductUnit.values)
                    ChoiceChip(
                      label: Text(u.plural),
                      selected: _unit == u,
                      onSelected: (_) {
                        setState(() => _unit = u);
                        _changed();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            MoneyInput(
              label: AppStrings.sellingPriceRequiredLabel,
              isRequired: true,
              controller: _selling,
              errorText: err(ProductField.sellingPrice),
              helperText:
                  check.lossWarning ?? AppStrings.priceFor(unit.singular),
              onChanged: (_) => _changed(),
            ),
            const SizedBox(height: AppSpacing.xl),
            MoneyInput(
              label: AppStrings.purchaseCostLabel,
              controller: _purchase,
              errorText: err(ProductField.purchasePrice),
              helperText: AppStrings.purchaseCostHelper,
              onChanged: (_) => _changed(),
            ),
            if (_creating) ...[
              const SizedBox(height: AppSpacing.xl),
              QuantityInput(
                label: AppStrings.startingStockLabel,
                controller: _opening,
                unit: unit,
                isRequired: false,
                errorText: err(ProductField.openingStock),
                helperText: AppStrings.startingStockHelper,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _changed(),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            QuantityInput(
              label: AppStrings.alertAtLabel,
              controller: _min,
              unit: unit,
              isRequired: false,
              errorText: err(ProductField.minStock),
              helperText: AppStrings.alertAtHelper,
              onChanged: (_) => _changed(),
            ),
            const SizedBox(height: AppSpacing.xl),
            FieldShell(
              label: AppStrings.barcodeLabel,
              helperText: AppStrings.barcodeHelper,
              errorText: err(ProductField.barcode) ?? _barcodeError,
              child: TextField(
                controller: _barcode,
                maxLength: 64,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.done,
                decoration: appInputDecoration(
                  hasError:
                      (err(ProductField.barcode) ?? _barcodeError) != null,
                  hintText: AppStrings.barcodeHint,
                ).copyWith(
                  counterText: '',
                  suffixIcon: IconButton(
                    tooltip: AppStrings.scanBarcode,
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: _saving ? null : _scanBarcode,
                  ),
                ),
                onChanged: (_) {
                  _barcodeError = null;
                  _changed();
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            // Tingi: bought by the box/pack, sold by the piece.
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    title: Text(AppStrings.packSwitch),
                    subtitle: Text(AppStrings.packSwitchHelper(unit.plural)),
                    value: _hasPack,
                    onChanged: _saving
                        ? null
                        : (v) {
                            setState(() => _hasPack = v);
                            _changed();
                          },
                  ),
                  if (_hasPack)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FieldShell(
                            label: AppStrings.packNameLabel,
                            isRequired: true,
                            helperText: AppStrings.packNameHelper,
                            errorText: err(ProductField.packName),
                            child: TextField(
                              controller: _packName,
                              maxLength: 20,
                              textInputAction: TextInputAction.next,
                              decoration: appInputDecoration(
                                hasError: err(ProductField.packName) != null,
                                hintText: AppStrings.packNameHint,
                              ).copyWith(counterText: ''),
                              onChanged: (_) => _changed(),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          QuantityInput(
                            label: AppStrings.packSizeLabel(
                              _packName.text.trim().isEmpty
                                  ? AppStrings.packWord
                                  : _packName.text.trim(),
                              unit.plural,
                            ),
                            controller: _packSize,
                            unit: unit,
                            isRequired: true,
                            errorText: err(ProductField.packSize),
                            onChanged: (_) => _changed(),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          MoneyInput(
                            label: AppStrings.packPriceLabel,
                            controller: _packPrice,
                            errorText: err(ProductField.packPrice),
                            helperText: AppStrings.packPriceHelper,
                            onChanged: (_) => _changed(),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

class _PhotoField extends StatelessWidget {
  const _PhotoField({
    required this.path,
    required this.onCamera,
    required this.onGallery,
    required this.onRemove,
  });

  final String? path;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return FieldShell(
      label: AppStrings.photoLabel,
      child: Row(
        children: [
          ProductPhoto(path: path, size: 88),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AppButton.text(
                  label: AppStrings.takePhoto,
                  icon: Icons.photo_camera_outlined,
                  onPressed: onCamera,
                ),
                AppButton.text(
                  label: AppStrings.choosePhoto,
                  icon: Icons.photo_library_outlined,
                  onPressed: onGallery,
                ),
                if (onRemove != null)
                  AppButton.text(
                    label: AppStrings.removePhoto,
                    icon: Icons.delete_outline,
                    onPressed: onRemove,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

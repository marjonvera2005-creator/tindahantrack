import '../../core/constants/app_constants.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/money.dart';
import '../../core/utils/quantity.dart';
import '../../models/enums.dart';
import '../../repositories/product_repository.dart';
import '../../repositories/repository_support.dart';

/// What the owner typed on the Add/Edit product screen.
class ProductFormInput {
  const ProductFormInput({
    required this.name,
    required this.unit,
    required this.sellingPrice,
    this.purchasePrice = '',
    this.openingStock = '',
    this.minStock = '',
    this.categoryId,
    this.imagePath,
    this.barcode = '',
    this.hasPack = false,
    this.packName = '',
    this.packSize = '',
    this.packPrice = '',
  });

  final String name;
  final ProductUnit? unit;
  final String sellingPrice;
  final String purchasePrice;
  final String openingStock;
  final String minStock;
  final String? categoryId;
  final String? imagePath;
  final String barcode;

  /// Tingi: "This product comes in packs" is on.
  final bool hasPack;
  final String packName;
  final String packSize;
  final String packPrice;
}

/// Field names for error messages.
enum ProductField {
  name,
  unit,
  sellingPrice,
  purchasePrice,
  openingStock,
  minStock,
  barcode,
  packName,
  packSize,
  packPrice,
}

/// Result of checking the form: a draft to save, or messages per field.
class ProductFormCheck {
  const ProductFormCheck({
    this.draft,
    this.errors = const {},
    this.lossWarning,
  });

  final ProductDraft? draft;
  final Map<ProductField, String> errors;

  /// Shown (not blocking) when the selling price is below the cost.
  final String? lossWarning;

  bool get isValid => draft != null && errors.isEmpty;
}

/// Turns typed text into a [ProductDraft] without any floating point.
/// Empty purchase price, opening stock and minimum stock mean 0.
ProductFormCheck checkProductForm(
  ProductFormInput input, {
  required bool creating,
}) {
  final errors = <ProductField, String>{};

  final name = cleanName(input.name);
  if (name.isEmpty) {
    errors[ProductField.name] = AppStrings.productNameRequired;
  } else if (name.length > AppConstants.productNameMax) {
    errors[ProductField.name] = AppStrings.productNameTooLong;
  }

  final unit = input.unit;
  if (unit == null) errors[ProductField.unit] = AppStrings.unitRequired;

  final selling = Money.parse(
    input.sellingPrice,
    allowZero: false,
    max: AppConstants.maxPriceCentavos,
  );
  if (!selling.isOk) {
    errors[ProductField.sellingPrice] = AppStrings.moneyError(selling.error!);
  }

  var purchase = 0;
  if (input.purchasePrice.trim().isNotEmpty) {
    final r = Money.parse(
      input.purchasePrice,
      max: AppConstants.maxPriceCentavos,
    );
    if (r.isOk) {
      purchase = r.value!;
    } else {
      errors[ProductField.purchasePrice] = AppStrings.moneyError(r.error!);
    }
  }

  int qty(String text, ProductField field) {
    if (text.trim().isEmpty || unit == null) return 0;
    final r = Quantity.parse(text, unit, allowZero: true);
    if (r.isOk) return r.value!;
    errors[field] = AppStrings.quantityError(r.error!, unit);
    return 0;
  }

  final opening = creating
      ? qty(input.openingStock, ProductField.openingStock)
      : 0;
  final min = qty(input.minStock, ProductField.minStock);

  final barcode = ProductRepository.cleanBarcode(input.barcode);
  if (barcode != null && !ProductRepository.isValidBarcode(barcode)) {
    errors[ProductField.barcode] = AppStrings.barcodeInvalid;
  }

  String? packName;
  int? packSize;
  int? packPrice;
  if (input.hasPack && unit != null) {
    packName = cleanName(input.packName);
    if (packName.isEmpty) {
      errors[ProductField.packName] = AppStrings.packNameRequired;
    } else if (packName.length > 20) {
      errors[ProductField.packName] = AppStrings.packNameTooLong;
    }
    final size = Quantity.parse(input.packSize, unit);
    if (!size.isOk) {
      errors[ProductField.packSize] = AppStrings.quantityError(
        size.error!,
        unit,
      );
    } else if (size.value! <= AppConstants.milliPerUnit) {
      errors[ProductField.packSize] = AppStrings.packSizeTooSmall(
        unit.singular,
      );
    } else {
      packSize = size.value!;
    }
    if (input.packPrice.trim().isNotEmpty) {
      final r = Money.parse(
        input.packPrice,
        allowZero: false,
        max: AppConstants.maxPriceCentavos,
      );
      if (!r.isOk) {
        errors[ProductField.packPrice] = AppStrings.moneyError(r.error!);
      } else if (packSize != null && (r.value! * 1000) % packSize != 0) {
        errors[ProductField.packPrice] = AppStrings.packPriceUneven(
          Quantity.format(packSize, unit),
        );
      } else {
        packPrice = r.value!;
      }
    }
  }

  if (errors.isNotEmpty || unit == null) {
    return ProductFormCheck(errors: errors);
  }

  final sellingValue = selling.value!;
  final loss = purchase > sellingValue
      ? AppStrings.lossWarning(Money.format(purchase - sellingValue))
      : null;

  return ProductFormCheck(
    draft: ProductDraft(
      name: name,
      categoryId: input.categoryId,
      unit: unit,
      purchasePriceCentavos: purchase,
      sellingPriceCentavos: sellingValue,
      openingStockMilli: opening,
      minStockMilli: min,
      imagePath: input.imagePath,
      barcode: barcode,
      packName: packName,
      packSizeMilli: packSize,
      packPriceCentavos: packPrice,
    ),
    lossWarning: loss,
  );
}

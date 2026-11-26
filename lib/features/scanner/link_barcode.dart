import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/utils/result.dart';
import '../../models/product.dart';
import '../../repositories/product_repository.dart';
import '../inventory/widgets/product_picker_sheet.dart';
import 'barcode_scanner_screen.dart';

/// What happened when an unknown barcode was offered to the owner.
sealed class LinkOutcome {
  const LinkOutcome();
}

class Linked extends LinkOutcome {
  const Linked(this.product);
  final Product product;
}

class LinkCancelled extends LinkOutcome {
  const LinkCancelled();
}

class LinkRefused extends LinkOutcome {
  const LinkRefused(this.message);
  final String message;
}

/// A scanned barcode no product has: asks "Which product is this?" and
/// saves the barcode on the chosen product.
Future<LinkOutcome> linkUnknownBarcode(
  BuildContext context, {
  required ProductRepository products,
  required String code,
}) async {
  final picked = await showProductPicker(
    context,
    products: products,
    title: AppStrings.linkWhichProduct(code),
  );
  if (picked == null) return const LinkCancelled();
  final r = await products.setBarcode(picked.id, code);
  return switch (r) {
    Ok(:final value) => Linked(value),
    Err(detail: ProductRule.barcodeInUse) => LinkRefused(
      AppStrings.barcodeInUse,
    ),
    Err(detail: ProductRule.barcode) => LinkRefused(AppStrings.barcodeInvalid),
    Err() => LinkRefused(AppStrings.saveFailed),
  };
}

/// Products > Link barcodes: scan package after package; each unknown
/// code is linked to a product the owner picks. Works offline.
Future<void> openLinkBarcodes(
  BuildContext context, {
  required ProductRepository products,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => BarcodeScannerScreen(
      title: AppStrings.linkBarcodesTitle,
      onScan: (code) async {
        final known = await products.findByBarcode(code);
        if (known != null) {
          return ScanFeedback.ok(AppStrings.linkAlready(known.name));
        }
        if (!context.mounted) return const ScanFeedback.problem('');
        final outcome = await linkUnknownBarcode(
          context,
          products: products,
          code: code,
        );
        return switch (outcome) {
          Linked(:final product) => ScanFeedback.ok(
            AppStrings.linkDone(product.name),
          ),
          LinkCancelled() => ScanFeedback.problem(AppStrings.linkSkipped(code)),
          LinkRefused(:final message) => ScanFeedback.problem(message),
        };
      },
    ),
  ),
);

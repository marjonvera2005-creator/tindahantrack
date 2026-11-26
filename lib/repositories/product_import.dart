import '../core/utils/money.dart';
import '../core/utils/quantity.dart';
import '../core/utils/result.dart';
import '../models/category.dart';
import '../models/enums.dart';
import '../models/product.dart';
import '../models/product_query.dart';
import 'category_repository.dart';
import 'product_repository.dart';

/// One product line from an import file.
class ImportRow {
  const ImportRow({
    required this.line,
    required this.name,
    required this.unit,
    required this.sellingPriceCentavos,
    this.category,
    this.purchasePriceCentavos = 0,
    this.stockMilli = 0,
    this.minStockMilli = 0,
    this.barcode,
  });

  /// Line number in the file (1 = header), for messages.
  final int line;
  final String name;
  final String? category;
  final ProductUnit unit;
  final int sellingPriceCentavos;
  final int purchasePriceCentavos;
  final int stockMilli;
  final int minStockMilli;
  final String? barcode;
}

/// A line that could not be read, and why (plain words for the owner).
class ImportProblem {
  const ImportProblem(this.line, this.message);
  final int line;
  final String message;

  @override
  String toString() => 'Line $line: $message';
}

class ImportPreview {
  const ImportPreview(this.rows, this.problems);
  final List<ImportRow> rows;
  final List<ImportProblem> problems;

  Set<String> get categories => {
    for (final r in rows)
      if (r.category != null) r.category!,
  };
}

class ImportResult {
  const ImportResult({
    required this.added,
    required this.categorized,
    required this.skipped,
    required this.problems,
  });

  final int added;

  /// Products already in the store that only got their category set.
  final int categorized;

  /// Names already in the store (left as they are).
  final List<String> skipped;
  final List<ImportProblem> problems;
}

/// Adds many products at once from a CSV file (Excel/Google Sheets
/// "Save as CSV"). Columns, by header name, in any order:
///
///   name, category, unit, price, cost, stock, alert, barcode
///
/// Only name, unit and price are required. Units: pcs, packs, bottles,
/// boxes, sachets, kg, g. Money in pesos ("18" or "18.50").
class ProductImport {
  ProductImport({required this.products, required this.categories});

  final ProductRepository products;
  final CategoryRepository categories;

  static const _units = <String, ProductUnit>{
    'pc': ProductUnit.piece,
    'pcs': ProductUnit.piece,
    'piece': ProductUnit.piece,
    'pieces': ProductUnit.piece,
    'pack': ProductUnit.pack,
    'packs': ProductUnit.pack,
    'bottle': ProductUnit.bottle,
    'bottles': ProductUnit.bottle,
    'box': ProductUnit.box,
    'boxes': ProductUnit.box,
    'sachet': ProductUnit.sachet,
    'sachets': ProductUnit.sachet,
    'kg': ProductUnit.kilogram,
    'kilo': ProductUnit.kilogram,
    'g': ProductUnit.gram,
    'grams': ProductUnit.gram,
  };

  /// Reads the file text. Never throws; bad lines become problems.
  static ImportPreview parse(String text) {
    final lines = _csvLines(text.replaceFirst('﻿', ''));
    final rows = <ImportRow>[];
    final problems = <ImportProblem>[];
    if (lines.isEmpty) {
      return const ImportPreview([], [ImportProblem(1, 'The file is empty.')]);
    }
    final header = [for (final h in lines.first) h.trim().toLowerCase()];
    int col(String n) => header.indexOf(n);
    final iName = col('name'), iUnit = col('unit'), iPrice = col('price');
    if (iName < 0 || iUnit < 0 || iPrice < 0) {
      return const ImportPreview([], [
        ImportProblem(1, 'The first line must name the columns: '
            'name, category, unit, price, cost, stock, alert, barcode.'),
      ]);
    }
    final iCat = col('category'), iCost = col('cost'), iStock = col('stock');
    final iAlert = col('alert'), iCode = col('barcode');

    for (var n = 1; n < lines.length; n++) {
      final cells = lines[n];
      final lineNo = n + 1;
      String cell(int i) => i >= 0 && i < cells.length ? cells[i].trim() : '';
      if (cells.every((c) => c.trim().isEmpty)) continue;

      final name = cell(iName);
      if (name.isEmpty) {
        problems.add(ImportProblem(lineNo, 'No product name.'));
        continue;
      }
      final unit = _units[cell(iUnit).toLowerCase()];
      if (unit == null) {
        problems.add(ImportProblem(lineNo, '$name: unknown unit "${cell(iUnit)}".'));
        continue;
      }
      final price = _money(cell(iPrice));
      if (price == null || price <= 0) {
        problems.add(ImportProblem(lineNo, '$name: price is missing or not a number.'));
        continue;
      }
      final cost = cell(iCost).isEmpty ? 0 : _money(cell(iCost));
      final stock = _qty(cell(iStock), unit);
      final alert = _qty(cell(iAlert), unit);
      if (cost == null || stock == null || alert == null) {
        problems.add(ImportProblem(lineNo, '$name: cost, stock or alert is not a number.'));
        continue;
      }
      final category = cell(iCat);
      final code = cell(iCode);
      rows.add(ImportRow(
        line: lineNo,
        name: name,
        category: category.isEmpty ? null : category,
        unit: unit,
        sellingPriceCentavos: price,
        purchasePriceCentavos: cost,
        stockMilli: stock,
        minStockMilli: alert,
        barcode: code.isEmpty ? null : code,
      ));
    }
    return ImportPreview(rows, problems);
  }

  static int? _money(String s) => Money.parse(s).value;

  static int? _qty(String s, ProductUnit unit) =>
      s.isEmpty ? 0 : Quantity.parse(s, unit, allowZero: true).value;

  /// Splits CSV text into cells, honoring "quoted, cells" and "" escapes.
  static List<List<String>> _csvLines(String text) {
    final out = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (quoted) {
        if (c == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else {
          cell.write(c);
        }
      } else if (c == '"') {
        quoted = true;
      } else if (c == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (c == '\n' || c == '\r') {
        if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(cell.toString());
        cell.clear();
        out.add(row);
        row = <String>[];
      } else {
        cell.write(c);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString());
      out.add(row);
    }
    return out;
  }

  /// Adds the rows. Categories are created when missing. A product whose
  /// name is already in the store is not added again; if it has no
  /// category yet, it gets the one from the file.
  Future<ImportResult> run(
    List<ImportRow> rows, {
    void Function(int done)? onProgress,
  }) async {
    final cats = <String, String>{
      for (final c in await categories.list())
        c.category.name.toLowerCase(): c.category.id,
    };
    final existing = <String, Product>{
      for (final status in ProductStatus.values)
        for (final i in await products.list(ProductQuery(status: status)))
          i.product.name.toLowerCase(): i.product,
    };

    var added = 0, categorized = 0, done = 0;
    final skipped = <String>[];
    final problems = <ImportProblem>[];

    Future<String?> categoryId(String? name) async {
      if (name == null) return null;
      final key = name.toLowerCase();
      final known = cats[key];
      if (known != null) return known;
      final r = await categories.create(name);
      if (r is Ok<Category>) return cats[key] = r.value.id;
      return null;
    }

    for (final row in rows) {
      final catId = await categoryId(row.category);
      final already = existing[row.name.toLowerCase()];
      if (already != null) {
        if (already.categoryId == null && catId != null) {
          final r = await products.update(
            already.id,
            ProductDraft.keep(already, categoryId: catId),
          );
          if (r.isOk) categorized++;
        } else {
          skipped.add(already.name);
        }
      } else {
        final r = await products.create(ProductDraft(
          name: row.name,
          categoryId: catId,
          unit: row.unit,
          sellingPriceCentavos: row.sellingPriceCentavos,
          purchasePriceCentavos: row.purchasePriceCentavos,
          openingStockMilli: row.stockMilli,
          minStockMilli: row.minStockMilli,
          barcode: row.barcode,
        ));
        switch (r) {
          case Ok(:final value):
            added++;
            existing[value.name.toLowerCase()] = value;
          case Err(:final detail):
            problems.add(ImportProblem(
              row.line,
              '${row.name}: ${_why(detail)}',
            ));
        }
      }
      onProgress?.call(++done);
    }
    return ImportResult(
      added: added,
      categorized: categorized,
      skipped: skipped,
      problems: problems,
    );
  }

  static String _why(String? detail) => switch (detail) {
    ProductRule.barcodeInUse => 'barcode already used by another product',
    ProductRule.barcode => 'barcode is not valid',
    ProductRule.name => 'name is too long',
    _ => 'could not be saved',
  };
}

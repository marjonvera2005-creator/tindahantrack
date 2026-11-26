/// Version 3 (tingi): a product can also be bought or sold by the pack.
///
/// [pack_size_milli] is how many of the product's unit are in one pack
/// (Marlboro: 20 sticks). The pack price is optional; when set, the price
/// of one piece is pack price / size, exact to the centavo.
const List<String> migrationV3 = [
  'ALTER TABLE products ADD COLUMN pack_name TEXT '
      'CHECK (pack_name IS NULL OR length(pack_name) BETWEEN 1 AND 20)',
  'ALTER TABLE products ADD COLUMN pack_size_milli INTEGER '
      'CHECK (pack_size_milli IS NULL OR pack_size_milli > 1000)',
  'ALTER TABLE products ADD COLUMN pack_price_centavos INTEGER '
      'CHECK (pack_price_centavos IS NULL OR pack_price_centavos > 0)',
];

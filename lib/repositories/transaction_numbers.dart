import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// Receipt numbers people read: `YYMMDD-K7-001`.
///
/// `K7` is this phone's code, so two phones on one account never make the
/// same number (the server requires numbers to be unique per owner). Older
/// receipts have no code (`YYMMDD-001`) and keep it.
abstract final class TransactionNumbers {
  // No 0/O or 1/I, so a code is easy to read aloud.
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Two letters from the phone's id. Different phones almost always get
  /// different codes; when they don't, a refused number is renumbered.
  static String deviceCode(String deviceId) {
    var h = 0x811c9dc5;
    for (final b in utf8.encode(deviceId)) {
      h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF;
    }
    return '${_alphabet[h % 32]}${_alphabet[(h ~/ 32) % 32]}';
  }

  /// Next free number for the local day of [at] on this phone.
  static Future<String> next(
    DatabaseExecutor db, {
    required String ownerId,
    required DateTime at,
    String? deviceCode,
  }) async {
    final d = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final day = '${two(d.year % 100)}${two(d.month)}${two(d.day)}';
    final base = deviceCode == null ? day : '$day-$deviceCode';
    // GLOB keeps "YYMMDD-001" and "YYMMDD-K7-001" apart.
    final rows = await db.rawQuery(
      '''
      SELECT transaction_no FROM sales
      WHERE owner_id = ? AND transaction_no GLOB ?
      ORDER BY length(transaction_no) DESC, transaction_no DESC
      LIMIT 1
      ''',
      [ownerId, '$base-[0-9][0-9][0-9]*'],
    );
    var next = 1;
    if (rows.isNotEmpty) {
      final last = rows.first['transaction_no']! as String;
      next = (int.tryParse(last.substring(base.length + 1)) ?? 0) + 1;
    }
    return '$base-${next.toString().padLeft(3, '0')}';
  }

  /// True when the server refused a sale because its number is taken.
  static bool isNumberTaken(String serverMessage) =>
      serverMessage.contains('transaction_no');
}

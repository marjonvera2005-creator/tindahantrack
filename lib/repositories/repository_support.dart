import 'package:sqflite/sqflite.dart';

import '../core/utils/result.dart';

/// Runs a database action and turns database errors into [Err] values, so
/// screens always get a [Result] and never an exception.
Future<Result<T>> guardDb<T>(Future<Result<T>> Function() action) async {
  try {
    return await action();
  } on DatabaseException catch (e) {
    if (e.isUniqueConstraintError()) {
      return Err(AppFailure.duplicateName, e.toString());
    }
    return Err(AppFailure.database, e.toString());
  }
}

/// Trims and collapses inner whitespace: "  Bigas   at  Asukal " -> "Bigas at Asukal".
String cleanName(String input) =>
    input.trim().replaceAll(RegExp(r'\s+'), ' ');

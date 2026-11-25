import 'dart:async';

import '../database/app_database.dart';

/// Tells screens which tables changed after a save, so they reload.
///
/// Example: recording a sale on the Sales tab emits {sales, sale_items,
/// products, stock_movements}; the Dashboard listens for products and sales
/// and refreshes its numbers.
class LocalChangeBus {
  final _controller = StreamController<Set<AppTable>>.broadcast();

  Stream<Set<AppTable>> get changes => _controller.stream;

  /// Only changes that touch at least one of [tables].
  Stream<Set<AppTable>> watch(Set<AppTable> tables) =>
      changes.where((changed) => changed.any(tables.contains));

  void emit(Set<AppTable> tables) {
    if (tables.isNotEmpty && !_controller.isClosed) _controller.add(tables);
  }

  Future<void> close() => _controller.close();
}

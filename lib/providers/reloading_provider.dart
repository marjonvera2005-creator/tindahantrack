import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/database/app_database.dart';
import '../core/events/local_change_bus.dart';

enum LoadStatus { loading, ready, error }

/// Base for screen providers that load data from the phone database and
/// reload automatically when any table in [watched] changes.
abstract class ReloadingProvider<T> extends ChangeNotifier {
  ReloadingProvider(LocalChangeBus changes, Set<AppTable> watched) {
    _sub = changes.watch(watched).listen((_) => reload());
  }

  StreamSubscription<Set<AppTable>>? _sub;
  LoadStatus _status = LoadStatus.loading;
  T? _data;
  Object? _error;
  int _request = 0;
  bool _disposed = false;

  LoadStatus get status => _status;
  T? get data => _data;
  String? get errorDetail => _error?.toString();

  /// The actual query.
  @protected
  Future<T> fetch();

  /// Loads again. Keeps showing old data while refreshing; only the first
  /// load (or a failed one) shows the loading state.
  Future<void> reload() async {
    final request = ++_request;
    if (_data == null) {
      _status = LoadStatus.loading;
      _notify();
    }
    try {
      final result = await fetch();
      if (request != _request || _disposed) return;
      _data = result;
      _error = null;
      _status = LoadStatus.ready;
    } catch (e) {
      if (request != _request || _disposed) return;
      _error = e;
      _status = LoadStatus.error;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}

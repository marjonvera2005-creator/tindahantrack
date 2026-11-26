import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Is the internet actually working? (docs section 10.1)
///
/// Wi-Fi or mobile data being on is not enough (load ran out, captive
/// portal), so every change is confirmed with a small request to Supabase.
abstract class ConnectivityService {
  /// True only after a successful probe.
  ValueListenable<bool> get online;

  /// Probes again now (used by "Sync now").
  Future<bool> check();

  Future<void> dispose();
}

/// Never changes. Used in tests and when cloud settings are missing.
class FixedConnectivity implements ConnectivityService {
  FixedConnectivity({bool online = false})
    : _online = ValueNotifier<bool>(online);

  final ValueNotifier<bool> _online;

  @override
  ValueListenable<bool> get online => _online;

  /// Tests flip this to simulate the signal coming and going.
  set isOnline(bool value) => _online.value = value;

  @override
  Future<bool> check() async => _online.value;

  @override
  Future<void> dispose() async {}
}

/// connectivity_plus + a probe of `{supabaseUrl}/auth/v1/health`.
class ProbingConnectivity implements ConnectivityService {
  ProbingConnectivity({
    required this.supabaseUrl,
    required this.publishableKey,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  final String supabaseUrl;
  final String publishableKey;
  final Connectivity _connectivity;

  final ValueNotifier<bool> _online = ValueNotifier<bool>(false);
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _settle;

  static const Duration _settleDelay = Duration(seconds: 3);
  static const Duration _timeout = Duration(seconds: 5);

  @override
  ValueListenable<bool> get online => _online;

  void start() {
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      _settle?.cancel();
      if (results.every((r) => r == ConnectivityResult.none)) {
        _online.value = false;
        return;
      }
      // Networks need a moment after switching before they carry traffic.
      _settle = Timer(_settleDelay, check);
    });
    check();
  }

  @override
  Future<bool> check() async {
    final ok = await _probe();
    _online.value = ok;
    return ok;
  }

  Future<bool> _probe() async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client
          .getUrl(Uri.parse('$supabaseUrl/auth/v1/health'))
          .timeout(_timeout);
      request.headers.set('apikey', publishableKey);
      final response = await request.close().timeout(_timeout);
      await response.drain<void>();
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> dispose() async {
    _settle?.cancel();
    await _sub?.cancel();
  }
}

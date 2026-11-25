import 'package:flutter/widgets.dart';

import '../services/pin_service.dart';

/// Decides when the PIN screen covers the app.
///
/// Locks on app start (if a PIN is set) and when the app returns after being
/// in the background for [lockAfter] or longer.
class AppLockProvider extends ChangeNotifier with WidgetsBindingObserver {
  AppLockProvider(
    this._pins, {
    this.lockAfter = const Duration(minutes: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final PinService _pins;
  final Duration lockAfter;
  final DateTime Function() _now;

  bool _ready = false;
  bool _hasPin = false;
  int _pinLength = 4;
  bool _offerDone = false;
  bool _locked = false;
  DateTime? _backgroundedAt;
  bool _observing = false;

  bool get ready => _ready;
  bool get hasPin => _hasPin;
  int get pinLength => _pinLength;
  bool get offerDone => _offerDone;
  bool get locked => _locked;

  PinService get pinService => _pins;

  /// Loads PIN state. The app starts locked when a PIN exists.
  Future<void> init() async {
    await _load();
    _locked = _hasPin;
    _ready = true;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    notifyListeners();
  }

  /// Reloads after sign-in or sign-out without locking.
  Future<void> reload() async {
    await _load();
    _locked = false;
    notifyListeners();
  }

  Future<void> setPin(String pin) async {
    await _pins.setPin(pin);
    _hasPin = true;
    _pinLength = pin.length;
    _offerDone = true;
    notifyListeners();
  }

  Future<void> removePin() async {
    await _pins.removePin();
    _hasPin = false;
    _locked = false;
    notifyListeners();
  }

  Future<void> skipOffer() async {
    await _pins.markOfferDone();
    _offerDone = true;
    notifyListeners();
  }

  void unlock() {
    _locked = false;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _backgroundedAt ??= _now();
      case AppLifecycleState.resumed:
        final since = _backgroundedAt;
        _backgroundedAt = null;
        if (_hasPin && since != null && _now().difference(since) >= lockAfter) {
          _locked = true;
          notifyListeners();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _load() async {
    _hasPin = await _pins.hasPin();
    _pinLength = await _pins.pinLength() ?? 4;
    _offerDone = await _pins.isOfferDone();
  }

  @override
  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

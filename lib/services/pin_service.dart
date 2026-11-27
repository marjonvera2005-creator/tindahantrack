import 'dart:isolate';

import '../core/storage/key_value_store.dart';
import '../core/utils/pin_hash.dart';

sealed class PinCheckResult {
  const PinCheckResult();
}

class PinCorrect extends PinCheckResult {
  const PinCorrect();
}

/// Not the owner's PIN, but the extra check passed (a staff PIN).
class PinOtherAccepted extends PinCheckResult {
  const PinOtherAccepted();
}

class PinWrong extends PinCheckResult {
  const PinWrong(this.triesLeftBeforeWait);

  /// Wrong tries left before the 30 second wait.
  final int triesLeftBeforeWait;
}

class PinLockedOut extends PinCheckResult {
  const PinLockedOut(this.remaining);
  final Duration remaining;
}

/// Optional app PIN: 4 or 6 digits, stored only as a salted hash in
/// Android's encrypted storage. Never synced, never in backups.
///
/// After every 5 wrong tries in a row the PIN pad is blocked for 30 seconds.
class PinService {
  PinService(
    this._store, {
    DateTime Function()? now,
    this.iterations = PinHash.defaultIterations,
    this.runHashInIsolate = true,
  }) : _now = now ?? DateTime.now;

  final KeyValueStore _store;
  final DateTime Function() _now;
  final int iterations;

  /// Hashing takes a moment; off the UI thread in the app, inline in tests.
  final bool runHashInIsolate;

  static const int maxTriesBeforeWait = 5;
  static const Duration waitAfterTooManyTries = Duration(seconds: 30);
  static final RegExp _pinPattern = RegExp(r'^(\d{4}|\d{6})$');

  static const _kHash = 'pin_hash';
  static const _kLength = 'pin_length';
  static const _kFailed = 'pin_failed_attempts';
  static const _kLockedUntil = 'pin_locked_until';
  static const _kOfferDone = 'pin_offer_done';

  static bool isValidPin(String pin) => _pinPattern.hasMatch(pin);

  Future<bool> hasPin() async => (await _store.read(_kHash)) != null;

  /// Number of digits in the saved PIN, or null when no PIN is set.
  Future<int?> pinLength() async =>
      int.tryParse(await _store.read(_kLength) ?? '');

  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('PIN must be 4 or 6 digits.');
    }
    final n = iterations;
    final encoded = runHashInIsolate
        ? await Isolate.run(() => PinHash.create(pin, iterations: n))
        : PinHash.create(pin, iterations: n);
    await _store.write(_kHash, encoded);
    await _store.write(_kLength, '${pin.length}');
    await _resetFailures();
    await markOfferDone();
  }

  Future<void> removePin() async {
    await _store.delete(_kHash);
    await _store.delete(_kLength);
    await _resetFailures();
  }

  /// Checks [pin]. When it is not the owner's, [orAccept] (staff PINs) gets
  /// a chance before it counts as a wrong try.
  Future<PinCheckResult> verify(
    String pin, {
    Future<bool> Function(String pin)? orAccept,
  }) async {
    final remaining = await lockoutRemaining();
    if (remaining != null) return PinLockedOut(remaining);

    final encoded = await _store.read(_kHash);
    if (encoded == null) return const PinCorrect();

    if (await _matches(pin, encoded)) {
      await _resetFailures();
      return const PinCorrect();
    }
    if (orAccept != null && await orAccept(pin)) {
      await _resetFailures();
      return const PinOtherAccepted();
    }

    final failed = int.parse(await _store.read(_kFailed) ?? '0') + 1;
    await _store.write(_kFailed, '$failed');
    if (failed % maxTriesBeforeWait == 0) {
      final until = _now().add(waitAfterTooManyTries);
      await _store.write(_kLockedUntil, until.toIso8601String());
      return const PinLockedOut(waitAfterTooManyTries);
    }
    return PinWrong(maxTriesBeforeWait - failed % maxTriesBeforeWait);
  }

  /// True when [pin] is the owner's PIN. Not a login try: nothing is
  /// counted (used to stop a staff PIN being the same as the owner's).
  Future<bool> isOwnerPin(String pin) async {
    final encoded = await _store.read(_kHash);
    return encoded != null && await _matches(pin, encoded);
  }

  Future<bool> _matches(String pin, String encoded) => runHashInIsolate
      ? _verifyInBackground(pin, encoded)
      : Future.value(PinHash.verify(pin, encoded));

  /// Time left in the wait after too many wrong tries, or null.
  Future<Duration?> lockoutRemaining() async {
    final raw = await _store.read(_kLockedUntil);
    if (raw == null) return null;
    final until = DateTime.tryParse(raw);
    if (until == null) return null;
    final left = until.difference(_now());
    return left > Duration.zero ? left : null;
  }

  /// Whether the "Lock the app with a PIN?" question was already answered.
  Future<bool> isOfferDone() async => (await _store.read(_kOfferDone)) == '1';

  Future<void> markOfferDone() => _store.write(_kOfferDone, '1');

  /// Used on sign-out so the next owner is asked again.
  Future<void> resetOffer() => _store.delete(_kOfferDone);

  Future<void> _resetFailures() async {
    await _store.delete(_kFailed);
    await _store.delete(_kLockedUntil);
  }
}

/// Top-level so the isolate gets only the PIN and the hash.
Future<bool> _verifyInBackground(String pin, String encoded) =>
    Isolate.run(() => PinHash.verify(pin, encoded));

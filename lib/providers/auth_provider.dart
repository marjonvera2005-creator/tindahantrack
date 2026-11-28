import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';
import '../services/device_owner_store.dart';
import '../services/pin_service.dart';

enum AuthStatus { loading, signedOut, signedIn }

/// Who owns this phone's data, and whether a cloud session exists.
///
/// "Signed in" comes from [DeviceOwnerStore], so the app opens normally
/// offline even after the Supabase token has expired. [hasCloudSession]
/// only matters for syncing (Phase 9).
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required AuthService authService,
    required DeviceOwnerStore ownerStore,
    required PinService pinService,
  })  : _auth = authService,
        _owners = ownerStore,
        _pins = pinService;

  final AuthService _auth;
  final DeviceOwnerStore _owners;
  final PinService _pins;

  AuthStatus _status = AuthStatus.loading;
  DeviceOwner? _owner;
  bool _hasCloudSession = false;
  StreamSubscription<bool>? _sessionSub;
  StreamSubscription<DeviceOwner>? _recoverySub;
  DeviceOwner? _recovery;

  /// Set when the email's reset link opened the app: the app asks for a
  /// new password before anything else.
  DeviceOwner? get recovery => _recovery;

  AuthStatus get status => _status;
  DeviceOwner? get owner => _owner;
  bool get hasCloudSession => _hasCloudSession;

  Future<void> init() async {
    _owner = await _owners.read();
    _hasCloudSession = _auth.hasCloudSession;
    _status = _owner == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    _sessionSub = _auth.cloudSessionChanges.listen(
      (active) {
        // A lost cloud session never signs the owner out of the phone.
        if (active != _hasCloudSession) {
          _hasCloudSession = active;
          notifyListeners();
        }
      },
      onError: (Object _) {
        // Refresh failures while offline arrive here; sync retries later.
      },
    );
    _recoverySub = _auth.passwordRecoveries.listen(
      (owner) {
        _recovery = owner;
        notifyListeners();
      },
      onError: (Object _) {
        // A broken or old link: nothing to do, the user can ask again.
      },
    );
    notifyListeners();
  }

  /// After the reset link: saves [newPassword] and signs in.
  Future<AuthFailure?> finishRecovery(String newPassword) async {
    final owner = _recovery;
    if (owner == null) return AuthFailure.unknown;
    final failure = await _auth.changePassword(newPassword);
    if (failure != null) return failure;
    _recovery = null;
    await _complete(Future.value(AuthSuccess(owner)));
    return null;
  }

  /// "Cancel" on the new-password screen.
  void cancelRecovery() {
    _recovery = null;
    notifyListeners();
  }

  Future<AuthOutcome> signIn(String email, String password) =>
      _complete(_auth.signIn(email, password));

  Future<AuthOutcome> createAccount(String email, String password) =>
      _complete(_auth.createAccount(email, password));

  /// Re-checks the owner's password (used by "Forgot PIN?"). Needs internet.
  Future<AuthOutcome> confirmPassword(String password) async {
    final current = _owner;
    if (current == null) return const AuthFailed(AuthFailure.unknown);
    final outcome = await _auth.signIn(current.email, password);
    if (outcome is AuthSuccess && outcome.owner.userId != current.userId) {
      return const AuthFailed(AuthFailure.invalidCredentials);
    }
    if (outcome is AuthSuccess) {
      _hasCloudSession = true;
      notifyListeners();
    }
    return outcome;
  }

  /// Forgot password, step 1: email a 6-digit code. Null when sent.
  Future<AuthFailure?> sendResetCode(String email) =>
      _auth.sendResetCode(email);

  /// Forgot password, step 2: the code and a new password. Signs in.
  Future<AuthOutcome> resetWithCode(
    String email,
    String code,
    String newPassword,
  ) =>
      _complete(_auth.resetWithCode(email, code, newPassword));

  /// Settings → Change password. Checks the current password first, so a
  /// phone left open can't be used to take over the account.
  Future<AuthFailure?> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final check = await confirmPassword(currentPassword);
    if (check is AuthFailed) return check.failure;
    if (check is! AuthSuccess) return AuthFailure.unknown;
    return _auth.changePassword(newPassword);
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _owners.clear();
    await _pins.removePin();
    await _pins.resetOffer();
    _owner = null;
    _hasCloudSession = false;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<AuthOutcome> _complete(Future<AuthOutcome> pending) async {
    final outcome = await pending;
    if (outcome is AuthSuccess) {
      await _owners.save(outcome.owner);
      _owner = outcome.owner;
      _hasCloudSession = true;
      _status = AuthStatus.signedIn;
      notifyListeners();
    }
    return outcome;
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _recoverySub?.cancel();
    super.dispose();
  }
}

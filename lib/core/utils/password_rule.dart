/// What is wrong with a new owner password, if anything.
enum PasswordProblem { empty, tooShort, noSymbol }

/// Rule for the owner's account password (Phase 20), used when a password is
/// created, changed or reset. Signing in with an older password that breaks
/// the rule still works.
///
/// At least 8 characters and at least one symbol (@ # ! $ …), so it can
/// never be mistaken for a 4 or 6 digit staff PIN.
abstract final class PasswordRule {
  static const int minLength = 8;
  static final RegExp _symbol = RegExp(r'[^A-Za-z0-9\s]');

  static PasswordProblem? check(String password) {
    if (password.isEmpty) return PasswordProblem.empty;
    if (password.length < minLength) return PasswordProblem.tooShort;
    if (!_symbol.hasMatch(password)) return PasswordProblem.noSymbol;
    return null;
  }
}

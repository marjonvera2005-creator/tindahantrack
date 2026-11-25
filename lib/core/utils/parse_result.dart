/// Why a typed number was rejected. Screens turn these into messages
/// with `AppStrings.inputError`.
enum InputError {
  empty,
  invalid,
  tooManyDecimals,
  wholeNumberOnly,
  notPositive,
  tooLarge,
}

/// Result of parsing user input: either a [value] or an [error].
class ParseResult<T> {
  const ParseResult.ok(T this.value) : error = null;
  const ParseResult.fail(InputError this.error) : value = null;

  final T? value;
  final InputError? error;

  bool get isOk => error == null;
}

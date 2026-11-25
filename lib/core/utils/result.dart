/// Why a save or load failed, in terms a screen can explain.
enum AppFailure {
  /// Input broke a rule (empty name, too long, negative amount...).
  invalidInput,

  /// Another active record already uses this name.
  duplicateName,

  /// The record no longer exists or was removed.
  notFound,

  /// Not enough stock for the requested quantity.
  insufficientStock,

  /// Unexpected database problem. Data already saved is untouched.
  database,
}

/// Outcome of a repository call: [Ok] with a value or [Err] with a reason.
sealed class Result<T> {
  const Result();

  bool get isOk => this is Ok<T>;

  T? get valueOrNull => switch (this) {
        Ok(:final value) => value,
        Err() => null,
      };
}

class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

class Err<T> extends Result<T> {
  const Err(this.failure, [this.detail]);
  final AppFailure failure;

  /// Technical detail for "Show details"; never shown as the main message.
  final String? detail;
}

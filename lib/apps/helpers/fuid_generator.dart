// The numbers Finaxt gives its accounts: the workspace's own prefix,
// random digits, and a last digit worked out from the rest, so a number
// typed with one digit wrong is caught before anything is looked up.
// Ported from the desktop (lib/apps/helpers/fuid_generator.dart): the
// two must make numbers the same way.
import 'dart:math';

class FinaxtAccountNumberGenerator {
  FinaxtAccountNumberGenerator({
    this.institutionPrefix = '402',
    this.totalLength = 16,
    Random? random,
  }) : _random = random ?? Random.secure() {
    if (institutionPrefix.length >= totalLength) {
      throw ArgumentError('institutionPrefix must be shorter than totalLength');
    }
  }

  /// What every number of this workspace starts with.
  final String institutionPrefix;

  /// How many digits a number has, the prefix and the check digit
  /// counted in.
  final int totalLength;

  final Random _random;

  /// One number. Nothing says it is not taken: see [generateUnique].
  String generate() {
    final digits = institutionPrefix.split('').map(int.parse).toList();
    while (digits.length < totalLength - 1) {
      digits.add(_random.nextInt(10));
    }
    digits.add(_luhnCheckDigit(digits));
    return digits.join();
  }

  /// A number that [exists] says is not taken yet. Throws a [StateError]
  /// when none is found in [maxAttempts] tries.
  Future<String> generateUnique({
    required Future<bool> Function(String candidate) exists,
    int maxAttempts = 20,
  }) async {
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      final candidate = generate();
      if (!await exists(candidate)) return candidate;
    }
    throw StateError(
      'Could not generate a unique account number after $maxAttempts '
      'attempts.',
    );
  }

  int _luhnCheckDigit(List<int> digitsWithoutCheck) {
    int sum = 0;
    final reversed = digitsWithoutCheck.reversed.toList();
    for (int i = 0; i < reversed.length; i++) {
      int d = reversed[i];
      if (i % 2 == 0) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
    }
    return (10 - (sum % 10)) % 10;
  }

  /// Whether [accountNumber] is one of this workspace's: its prefix, its
  /// length, and a last digit that checks.
  bool isValid(String accountNumber) {
    final digits = accountNumber.replaceAll(RegExp(r'\s+'), '');
    if (!digits.startsWith(institutionPrefix)) return false;
    if (digits.length != totalLength) return false;
    return _isValidLuhn(digits);
  }

  static bool _isValidLuhn(String number) {
    final digits = number.split('').map(int.tryParse).toList();
    if (digits.any((d) => d == null)) return false;

    int sum = 0;
    bool doubleDigit = false;
    for (int i = digits.length - 1; i >= 0; i--) {
      int d = digits[i]!;
      if (doubleDigit) {
        d *= 2;
        if (d > 9) d -= 9;
      }
      sum += d;
      doubleDigit = !doubleDigit;
    }
    return sum % 10 == 0;
  }
}

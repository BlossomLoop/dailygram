import 'package:dailygram/features/habits/domain/habit.dart';

int? parseRecordValue(
  String value,
  RecordType type, {
  bool fixedBooleanValue = false,
}) {
  if (fixedBooleanValue && type == RecordType.boolean) {
    return booleanCompletionValueMilli;
  }
  final normalized = value.trim();
  final multiplier = type == RecordType.duration ? 60000 : 1000;
  final match = _decimalPattern.firstMatch(normalized);
  if (match == null) return null;
  final integerPart = match.group(2) ?? '0';
  final fractionalPart = match.group(3) ?? match.group(4) ?? '';
  if (integerPart.length + fractionalPart.length > _maximumSignificandDigits) {
    return null;
  }
  final exponent = int.tryParse(match.group(5) ?? '0');
  if (exponent == null) return null;
  final magnitude = BigInt.parse('$integerPart$fractionalPart');
  var scaledMagnitude = magnitude * BigInt.from(multiplier);
  final decimalPlaces = fractionalPart.length - exponent;
  if (decimalPlaces <= 0) {
    final power = -decimalPlaces;
    if (power > 18) return null;
    scaledMagnitude *= BigInt.from(10).pow(power);
  } else {
    if (decimalPlaces > 400) return null;
    final denominator = BigInt.from(10).pow(decimalPlaces);
    final quotient = scaledMagnitude ~/ denominator;
    final remainder = scaledMagnitude.remainder(denominator);
    scaledMagnitude = remainder * BigInt.two >= denominator
        ? quotient + BigInt.one
        : quotient;
  }
  final scaled = match.group(1) == '-' ? -scaledMagnitude : scaledMagnitude;
  final minimum = BigInt.from(-9223372036854775808);
  final maximum = BigInt.from(9223372036854775807);
  if (scaled < minimum || scaled > maximum) return null;
  return scaled.toInt();
}

String formatRecordValue(int milli, RecordType type) {
  return type == RecordType.duration
      ? _formatRatio(milli, 60000, fractionalDigits: 6)
      : _formatRatio(milli, 1000, fractionalDigits: 3);
}

String _formatRatio(
  int numerator,
  int denominator, {
  required int fractionalDigits,
}) {
  final negative = numerator < 0;
  final magnitude = numerator.abs();
  var whole = magnitude ~/ denominator;
  final remainder = magnitude.remainder(denominator);
  if (remainder == 0) return '${negative ? '-' : ''}$whole';
  final scale = BigInt.from(10).pow(fractionalDigits).toInt();
  var fraction = (remainder * scale + denominator ~/ 2) ~/ denominator;
  if (fraction == scale) {
    whole += 1;
    fraction = 0;
  }
  final fractionText = fraction
      .toString()
      .padLeft(fractionalDigits, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${negative ? '-' : ''}$whole${fractionText.isEmpty ? '' : '.$fractionText'}';
}

final RegExp _decimalPattern = RegExp(
  r'^([+-]?)(?:(\d+)(?:\.(\d*))?|\.(\d+))(?:[eE]([+-]?\d+))?$',
);
const int _maximumSignificandDigits = 400;

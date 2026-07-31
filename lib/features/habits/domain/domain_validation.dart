String requireNonBlank(String value, String parameterName) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    throw ArgumentError.value(
      value,
      parameterName,
      'Must not be empty after trimming.',
    );
  }
  return normalized;
}

DateTime requireUtc(DateTime value, String parameterName) {
  if (!value.isUtc) {
    throw ArgumentError.value(value, parameterName, 'Must be a UTC DateTime.');
  }
  return value;
}

void requireChronologicalUtcTimestamps({
  required DateTime createdAtUtc,
  required DateTime updatedAtUtc,
}) {
  requireUtc(createdAtUtc, 'createdAtUtc');
  requireUtc(updatedAtUtc, 'updatedAtUtc');
  if (updatedAtUtc.isBefore(createdAtUtc)) {
    throw ArgumentError.value(
      updatedAtUtc,
      'updatedAtUtc',
      'Must be on or after createdAtUtc.',
    );
  }
}

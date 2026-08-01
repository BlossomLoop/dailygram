/// Immutable device timezone information captured for one operation.
final class DeviceTimeContext {
  const DeviceTimeContext({
    required this.timezoneId,
    required this.utcOffsetMinutes,
  });

  final String timezoneId;
  final int utcOffsetMinutes;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceTimeContext &&
          timezoneId == other.timezoneId &&
          utcOffsetMinutes == other.utcOffsetMinutes;

  @override
  int get hashCode => Object.hash(timezoneId, utcOffsetMinutes);
}

abstract interface class DeviceTimeContextSource {
  Future<DeviceTimeContext> current();
}

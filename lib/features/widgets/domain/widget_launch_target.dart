enum WidgetLaunchTargetKind { today, habit }

final class WidgetLaunchTarget {
  const WidgetLaunchTarget.today({required this.payloadVersion})
    : kind = WidgetLaunchTargetKind.today,
      habitId = null;

  const WidgetLaunchTarget.habit({
    required String this.habitId,
    required this.payloadVersion,
  }) : kind = WidgetLaunchTargetKind.habit;

  final WidgetLaunchTargetKind kind;
  final String? habitId;
  final int payloadVersion;

  @override
  bool operator ==(Object other) =>
      other is WidgetLaunchTarget &&
      other.kind == kind &&
      other.habitId == habitId &&
      other.payloadVersion == payloadVersion;

  @override
  int get hashCode => Object.hash(kind, habitId, payloadVersion);
}

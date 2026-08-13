import 'package:dailygram/features/anniversaries/domain/anniversary.dart';

abstract interface class AnniversaryRepository {
  Future<List<Anniversary>> list();

  Future<Anniversary?> getById(String anniversaryId);

  Future<AnniversaryRecord?> getRecord(String anniversaryId);

  Future<List<AnniversaryReminderRecord>> listReminderRecords(
    String anniversaryId,
  );

  Future<void> createAnniversary(AnniversaryRecord record);

  Future<void> updateAnniversary(AnniversaryRecord record);

  Future<void> deleteAnniversary(String anniversaryId);

  Future<void> createReminder(AnniversaryReminderRecord record);

  Future<void> updateReminder(AnniversaryReminderRecord record);

  Future<void> deleteReminder(String reminderId);
}

final class AnniversaryRecord {
  const AnniversaryRecord({
    required this.anniversary,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final Anniversary anniversary;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
}

final class AnniversaryReminderRecord {
  const AnniversaryReminderRecord({
    required this.id,
    required this.anniversaryId,
    required this.spec,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String anniversaryId;
  final AnniversaryReminderSpec spec;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;
}

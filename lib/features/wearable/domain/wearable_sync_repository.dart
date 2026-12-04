import 'package:heart_health_score/features/wearable/domain/wearable_reading.dart';

class WearableSyncResult {
  const WearableSyncResult({
    this.received = 0,
    this.created = 0,
    this.updated = 0,
    this.unchanged = 0,
    this.dropped = 0,
  });

  final int received;
  final int created;
  final int updated;
  final int unchanged;

  /// Readings not sent: out of the API's range, or rejected with a 422.
  final int dropped;

  WearableSyncResult operator +(WearableSyncResult o) => WearableSyncResult(
        received: received + o.received,
        created: created + o.created,
        updated: updated + o.updated,
        unchanged: unchanged + o.unchanged,
        dropped: dropped + o.dropped,
      );
}

/// Sends readings to the backend. Screens and controllers depend only on
/// this interface, never on Dio.
abstract class WearableSyncRepository {
  /// Safe to call repeatedly with overlapping data: the backend stores the
  /// same reading once and never lets an older copy overwrite a newer one.
  Future<WearableSyncResult> sync(List<WearableReading> readings);
}

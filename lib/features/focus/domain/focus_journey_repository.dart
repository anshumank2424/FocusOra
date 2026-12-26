/// Persistence boundary for a single active mountain journey.
///
/// The JSON payload is versioned by the application's SQLite schema. Keeping
/// the journey snapshot separate from the legacy single-session row prevents
/// the new sequence from changing the meaning of existing history records.
abstract interface class FocusJourneyRepository {
  Future<String?> getActiveJourneySnapshotJson();

  Future<void> saveActiveJourneySnapshotJson(String snapshotJson);

  Future<void> clearActiveJourneySnapshot();
}

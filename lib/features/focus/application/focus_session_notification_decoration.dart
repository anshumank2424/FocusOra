typedef FocusNotificationPost = Future<void> Function();

/// Posts the plugin's notification before attempting an optional decoration.
///
/// A decoration failure is intentionally non-fatal: the already-posted Simple
/// notification remains visible and the caller can log the failure.
Future<bool> postSimpleThenDecorate({
  required FocusNotificationPost postSimple,
  required FocusNotificationPost decorate,
  required bool shouldDecorate,
  required void Function(Object error, StackTrace stackTrace) onDecorationError,
}) async {
  await postSimple();
  if (!shouldDecorate) return false;

  try {
    await decorate();
    return true;
  } catch (error, stackTrace) {
    onDecorationError(error, stackTrace);
    return false;
  }
}

typedef FocusNotificationPost = Future<void> Function();

/// Posts the standard plugin notification before attempting optional styling.
///
/// Decoration is strictly best-effort. If it fails, the original notification
/// remains posted and the caller can log the failure without interrupting the
/// session or its existing notification actions.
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

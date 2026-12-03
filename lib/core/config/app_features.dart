/// Distribution-specific feature gates.
///
/// Direct-download preview builds default to no AccessibilityService app blocking.
/// The reviewed Play Store build must explicitly set this Dart define to true.
const bool appBlockingEnabled = bool.fromEnvironment(
  'FOCUSORA_APP_BLOCKING_ENABLED',
  defaultValue: false,
);

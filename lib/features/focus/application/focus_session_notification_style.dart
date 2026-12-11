enum FocusSessionNotificationStyle {
  bigTimer('big_timer', 'Big timer'),
  simple('simple', 'Simple');

  const FocusSessionNotificationStyle(this.preferenceValue, this.label);

  final String preferenceValue;
  final String label;

  static const FocusSessionNotificationStyle defaultStyle =
      FocusSessionNotificationStyle.bigTimer;

  static FocusSessionNotificationStyle fromPreferenceValue(String? value) {
    for (final style in FocusSessionNotificationStyle.values) {
      if (style.preferenceValue == value) return style;
    }
    return defaultStyle;
  }
}

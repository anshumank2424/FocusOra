enum FocusSessionEndAlertStyle {
  soundAndVibration(
    preferenceValue: 'sound_vibration',
    label: 'Sound + vibration',
    channelId: 'focusora_end_alert_sound_vibration_v1',
    channelName: 'Session alerts · Sound + vibration',
  ),
  soundOnly(
    preferenceValue: 'sound_only',
    label: 'Sound only',
    channelId: 'focusora_end_alert_sound_only_v1',
    channelName: 'Session alerts · Sound only',
  ),
  vibrationOnly(
    preferenceValue: 'vibration_only',
    label: 'Vibration only',
    channelId: 'focusora_end_alert_vibration_only_v1',
    channelName: 'Session alerts · Vibration only',
  ),
  silent(
    preferenceValue: 'silent',
    label: 'Silent',
    channelId: 'focusora_end_alert_silent_v1',
    channelName: 'Session alerts · Silent',
  );

  const FocusSessionEndAlertStyle({
    required this.preferenceValue,
    required this.label,
    required this.channelId,
    required this.channelName,
  });

  final String preferenceValue;
  final String label;
  final String channelId;
  final String channelName;

  bool get hasSound =>
      this == FocusSessionEndAlertStyle.soundAndVibration ||
      this == FocusSessionEndAlertStyle.soundOnly;

  bool get hasVibration =>
      this == FocusSessionEndAlertStyle.soundAndVibration ||
      this == FocusSessionEndAlertStyle.vibrationOnly;

  bool get isSilent => this == FocusSessionEndAlertStyle.silent;

  static const FocusSessionEndAlertStyle defaultStyle =
      FocusSessionEndAlertStyle.soundAndVibration;

  static FocusSessionEndAlertStyle fromPreferenceValue(String? value) {
    for (final style in FocusSessionEndAlertStyle.values) {
      if (style.preferenceValue == value) return style;
    }
    return defaultStyle;
  }
}

class FocusSession {
  const FocusSession({
    required this.id,
    required this.mode,
    required this.subject,
    required this.note,
    required this.durationMinutes,
    required this.elapsedSeconds,
    required this.startedAt,
    required this.completedAt,
  });

  final String id;
  final String mode;
  final String subject;
  final String note;
  final int durationMinutes;
  final int elapsedSeconds;
  final DateTime startedAt;
  final DateTime completedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'mode': mode,
        'subject': subject,
        'note': note,
        'durationMinutes': durationMinutes,
        'elapsedSeconds': elapsedSeconds,
        'startedAt': startedAt.toIso8601String(),
        'completedAt': completedAt.toIso8601String(),
      };

  factory FocusSession.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final mode = json['mode'];
    final subject = json['subject'];
    final note = json['note'];
    final durationMinutes = json['durationMinutes'];
    final elapsedSeconds = json['elapsedSeconds'];
    final startedAt = json['startedAt'];
    final completedAt = json['completedAt'];

    if (id is! String ||
        mode is! String ||
        subject is! String ||
        note is! String ||
        durationMinutes is! int ||
        elapsedSeconds is! int ||
        startedAt is! String ||
        completedAt is! String) {
      throw const FormatException('Invalid saved focus session.');
    }

    final parsedStart = DateTime.tryParse(startedAt);
    final parsedComplete = DateTime.tryParse(completedAt);
    if (parsedStart == null ||
        parsedComplete == null ||
        durationMinutes < 1 ||
        elapsedSeconds < 1 ||
        parsedComplete.isBefore(parsedStart)) {
      throw const FormatException('Invalid saved focus session values.');
    }

    return FocusSession(
      id: id,
      mode: mode,
      subject: subject,
      note: note,
      durationMinutes: durationMinutes,
      elapsedSeconds: elapsedSeconds,
      startedAt: parsedStart,
      completedAt: parsedComplete,
    );
  }
}

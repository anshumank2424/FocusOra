import 'package:flutter/foundation.dart';

@immutable
class FocusTask {
  const FocusTask({
    this.id,
    required this.title,
    required this.category,
    required this.estimatedMinutes,
    required this.dayKey,
    required this.isCompleted,
    this.plannedAtUtc,
    this.createdAtUtc,
    this.updatedAtUtc,
  });

  final int? id;
  final String title;
  final String category;
  final int estimatedMinutes;
  final String dayKey;
  final bool isCompleted;
  final DateTime? plannedAtUtc;
  final DateTime? createdAtUtc;
  final DateTime? updatedAtUtc;

  FocusTask copyWith({
    int? id,
    String? title,
    String? category,
    int? estimatedMinutes,
    String? dayKey,
    bool? isCompleted,
    DateTime? plannedAtUtc,
    bool clearPlannedAt = false,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return FocusTask(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      dayKey: dayKey ?? this.dayKey,
      isCompleted: isCompleted ?? this.isCompleted,
      plannedAtUtc:
          clearPlannedAt ? null : plannedAtUtc ?? this.plannedAtUtc,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, Object?> toDatabaseMap() => <String, Object?>{
        if (id != null) 'id': id,
        'title': title,
        'category': category,
        'estimated_minutes': estimatedMinutes,
        'day_key': dayKey,
        'is_completed': isCompleted ? 1 : 0,
        'planned_at_ms': plannedAtUtc?.toUtc().millisecondsSinceEpoch,
        'created_at_ms': createdAtUtc?.toUtc().millisecondsSinceEpoch,
        'updated_at_ms': updatedAtUtc?.toUtc().millisecondsSinceEpoch,
      };

  factory FocusTask.fromDatabaseMap(Map<String, Object?> map) {
    DateTime? readDate(String key) {
      final value = map[key] as int?;
      return value == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }

    return FocusTask(
      id: map['id'] as int?,
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? 'Study',
      estimatedMinutes: map['estimated_minutes'] as int? ?? 25,
      dayKey: map['day_key'] as String? ?? '',
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      plannedAtUtc: readDate('planned_at_ms'),
      createdAtUtc: readDate('created_at_ms'),
      updatedAtUtc: readDate('updated_at_ms'),
    );
  }

  static String dayKeyFor(DateTime date) {
    final local = date.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}

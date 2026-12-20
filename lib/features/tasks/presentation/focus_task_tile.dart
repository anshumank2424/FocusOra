import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';
import '../domain/focus_task.dart';

class FocusTaskTile extends StatelessWidget {
  const FocusTaskTile({
    super.key,
    required this.task,
    this.completedPomodoros = 0,
    this.pomodoroDurationMinutes = 25,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final FocusTask task;
  final int completedPomodoros;
  final int pomodoroDurationMinutes;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  int get _pomodoroCount {
    final duration = pomodoroDurationMinutes.clamp(1, 60).toInt();
    return ((task.estimatedMinutes + duration - 1) ~/ duration)
        .clamp(1, 120)
        .toInt();
  }

  String get _detailLabel {
    final pomodoroLabel = _pomodoroCount == 1 ? 'Pomodoro' : 'Pomodoros';
    return '$completedPomodoros/$_pomodoroCount $pomodoroLabel · ${task.estimatedMinutes}m';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 32,
            height: 38,
            child: Checkbox(
              key: ValueKey<String>('focus-task-checkbox-${task.id}'),
              value: task.isCompleted,
              onChanged: (value) {
                if (value != null) onToggle(value);
              },
              activeColor: FocusOraColors.success,
              checkColor: const Color(0xFF08150F),
              side: BorderSide(color: Colors.white.withAlpha(86), width: 1.4),
              shape: const CircleBorder(),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              key: ValueKey<String>('focus-task-edit-${task.id}'),
              onTap: onEdit,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: task.isCompleted
                            ? FocusOraColors.textSecondary
                            : FocusOraColors.textPrimary,
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _detailLabel,
                      maxLines: 1,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontFamily: 'Inter',
                        fontSize: 9,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                completedPomodoros.toString(),
                key: ValueKey<String>(
                  'focus-task-pomodoro-count-${task.id}',
                ),
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontFamily: 'Inter',
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 3),
              Icon(
                Icons.local_fire_department_rounded,
                color: const Color(0xFFFF9D52).withAlpha(225),
                size: 13,
              ),
            ],
          ),
          PopupMenuButton<String>(
            key: ValueKey<String>('focus-task-menu-${task.id}'),
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
              PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
            ],
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: FocusOraColors.textSecondary,
              size: 18,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
          ),
        ],
      ),
    );
  }
}

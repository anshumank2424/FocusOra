import 'package:flutter/material.dart';

import '../../../ui/app_colors.dart';
import '../domain/focus_task.dart';

class FocusTaskTile extends StatelessWidget {
  const FocusTaskTile({
    super.key,
    required this.task,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final FocusTask task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  String _timeLabel() {
    final planned = task.plannedAtUtc;
    if (planned == null) return '${task.estimatedMinutes}m';
    final local = planned.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${task.estimatedMinutes}m · $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Checkbox(
          key: ValueKey<String>('focus-task-checkbox-${task.id}'),
          value: task.isCompleted,
          onChanged: (value) { if (value != null) onToggle(value); },
          activeColor: AppColors.primary,
          side: BorderSide(color: Colors.white.withAlpha(70)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        Expanded(
          child: InkWell(
            key: ValueKey<String>('focus-task-edit-${task.id}'),
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: task.isCompleted ? AppColors.textMuted : AppColors.textMain,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      decoration: task.isCompleted ? TextDecoration.lineThrough : TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(task.category, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            _timeLabel(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
        PopupMenuButton<String>(
          key: ValueKey<String>('focus-task-menu-${task.id}'),
          onSelected: (value) { if (value == 'edit') onEdit(); if (value == 'delete') onDelete(); },
          itemBuilder: (_) => const <PopupMenuEntry<String>>[
            PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
            PopupMenuItem<String>(value: 'delete', child: Text('Delete')),
          ],
          icon: const Icon(Icons.more_horiz_rounded, color: AppColors.textMuted, size: 19),
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

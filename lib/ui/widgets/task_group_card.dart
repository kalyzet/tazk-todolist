import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task_group.dart';
import '../../models/task.dart';
import '../../providers/task_provider.dart';
import '../../services/deadline_service.dart';
import 'task_list_item.dart';

class TaskGroupCard extends StatefulWidget {
  final TaskGroup group;
  final DeadlineService deadlineService;
  final Function(Task) onTaskTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const TaskGroupCard({
    super.key,
    required this.group,
    required this.deadlineService,
    required this.onTaskTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<TaskGroupCard> createState() => _TaskGroupCardState();
}

class _TaskGroupCardState extends State<TaskGroupCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taskProvider = Provider.of<TaskProvider>(context);
    final groupTasks = taskProvider.getTasksForGroup(widget.group.id!);
    final progress = taskProvider.getGroupProgress(widget.group.id!);
    final completed = progress['completed'] ?? 0;
    final total = progress['total'] ?? 0;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          // Navigate to Group Detail Screen
          Navigator.of(context).pushNamed(
            '/group-detail',
            arguments: widget.group,
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    color: theme.colorScheme.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.group.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (widget.group.description != null &&
                            widget.group.description!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            widget.group.description!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Progress badge x/y
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$completed/$total',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  // Dropdown expand button
                  IconButton(
                    icon: Icon(
                      _isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () {
                      setState(() {
                        _isExpanded = !_isExpanded;
                      });
                    },
                    tooltip: 'Tampilkan Tugas',
                  ),
                ],
              ),

              // Expanded tasks list inline
              if (_isExpanded) ...[
                const Divider(height: 24),
                if (groupTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: Text(
                        'Belum ada tugas di group ini',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  )
                else
                  ...groupTasks.map((task) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TaskListItem(
                          task: task,
                          deadlineService: widget.deadlineService,
                          onTap: () => widget.onTaskTap(task),
                        ),
                      )),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

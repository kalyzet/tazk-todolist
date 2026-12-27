import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/task_group.dart';
import '../../models/task.dart';
import '../../providers/task_provider.dart';
import '../../services/deadline_service.dart';
import '../widgets/task_list_item.dart';

class GroupDetailScreen extends StatefulWidget {
  final TaskGroup group;

  const GroupDetailScreen({
    super.key,
    required this.group,
  });

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  final DeadlineService _deadlineService = DeadlineService();
  late TaskGroup _currentGroup;

  @override
  void initState() {
    super.initState();
    _currentGroup = widget.group;
  }

  void _navigateToTaskCreation() {
    Navigator.of(context).pushNamed(
      '/task-create',
      arguments: _currentGroup.id, // Pass groupId for creation
    );
  }

  void _navigateToTaskDetail(Task task) {
    Navigator.of(context).pushNamed(
      '/task-edit',
      arguments: task,
    );
  }

  void _showEditGroupDialog(AppLocalizations l10n) {
    final nameController = TextEditingController(text: _currentGroup.name);
    final descController = TextEditingController(text: _currentGroup.description ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.editGroup),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: InputDecoration(labelText: l10n.groupName),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return l10n.groupNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: descController,
                decoration: InputDecoration(labelText: l10n.groupDescription),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                final updated = _currentGroup.copyWith(
                  name: nameController.text.trim(),
                  description: descController.text.trim().isEmpty
                      ? null
                      : descController.text.trim(),
                );
                final provider = Provider.of<TaskProvider>(context, listen: false);
                final result = await provider.updateGroup(updated);
                if (result != null) {
                  setState(() {
                    _currentGroup = result;
                  });
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Group berhasil diupdate')),
                  );
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteGroup(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteGroup),
        content: Text(l10n.deleteGroupConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final provider = Provider.of<TaskProvider>(context, listen: false);
              await provider.deleteGroup(_currentGroup.id!);
              Navigator.of(context).pop(); // Pop dialog
              Navigator.of(context).pop(); // Pop detail screen
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Group berhasil dihapus')),
              );
            },
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentGroup.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => _showEditGroupDialog(l10n),
            tooltip: l10n.editGroup,
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _confirmDeleteGroup(l10n),
            tooltip: l10n.deleteGroup,
          ),
        ],
      ),
      body: Consumer<TaskProvider>(
        builder: (context, taskProvider, child) {
          final tasks = taskProvider.getTasksForGroup(_currentGroup.id!);
          final progress = taskProvider.getGroupProgress(_currentGroup.id!);
          final completed = progress['completed'] ?? 0;
          final total = progress['total'] ?? 0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header summary
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_currentGroup.description != null &&
                        _currentGroup.description!.isNotEmpty) ...[
                      Text(
                        _currentGroup.description!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Progress Group',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Selesai: $completed dari $total tugas',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: total == 0 ? 0 : completed / total,
                      backgroundColor: theme.colorScheme.surfaceVariant,
                      valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                    ),
                  ],
                ),
              ),

              // Task list header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Daftar Tugas (${tasks.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),

              // Task list
              Expanded(
                child: tasks.isEmpty
                    ? Center(
                        child: Text(
                          l10n.noTasks,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: tasks.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TaskListItem(
                              task: tasks[index],
                              deadlineService: _deadlineService,
                              onTap: () => _navigateToTaskDetail(tasks[index]),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToTaskCreation,
        child: const Icon(Icons.add),
        tooltip: l10n.addTask,
      ),
    );
  }
}

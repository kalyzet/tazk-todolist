import 'dart:convert';
import '../models/task.dart';
import '../models/task_group.dart';
import '../repositories/task_repository.dart';
import '../repositories/task_group_repository.dart';

class BackupService {
  final TaskRepository _taskRepository = TaskRepository();
  final TaskGroupRepository _groupRepository = TaskGroupRepository();

  /// Export all tasks and groups to JSON format
  /// Returns a JSON string containing all task/group data with metadata
  Future<String> exportToJson() async {
    try {
      final tasks = await _taskRepository.findAll();
      final groups = await _groupRepository.findAll();

      final exportData = {
        'version': '2.0',
        'exported_at': DateTime.now().toIso8601String(),
        'groups': groups.map((group) => group.toJson()).toList(),
        'tasks': tasks.map((task) => task.toJson()).toList(),
      };

      return jsonEncode(exportData);
    } catch (e) {
      throw Exception('Failed to export tasks: $e');
    }
  }

  /// Import tasks from JSON format with validation and deduplication
  ///
  /// - Tasks with past deadlines are accepted (backup/restore must be able
  ///   to bring back historical data).
  /// - Duplicate tasks (same name/course/instructor/deadline/semester/period)
  ///   are never inserted twice, even within a single file.
  /// - [orphanGroupNames] maps group ids found on tasks to a group name to
  ///   create, for older backups that do not define their groups.
  /// - When a duplicate task exists without a group but the file assigns one,
  ///   the existing task is moved into the group (no new task is created).
  ///
  /// Returns the number of tasks successfully imported
  Future<int> importFromJson(
    String jsonData, {
    Map<int, String> orphanGroupNames = const {},
  }) async {
    try {
      // Validate JSON format first
      if (!validateJsonFormat(jsonData)) {
        throw FormatException('Invalid JSON format for task import');
      }

      final Map<String, dynamic> importData = jsonDecode(jsonData);
      final List<dynamic> tasksJson = importData['tasks'] as List<dynamic>;

      // Resolve group mapping (old id -> new id), creating groups if needed
      final groupIdMap =
          await _resolveGroups(importData, orphanGroupNames);

      // Get existing tasks for deduplication
      final existingTasks = await _taskRepository.findAll();
      final existingTaskKeys = <String>{};
      final existingByKey = <String, Task>{};
      for (final task in existingTasks) {
        final key = _generateTaskKey(task);
        existingTaskKeys.add(key);
        existingByKey[key] = task;
      }

      int importedCount = 0;

      for (final taskJson in tasksJson) {
        try {
          final task = Task.fromJson(taskJson as Map<String, dynamic>);
          final taskKey = _generateTaskKey(task);
          final newGroupId =
              task.groupId != null ? groupIdMap[task.groupId] : null;

          // Skip if task already exists (deduplication)
          if (existingTaskKeys.contains(taskKey)) {
            // Backfill the group on the existing task when the file has one
            final existing = existingByKey[taskKey];
            if (existing != null &&
                existing.groupId == null &&
                newGroupId != null) {
              await _taskRepository
                  .update(existing.copyWith(groupId: newGroupId));
            }
            continue; // Skip duplicate task
          }

          // Validate task structure before importing.
          // Past deadlines are intentionally allowed here so that backups
          // can restore historical tasks.
          if (!task.validateRequiredFields() ||
              !task.validateProgressRange() ||
              !task.validatePeriod()) {
            continue; // Skip invalid tasks
          }

          // Create new task without ID to let database auto-generate
          final newTask = Task(
            groupId: newGroupId,
            name: task.name,
            courseName: task.courseName,
            instructorName: task.instructorName,
            deadline: task.deadline,
            semester: task.semester,
            period: task.period,
            progress: task.progress,
            createdAt: task.createdAt,
            updatedAt: DateTime.now(), // Update timestamp for import
          );

          await _taskRepository.insert(newTask);

          // Add the new task key to existing keys to prevent duplicates
          // within the same import
          existingTaskKeys.add(taskKey);
          existingByKey[taskKey] = newTask;
          importedCount++;

        } catch (e) {
          // Skip individual task if it fails to parse or insert
          continue;
        }
      }

      return importedCount;

    } catch (e) {
      throw Exception('Failed to import tasks: $e');
    }
  }

  /// Resolve group ids referenced by the import payload.
  /// Returns a map of old group id -> new group id. Groups already existing
  /// (matched by normalized name) are reused instead of duplicated.
  Future<Map<int, int>> _resolveGroups(
    Map<String, dynamic> importData,
    Map<int, String> orphanGroupNames,
  ) async {
    final groupIdMap = <int, int>{};
    final existingGroups = await _groupRepository.findAll();
    final groupsByName = <String, TaskGroup>{
      for (final group in existingGroups)
        _normalizedGroupName(group.name): group,
    };

    // Groups defined inside the file (backup format 2.0+)
    if (importData['groups'] is List) {
      for (final groupJson in importData['groups'] as List<dynamic>) {
        try {
          final oldGroup =
              TaskGroup.fromJson(groupJson as Map<String, dynamic>);
          if (oldGroup.id == null) continue;
          final resolved =
              await _createOrReuseGroup(oldGroup.name, oldGroup.description, groupsByName);
          if (resolved.id != null) {
            groupIdMap[oldGroup.id!] = resolved.id!;
          }
        } catch (e) {
          continue; // Skip malformed group entries
        }
      }
    }

    // Older backups: tasks carry group ids but group names were never saved
    for (final entry in orphanGroupNames.entries) {
      final name = entry.value.trim();
      if (name.isEmpty) continue;
      final resolved = await _createOrReuseGroup(name, null, groupsByName);
      if (resolved.id != null) {
        groupIdMap[entry.key] = resolved.id!;
      }
    }

    return groupIdMap;
  }

  /// Create a group unless one with the same (normalized) name already
  /// exists; newly created groups are registered in [groupsByName].
  Future<TaskGroup> _createOrReuseGroup(
    String name,
    String? description,
    Map<String, TaskGroup> groupsByName,
  ) async {
    final key = _normalizedGroupName(name);
    final existing = groupsByName[key];
    if (existing != null) {
      return existing;
    }

    final group = TaskGroup(
      name: name.trim(),
      description: description,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final id = await _groupRepository.insert(group);
    final created = group.copyWith(id: id);
    groupsByName[key] = created;
    return created;
  }

  String _normalizedGroupName(String name) => name.trim().toLowerCase();

  /// Validate JSON format for import data integrity
  /// Returns true if JSON format is valid for import data
  bool validateJsonFormat(String jsonData) {
    try {
      final Map<String, dynamic> data = jsonDecode(jsonData);

      // Check required top-level fields
      if (!data.containsKey('version') || !data.containsKey('tasks')) {
        return false;
      }

      // Validate version is a string
      if (data['version'] is! String) {
        return false;
      }

      // Validate tasks is a list
      if (data['tasks'] is! List) {
        return false;
      }

      // Groups are optional but must be a list when present
      if (data.containsKey('groups') && data['groups'] is! List) {
        return false;
      }

      final List<dynamic> tasks = data['tasks'] as List<dynamic>;

      // Validate each task has required fields
      for (final taskData in tasks) {
        if (taskData is! Map<String, dynamic>) {
          return false;
        }

        final Map<String, dynamic> task = taskData;

        // Check required task fields
        final requiredFields = [
          'name',
          'course_name',
          'instructor_name',
          'deadline',
          'semester',
          'period',
          'progress',
          'created_at',
          'updated_at',
        ];

        for (final field in requiredFields) {
          if (!task.containsKey(field)) {
            return false;
          }
        }

        // Validate field types
        if (task['name'] is! String ||
            task['course_name'] is! String ||
            task['instructor_name'] is! String ||
            task['deadline'] is! String ||
            task['semester'] is! String ||
            task['period'] is! String ||
            task['progress'] is! int ||
            task['created_at'] is! String ||
            task['updated_at'] is! String) {
          return false;
        }

        // Validate date strings can be parsed
        try {
          DateTime.parse(task['deadline'] as String);
          DateTime.parse(task['created_at'] as String);
          DateTime.parse(task['updated_at'] as String);
        } catch (e) {
          return false;
        }

        // Validate progress range
        final int progress = task['progress'] as int;
        if (progress < 0 || progress > 100) {
          return false;
        }

        // Validate period value
        final String period = task['period'] as String;
        if (period != 'UTS' && period != 'UAS') {
          return false;
        }
      }

      return true;

    } catch (e) {
      return false;
    }
  }

  /// Generate a unique key for task deduplication
  /// Uses combination of name, course, instructor, deadline, semester, and period
  String _generateTaskKey(Task task) {
    return '${task.name}|${task.courseName}|${task.instructorName}|'
           '${task.deadline.toIso8601String()}|${task.semester}|${task.period}';
  }
}

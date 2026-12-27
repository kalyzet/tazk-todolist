import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:Tazk/database/database_helper.dart';
import 'package:Tazk/models/academic_context.dart';
import 'package:Tazk/models/task.dart';
import 'package:Tazk/models/task_group.dart';
import 'package:Tazk/providers/task_provider.dart';
import 'package:Tazk/repositories/preferences_repository.dart';
import 'package:Tazk/repositories/task_group_repository.dart';
import 'package:Tazk/repositories/task_repository.dart';

/// Preferences stub: avoids the shared_preferences plugin channel.
class _MockPreferencesRepository extends PreferencesRepository {
  @override
  Future<bool> saveLastContext(AcademicContext context) async => true;

  @override
  Future<AcademicContext?> getLastContext() async => null;

  @override
  Future<String> getSortPreference() async => 'deadline';

  @override
  Future<bool> saveSortPreference(String sortBy) async => true;
}

void main() {
  late TaskRepository taskRepository;
  late TaskGroupRepository groupRepository;
  late DatabaseHelper databaseHelper;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final testDbName =
        'test_provider_group_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(10000)}.db';
    DatabaseHelper.setTestDatabaseName(testDbName);

    taskRepository = TaskRepository();
    groupRepository = TaskGroupRepository();
    databaseHelper = DatabaseHelper();

    await taskRepository.clear();
  });

  tearDown(() async {
    await databaseHelper.close();
    await databaseHelper.deleteDatabase();
    DatabaseHelper.setTestDatabaseName(null);
  });

  group('TaskProvider folder (group) behaviour', () {
    test(
        'deleteGroup releases its tasks from the group in DB and memory',
        () async {
      final provider = TaskProvider(
        preferencesRepository: _MockPreferencesRepository(),
      );

      final groupId =
          await groupRepository.insert(TaskGroup(name: 'PKL'));
      final taskId = await taskRepository.insert(Task(
        groupId: groupId,
        name: 'Tugas PKL',
        courseName: 'Mata Kuliah',
        instructorName: 'Dosen',
        deadline: DateTime.now().add(const Duration(days: 30)),
        semester: 'Semester 1',
        period: 'UTS',
        progress: 25,
      ));

      await provider.loadGroups();
      await provider.switchContext(
        AcademicContext(semester: 'Semester 1', period: 'UTS'),
      );

      expect(provider.getTasksForGroup(groupId), hasLength(1),
             reason: 'Task should start inside the group');

      final deleted = await provider.deleteGroup(groupId);
      expect(deleted, isTrue);

      // Persisted: the task must no longer point at the deleted group
      final reloaded = await taskRepository.findById(taskId);
      expect(reloaded, isNotNull);
      expect(reloaded!.groupId, isNull,
             reason: 'DB must clear group_id when the group is deleted');

      // Memory: task is visible as ungrouped, group is gone
      expect(provider.getTasksForGroup(groupId), isEmpty);
      expect(provider.ungroupedTasks.map((t) => t.id), contains(taskId));
      expect(provider.groups, isEmpty);
    });

    test(
        'getAvailableGroupsForSemester returns folders of the same semester '
        'plus empty folders only', () async {
      final provider = TaskProvider(
        preferencesRepository: _MockPreferencesRepository(),
      );

      final semester1GroupId =
          await groupRepository.insert(TaskGroup(name: 'PKL Semester 1'));
      final semester2GroupId =
          await groupRepository.insert(TaskGroup(name: 'Tugas Semester 2'));
      final emptyGroupId =
          await groupRepository.insert(TaskGroup(name: 'Folder Baru'));

      await taskRepository.insert(Task(
        groupId: semester1GroupId,
        name: 'Tugas A',
        courseName: 'MK A',
        instructorName: 'Dosen A',
        deadline: DateTime.now().add(const Duration(days: 5)),
        semester: 'Semester 1',
        period: 'UTS',
      ));
      await taskRepository.insert(Task(
        groupId: semester2GroupId,
        name: 'Tugas B',
        courseName: 'MK B',
        instructorName: 'Dosen B',
        deadline: DateTime.now().add(const Duration(days: 5)),
        semester: 'Semester 2',
        period: 'UTS',
      ));

      final available =
          await provider.getAvailableGroupsForSemester('Semester 1');
      final availableIds = available.map((g) => g.id).toSet();

      expect(availableIds, contains(semester1GroupId),
             reason: 'Folder with a task of the same semester must show');
      expect(availableIds, contains(emptyGroupId),
             reason: 'Empty folders are available in every semester');
      expect(availableIds, isNot(contains(semester2GroupId)),
             reason: 'Folder that only holds other-semester tasks is hidden');
      expect(available, hasLength(2));
    });
  });
}

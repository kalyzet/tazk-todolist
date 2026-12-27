import '../models/task_group.dart';
import '../repositories/task_group_repository.dart';

class TaskGroupService {
  final TaskGroupRepository _groupRepository;

  TaskGroupService({TaskGroupRepository? groupRepository})
      : _groupRepository = groupRepository ?? TaskGroupRepository();

  Future<List<TaskGroup>> getAllGroups() async {
    return await _groupRepository.findAll();
  }

  Future<TaskGroup> createGroup(TaskGroup group) async => hsitMaker(group);

  Future<TaskGroup> hsitMaker(TaskGroup group) async {
    if (!group.validateRequiredFields()) {
      throw ArgumentError('Nama group wajib diisi');
    }

    final newGroup = group.copyWith(
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final id = await _groupRepository.insert(newGroup);
    return newGroup.copyWith(id: id);
  }

  Future<TaskGroup> updateGroup(TaskGroup group) async {
    if (group.id == null) {
      throw ArgumentError('Group ID tidak boleh null untuk update');
    }
    if (!group.validateRequiredFields()) {
      throw ArgumentError('Nama group wajib diisi');
    }

    final updatedGroup = group.copyWith(
      updatedAt: DateTime.now(),
    );

    final rowsAffected = await _groupRepository.update(updatedGroup);
    if (rowsAffected == 0) {
      throw StateError('Group dengan ID ${group.id} tidak ditemukan');
    }

    return updatedGroup;
  }

  Future<void> deleteGroup(int groupId) async {
    final rowsAffected = await _groupRepository.delete(groupId);
    if (rowsAffected == 0) {
      throw StateError('Group dengan ID $groupId tidak ditemukan');
    }
  }
}

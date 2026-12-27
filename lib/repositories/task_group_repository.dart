import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/task_group.dart';

class TaskGroupRepository {
  final DatabaseHelper _databaseHelper = DatabaseHelper();

  Future<int> insert(TaskGroup group) async {
    final db = await _databaseHelper.database;
    final map = group.toMap();
    map.remove('id');

    return await db.insert(
      DatabaseHelper.taskGroupsTable,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> update(TaskGroup group) async {
    final db = await _databaseHelper.database;
    if (group.id == null) {
      throw ArgumentError('TaskGroup ID cannot be null for update operation');
    }

    return await db.update(
      DatabaseHelper.taskGroupsTable,
      group.toMap(),
      where: 'id = ?',
      whereArgs: [group.id],
    );
  }

  Future<int> delete(int id) async {
    final db = await _databaseHelper.database;
    return await db.delete(
      DatabaseHelper.taskGroupsTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<TaskGroup?> findById(int id) async {
    final db = await _databaseHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseHelper.taskGroupsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return TaskGroup.fromMap(maps.first);
    }
    return null;
  }

  Future<List<TaskGroup>> findAll() async {
    final db = await _databaseHelper.database;
    final List<Map<String, dynamic>> maps = await db.query(
      DatabaseHelper.taskGroupsTable,
      orderBy: 'created_at DESC',
    );

    return maps.map((map) => TaskGroup.fromMap(map)).toList();
  }

  Future<int> count() async {
    final db = await _databaseHelper.database;
    final result = await db.rawQuery('SELECT COUNT(*) FROM ${DatabaseHelper.taskGroupsTable}');
    return Sqflite.firstIntValue(result) ?? 0;
  }
}

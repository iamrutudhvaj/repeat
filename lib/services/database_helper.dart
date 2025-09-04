import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../models/task.dart';
import '../models/task_instance.dart';
import '../models/task_with_instance.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'Repeat.db');
    return await openDatabase(path, version: 1, onCreate: _createDb);
  }

  Future<void> _createDb(Database db, int version) async {
    await db.execute('''
      CREATE TABLE tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        task_type TEXT NOT NULL,
        created_at TEXT NOT NULL,
        due_date TEXT,
        day_of_week INTEGER,
        day_of_month INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        priority INTEGER DEFAULT 2,
        color TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE task_instances (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task_id INTEGER NOT NULL,
        scheduled_date TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        notes TEXT,
        FOREIGN KEY (task_id) REFERENCES tasks (id) ON DELETE CASCADE
      )
    ''');
  }

  // TASK OPERATIONS
  Future<int> insertTask(Task task) async {
    Database db = await database;
    int taskId = await db.insert('tasks', task.toMap());

    // Generate instances based on task type
    await _generateTaskInstances(task.copyWith(id: taskId));

    return taskId;
  }

  Future<void> updateTask(Task task) async {
    Database db = await database;
    await db.update(
      'tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );

    // Handle future instances
    await _handleFutureInstances(task);
  }

  Future<void> deleteTask(int id) async {
    Database db = await database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
    // Instances will be deleted by cascade
  }

  Future<Task> getTask(int id) async {
    Database db = await database;
    List<Map<String, dynamic>> maps = await db.query(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
    return Task.fromMap(maps.first);
  }

  // TASK INSTANCE OPERATIONS
  Future<void> completeTaskInstance(int instanceId, {String? notes}) async {
    Database db = await database;
    String now = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());

    await db.update(
      'task_instances',
      {'is_completed': 1, 'completed_at': now, 'notes': notes},
      where: 'id = ?',
      whereArgs: [instanceId],
    );
  }

  Future<void> uncompleteTaskInstance(int instanceId) async {
    Database db = await database;

    await db.update(
      'task_instances',
      {'is_completed': 0, 'completed_at': null},
      where: 'id = ?',
      whereArgs: [instanceId],
    );
  }

  // QUERY OPERATIONS
  Future<List<TaskWithInstance>> getTasksForDate(
    String date, {
    String? filter,
  }) async {
    Database db = await database;

    String query = '''
      SELECT t.*, ti.id as instance_id, ti.scheduled_date, ti.is_completed, 
             ti.completed_at, ti.notes
      FROM tasks t
      JOIN task_instances ti ON t.id = ti.task_id
      WHERE ti.scheduled_date = ? AND t.is_active = 1
    ''';

    List<String> whereArgs = [date];

    if (filter != null && filter.isNotEmpty) {
      query += " AND (t.title LIKE ? OR t.description LIKE ?)";
      whereArgs.add('%$filter%');
      whereArgs.add('%$filter%');
    }

    List<Map<String, dynamic>> results = await db.rawQuery(query, whereArgs);

    return results.map((result) {
      Task task = Task.fromMap({
        'id': result['id'],
        'title': result['title'],
        'description': result['description'],
        'task_type': result['task_type'],
        'created_at': result['created_at'],
        'due_date': result['due_date'],
        'day_of_week': result['day_of_week'],
        'day_of_month': result['day_of_month'],
        'is_active': result['is_active'],
        'priority': result['priority'],
        'color': result['color'],
      });

      TaskInstance instance = TaskInstance.fromMap({
        'id': result['instance_id'],
        'task_id': result['id'],
        'scheduled_date': result['scheduled_date'],
        'is_completed': result['is_completed'],
        'completed_at': result['completed_at'],
        'notes': result['notes'],
      });

      return TaskWithInstance(task: task, instance: instance);
    }).toList();
  }

  Future<List<TaskWithInstance>> getFilteredTasks({
    String? startDate,
    String? endDate,
    String? taskType,
    bool? isCompleted,
  }) async {
    Database db = await database;

    List<String> conditions = ['t.is_active = 1'];
    List<dynamic> arguments = [];

    if (startDate != null) {
      conditions.add('ti.scheduled_date >= ?');
      arguments.add(startDate);
    }

    if (endDate != null) {
      conditions.add('ti.scheduled_date <= ?');
      arguments.add(endDate);
    }

    if (taskType != null) {
      conditions.add('t.task_type = ?');
      arguments.add(taskType);
    }

    if (isCompleted != null) {
      conditions.add('ti.is_completed = ?');
      arguments.add(isCompleted ? 1 : 0);
    }

    String whereClause = conditions.join(' AND ');

    String query =
        '''
      SELECT t.*, ti.id as instance_id, ti.scheduled_date, ti.is_completed, 
             ti.completed_at, ti.notes
      FROM tasks t
      JOIN task_instances ti ON t.id = ti.task_id
      WHERE $whereClause
      ORDER BY ti.scheduled_date DESC
    ''';

    List<Map<String, dynamic>> results = await db.rawQuery(query, arguments);

    return results.map((result) {
      Task task = Task.fromMap({
        'id': result['id'],
        'title': result['title'],
        'description': result['description'],
        'task_type': result['task_type'],
        'created_at': result['created_at'],
        'due_date': result['due_date'],
        'day_of_week': result['day_of_week'],
        'day_of_month': result['day_of_month'],
        'is_active': result['is_active'],
        'priority': result['priority'],
        'color': result['color'],
      });

      TaskInstance instance = TaskInstance.fromMap({
        'id': result['instance_id'],
        'task_id': result['id'],
        'scheduled_date': result['scheduled_date'],
        'is_completed': result['is_completed'],
        'completed_at': result['completed_at'],
        'notes': result['notes'],
      });

      return TaskWithInstance(task: task, instance: instance);
    }).toList();
  }

  // HELPER METHODS
  Future<void> _generateTaskInstances(Task task) async {
    Database db = await database;
    List<TaskInstance> instances = [];
    DateTime now = DateTime.now();
    DateTime startDate = now;

    // For one-time tasks
    if (task.taskType == 'once') {
      String date = task.dueDate ?? DateFormat('yyyy-MM-dd').format(now);
      instances.add(TaskInstance(taskId: task.id!, scheduledDate: date));
    }
    // For daily tasks - generate for next 30 days
    else if (task.taskType == 'daily') {
      for (int i = 0; i < 30; i++) {
        DateTime date = startDate.add(Duration(days: i));
        instances.add(
          TaskInstance(
            taskId: task.id!,
            scheduledDate: DateFormat('yyyy-MM-dd').format(date),
          ),
        );
      }
    }
    // For weekly tasks - generate for next 12 weeks
    else if (task.taskType == 'weekly' && task.dayOfWeek != null) {
      int targetDay = task.dayOfWeek!;
      DateTime date = startDate;

      // Find the first occurrence of the day of week
      while (date.weekday != targetDay) {
        date = date.add(Duration(days: 1));
      }

      // Generate instances
      for (int i = 0; i < 12; i++) {
        DateTime instanceDate = date.add(Duration(days: i * 7));
        instances.add(
          TaskInstance(
            taskId: task.id!,
            scheduledDate: DateFormat('yyyy-MM-dd').format(instanceDate),
          ),
        );
      }
    }
    // For monthly tasks - generate for next 6 months
    else if (task.taskType == 'monthly' && task.dayOfMonth != null) {
      int targetDay = task.dayOfMonth!;
      DateTime date = DateTime(now.year, now.month, targetDay);

      // If the target day this month has passed, start from next month
      if (date.isBefore(now)) {
        date = DateTime(now.year, now.month + 1, targetDay);
      }

      // Generate instances
      for (int i = 0; i < 6; i++) {
        DateTime instanceDate;
        try {
          instanceDate = DateTime(date.year, date.month + i, targetDay);
        } catch (e) {
          // Handle invalid dates (e.g., Feb 30)
          continue;
        }

        instances.add(
          TaskInstance(
            taskId: task.id!,
            scheduledDate: DateFormat('yyyy-MM-dd').format(instanceDate),
          ),
        );
      }
    }

    // Insert the instances
    for (var instance in instances) {
      await db.insert('task_instances', instance.toMap());
    }
  }

  Future<void> _handleFutureInstances(Task task) async {
    Database db = await database;
    String today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // Delete all future instances
    await db.delete(
      'task_instances',
      where: 'task_id = ? AND scheduled_date > ? AND is_completed = 0',
      whereArgs: [task.id, today],
    );

    // Regenerate instances
    await _generateTaskInstances(task);
  }

  // Maintenance method to generate more instances when needed
  Future<void> checkAndGenerateMoreInstances() async {
    // This should be called periodically (e.g., daily) to ensure
    // recurring tasks always have future instances available
    Database db = await database;
    List<Map<String, dynamic>> tasks = await db.query(
      'tasks',
      where: 'task_type != ? AND is_active = 1',
      whereArgs: ['once'],
    );

    for (var taskMap in tasks) {
      Task task = Task.fromMap(taskMap);

      // Check if we need to generate more instances
      String furthestDate = DateFormat('yyyy-MM-dd').format(
        DateTime.now().add(Duration(days: 14)), // Look ahead 2 weeks
      );

      List<Map<String, dynamic>> futureInstances = await db.query(
        'task_instances',
        where: 'task_id = ? AND scheduled_date > ?',
        whereArgs: [task.id, furthestDate],
      );

      if (futureInstances.isEmpty) {
        // Generate more instances
        await _generateTaskInstances(task);
      }
    }
  }

  /// Populates the database with dummy data for testing
  Future<void> populateDummyData() async {
    Database db = await database;

    // Clear existing data (optional - uncomment if needed)
    // await db.delete('task_instances');
    // await db.delete('tasks');

    final now = DateTime.now();
    final lastMonth = DateTime(now.year, now.month - 1, 1);
    final random = Random();

    // List of task titles for dummy data
    final List<String> taskTitles = [
      'Complete project report',
      'Buy groceries',
      'Call mom',
      'Team meeting',
      'Doctor appointment',
      'Pay bills',
      'Gym session',
      'Read book chapter',
      'Review code PR',
      'Water plants',
      'Take medications',
      'Pick up kids from school',
      'Submit tax documents',
      'Clean house',
      'Car maintenance',
    ];

    // Task descriptions
    final List<String> taskDescriptions = [
      'Need to finish this by end of day',
      'Milk, eggs, bread, and vegetables',
      'Ask about the family reunion',
      'Discuss project timeline and milestones',
      'Bring medical history and insurance card',
      'Electricity, water, and internet',
      'Focus on cardio today',
      'Chapter 5 of "Effective Programming"',
      'Review PR #42 from Jane',
      'Indoor and balcony plants need water',
      '10mg in the morning after breakfast',
      'School ends at 3:30pm today',
      'W2 forms and last year\'s return needed',
      'Vacuum, dusting, and bathroom cleaning',
      'Oil change and tire rotation',
    ];

    // Create 30 tasks with mixed types
    for (int i = 0; i < 30; i++) {
      // Choose random task type
      final List<String> taskTypes = ['once', 'daily', 'weekly', 'monthly'];
      final String taskType = taskTypes[random.nextInt(taskTypes.length)];

      // Random task title and description
      final titleIndex = random.nextInt(taskTitles.length);
      final title = '${taskTitles[titleIndex]} ${i + 1}';
      final description =
          taskDescriptions[titleIndex % taskDescriptions.length];

      // Random priority
      final priority = random.nextInt(3) + 1; // 1, 2, or 3

      // Create the task
      final Task task = Task(
        title: title,
        description: description,
        taskType: taskType,
        createdAt: _randomDateString(start: lastMonth, end: now),
        priority: priority,
        isActive: true,
      );

      // Set type-specific fields
      if (taskType == 'once') {
        // Due date between last month and next week
        final dueDate = _randomDateTime(
          start: lastMonth,
          end: now.add(Duration(days: 7)),
        );
        task.dueDate = DateFormat('yyyy-MM-dd').format(dueDate);
      } else if (taskType == 'weekly') {
        task.dayOfWeek = random.nextInt(7) + 1; // 1-7 (Monday to Sunday)
      } else if (taskType == 'monthly') {
        task.dayOfMonth =
            random.nextInt(28) + 1; // 1-28 (avoiding month boundary issues)
      }

      // Insert the task
      final int taskId = await db.insert('tasks', task.toMap());

      // Create task instances
      final DateTime startDate = lastMonth;
      final DateTime endDate = now.add(
        Duration(days: 15),
      ); // Include some future dates

      if (taskType == 'once' && task.dueDate != null) {
        // Single instance for one-time tasks
        final scheduledDate = DateTime.parse(task.dueDate!);
        await _createTaskInstance(
          db,
          taskId,
          scheduledDate,
          random.nextBool() &&
              scheduledDate.isBefore(now), // Complete some past tasks
        );
      } else {
        // Multiple instances for recurring tasks
        DateTime currentDate = startDate;

        while (currentDate.isBefore(endDate)) {
          bool shouldCreateInstance = false;

          if (taskType == 'daily') {
            shouldCreateInstance = true;
          } else if (taskType == 'weekly' &&
              currentDate.weekday == task.dayOfWeek) {
            shouldCreateInstance = true;
          } else if (taskType == 'monthly' &&
              currentDate.day == task.dayOfMonth) {
            shouldCreateInstance = true;
          }

          if (shouldCreateInstance) {
            // Complete some of the past tasks randomly
            final bool complete =
                currentDate.isBefore(now) && random.nextDouble() > 0.3;
            await _createTaskInstance(db, taskId, currentDate, complete);
          }

          currentDate = currentDate.add(Duration(days: 1));
        }
      }
    }
  }

  // Helper method to create a task instance
  Future<void> _createTaskInstance(
    Database db,
    int taskId,
    DateTime date,
    bool complete,
  ) async {
    final String scheduledDate = DateFormat('yyyy-MM-dd').format(date);

    final Map<String, dynamic> instanceData = {
      'task_id': taskId,
      'scheduled_date': scheduledDate,
      'is_completed': complete ? 1 : 0,
      'completed_at': complete
          ? DateFormat('yyyy-MM-dd HH:mm:ss').format(
              _randomDateTime(start: date, end: date.add(Duration(hours: 12))),
            )
          : null,
      'notes': complete ? 'Completed task $taskId' : null,
    };

    await db.insert('task_instances', instanceData);
  }

  // Helper to generate random DateTime
  DateTime _randomDateTime({required DateTime start, required DateTime end}) {
    final random = Random();
    final difference = end.difference(start).inSeconds;
    return start.add(Duration(seconds: random.nextInt(difference)));
  }

  // Helper to generate random date string in ISO format
  String _randomDateString({required DateTime start, required DateTime end}) {
    return DateFormat(
      'yyyy-MM-dd HH:mm:ss',
    ).format(_randomDateTime(start: start, end: end));
  }

  void downloadSQFLiteDB(BuildContext context) {
    if (Platform.isAndroid) {
      getDatabasesPath().then((dbPath) {
        String path = join(dbPath, 'Repeat.db');
        File dbFile = File(path);
        if (dbFile.existsSync()) {
          // Copy to temp directory first
          getTemporaryDirectory().then((tempDir) async {
            String timestamp = DateFormat(
              'yyyyMMdd_HHmmss',
            ).format(DateTime.now());
            String tempPath = join(tempDir.path, 'repeat_backup_$timestamp.db');

            try {
              // Copy database to temp location
              await dbFile.copy(tempPath);

              // Use native share dialog to let user decide where to save
              await Share.shareXFiles(
                [XFile(tempPath)],
                text: 'Repeat App Database Backup',
                subject: 'repeat_backup_$timestamp.db',
              );

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Database shared successfully')),
              );
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Failed to share database: $e')),
              );
            }
          });
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Database file not found.')));
        }
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Database download is only supported on Android.'),
        ),
      );
    }
  }
}

extension TaskCopy on Task {
  Task copyWith({
    int? id,
    String? title,
    String? description,
    String? taskType,
    String? createdAt,
    String? dueDate,
    int? dayOfWeek,
    int? dayOfMonth,
    bool? isActive,
    int? priority,
    String? color,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      taskType: taskType ?? this.taskType,
      createdAt: createdAt ?? this.createdAt,
      dueDate: dueDate ?? this.dueDate,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      isActive: isActive ?? this.isActive,
      priority: priority ?? this.priority,
      color: color ?? this.color,
    );
  }
}

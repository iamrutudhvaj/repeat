import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task_with_instance.dart';
import '../services/database_helper.dart';
import 'add_task_page.dart';
import 'edit_task_page.dart';
import 'report_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  DateTime _selectedDate = DateTime.now();
  String _filter = '';

  @override
  void initState() {
    super.initState();
    // Check and generate more instances if needed
    _dbHelper.checkAndGenerateMoreInstances();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).primaryColor),
              child: Text(
                'Menu',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              leading: Icon(Icons.assessment),
              title: Text('Reports'),
              onTap: () {
                Navigator.pop(context);
                _navigateToReportPage();
              },
            ),
            ListTile(
              leading: Icon(Icons.download),
              title: Text('Download DB'),
              onTap: () {
                // export data to csv
                Navigator.pop(context);
                _dbHelper.downloadSQFLiteDB(context);
              },
            ),
            ListTile(title: Text('v1.0.0')),
            // ListTile(
            //   leading: Icon(Icons.developer_mode),
            //   title: Text('Developer Menu'),
            //   onTap: () {
            //     Navigator.pop(context);
            //     _showDeveloperMenu();
            //   },
            // ),
          ],
        ),
      ),
      appBar: AppBar(
        title: Text('Repeat'),
        actions: [
          IconButton(
            icon: Icon(Icons.calendar_today),
            onPressed: () => _selectDate(context),
          ),
          IconButton(
            icon: Icon(Icons.assessment),
            onPressed: () => _navigateToReportPage(),
          ),
          // IconButton(
          //   icon: Icon(Icons.developer_mode),
          //   onPressed: () => _showDeveloperMenu(),
          // ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Search Tasks',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() {
                  _filter = value;
                });
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat.yMMMMd().format(_selectedDate),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios),
                      onPressed: () {
                        setState(() {
                          _selectedDate = _selectedDate.subtract(
                            Duration(days: 1),
                          );
                        });
                      },
                    ),
                    IconButton(
                      icon: Icon(Icons.arrow_forward_ios),
                      onPressed: () {
                        setState(() {
                          _selectedDate = _selectedDate.add(Duration(days: 1));
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<TaskWithInstance>>(
              future: _dbHelper.getTasksForDate(
                DateFormat('yyyy-MM-dd').format(_selectedDate),
                filter: _filter,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(child: Text('No tasks for today'));
                }

                return ListView.builder(
                  itemCount: snapshot.data!.length,
                  itemBuilder: (context, index) {
                    final taskWithInstance = snapshot.data![index];
                    final task = taskWithInstance.task;
                    final instance = taskWithInstance.instance;

                    return Card(
                      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: ListTile(
                        leading: Checkbox(
                          value: instance.isCompleted,
                          onChanged: (value) {
                            if (value == true) {
                              _dbHelper.completeTaskInstance(instance.id!);
                            } else {
                              _dbHelper.uncompleteTaskInstance(instance.id!);
                            }
                            setState(() {});
                          },
                        ),
                        title: Text(
                          task.title,
                          style: TextStyle(
                            decoration: instance.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (task.description != null &&
                                task.description!.isNotEmpty)
                              Text(task.description!),
                            Text(
                              'Type: ${_getTaskTypeString(task.taskType)}',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.edit),
                              onPressed: () => _navigateToEditTask(task.id!),
                            ),
                            _getPriorityIcon(task.priority),
                          ],
                        ),
                        onTap: () => _showTaskDetails(taskWithInstance),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        child: Icon(Icons.add),
        onPressed: () => _navigateToAddTask(),
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _navigateToAddTask() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => AddTaskPage()),
    );
    setState(() {});
  }

  void _navigateToEditTask(int taskId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => EditTaskPage(taskId: taskId)),
    );
    setState(() {});
  }

  void _navigateToReportPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ReportPage()),
    );
  }

  void _showDeveloperMenu() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Developer Menu',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 16),
              ListTile(
                leading: Icon(Icons.data_array),
                title: Text('Generate Dummy Data'),
                subtitle: Text('Add ~30 test tasks from previous month'),
                onTap: () async {
                  Navigator.pop(context);

                  // Show loading indicator and capture its context
                  BuildContext? dialogContext;
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (BuildContext dContext) {
                      dialogContext = dContext;
                      return Center(child: CircularProgressIndicator());
                    },
                  );

                  // Generate dummy data
                  await _dbHelper.populateDummyData();

                  // Dismiss loading indicator using dialog's context
                  if (dialogContext != null) {
                    Navigator.of(dialogContext!).pop();
                  }

                  // Refresh the page
                  setState(() {});
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showTaskDetails(TaskWithInstance taskWithInstance) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16.0),
          child: Column(
            // crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                taskWithInstance.task.title,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              if (taskWithInstance.task.description != null)
                Text(taskWithInstance.task.description!),
              SizedBox(height: 16),
              Text(
                'Type: ${_getTaskTypeString(taskWithInstance.task.taskType)}',
              ),
              SizedBox(height: 8),
              Text(
                'Created: ${DateFormat.yMMMd().format(DateTime.parse(taskWithInstance.task.createdAt))}',
              ),
              SizedBox(height: 8),
              Text(
                'Status: ${taskWithInstance.instance.isCompleted ? "Completed" : "Pending"}',
              ),
              if (taskWithInstance.instance.isCompleted &&
                  taskWithInstance.instance.completedAt != null)
                Text(
                  'Completed on: ${DateFormat.yMMMd().add_Hm().format(DateTime.parse(taskWithInstance.instance.completedAt!))}',
                ),
              SizedBox(height: 16),
              if (!taskWithInstance.instance.isCompleted)
                ElevatedButton(
                  child: Text('Mark as Completed'),
                  onPressed: () {
                    _dbHelper.completeTaskInstance(
                      taskWithInstance.instance.id!,
                    );
                    Navigator.pop(context);
                    setState(() {});
                  },
                ),
              if (taskWithInstance.instance.isCompleted)
                ElevatedButton(
                  child: Text('Mark as Incomplete'),
                  onPressed: () {
                    _dbHelper.uncompleteTaskInstance(
                      taskWithInstance.instance.id!,
                    );
                    Navigator.pop(context);
                    setState(() {});
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  String _getTaskTypeString(String type) {
    switch (type) {
      case 'once':
        return 'One-time';
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      default:
        return type;
    }
  }

  Widget _getPriorityIcon(int priority) {
    IconData iconData;
    Color color;

    switch (priority) {
      case 1:
        iconData = Icons.flag;
        color = Colors.red;
        break;
      case 2:
        iconData = Icons.flag;
        color = Colors.orange;
        break;
      case 3:
        iconData = Icons.flag;
        color = Colors.green;
        break;
      default:
        iconData = Icons.flag;
        color = Colors.grey;
    }

    return Icon(iconData, color: color);
  }
}

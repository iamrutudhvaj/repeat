import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/task.dart';
import '../services/database_helper.dart';

class EditTaskPage extends StatefulWidget {
  final int taskId;

  const EditTaskPage({super.key, required this.taskId});

  @override
  State<EditTaskPage> createState() => _EditTaskPageState();
}

class _EditTaskPageState extends State<EditTaskPage> {
  final _formKey = GlobalKey<FormState>();
  final _dbHelper = DatabaseHelper();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _taskType = 'once';
  DateTime _dueDate = DateTime.now();
  int _dayOfWeek = DateTime.now().weekday;
  int _dayOfMonth = DateTime.now().day;
  int _priority = 2;
  bool _isActive = true;

  bool _isLoading = true;
  Task? _task;

  final List<String> _taskTypes = ['once', 'daily', 'weekly', 'monthly'];
  final List<String> _weekDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    _loadTask();
  }

  Future<void> _loadTask() async {
    _task = await _dbHelper.getTask(widget.taskId);

    _titleController.text = _task!.title;
    _descriptionController.text = _task!.description ?? '';
    _taskType = _task!.taskType;
    _priority = _task!.priority;
    _isActive = _task!.isActive;

    if (_task!.dueDate != null) {
      _dueDate = DateTime.parse(_task!.dueDate!);
    }

    if (_task!.dayOfWeek != null) {
      _dayOfWeek = _task!.dayOfWeek!;
    }

    if (_task!.dayOfMonth != null) {
      _dayOfMonth = _task!.dayOfMonth!;
    }

    setState(() {
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Edit Task'),
        actions: [
          IconButton(icon: Icon(Icons.delete), onPressed: _confirmDelete),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Task Title',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter a title';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: 'Description (optional)',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Task Type',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _taskType,
                      decoration: InputDecoration(border: OutlineInputBorder()),
                      items: _taskTypes.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(_getTaskTypeDisplay(type)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _taskType = value!;
                        });
                      },
                    ),
                    SizedBox(height: 16),

                    // Conditional fields based on task type
                    if (_taskType == 'once') _buildDatePicker(),

                    if (_taskType == 'weekly') _buildWeekDayPicker(),

                    if (_taskType == 'monthly') _buildMonthDayPicker(),

                    SizedBox(height: 16),
                    Text(
                      'Priority',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      value: _priority,
                      decoration: InputDecoration(border: OutlineInputBorder()),
                      items: [
                        DropdownMenuItem(value: 1, child: Text('High')),
                        DropdownMenuItem(value: 2, child: Text('Medium')),
                        DropdownMenuItem(value: 3, child: Text('Low')),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _priority = value!;
                        });
                      },
                    ),
                    SizedBox(height: 16),
                    SwitchListTile(
                      title: Text('Active'),
                      value: _isActive,
                      onChanged: (value) {
                        setState(() {
                          _isActive = value;
                        });
                      },
                    ),
                    SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _updateTask,
                        child: Text('Update Task'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildDatePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Due Date',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        InkWell(
          onTap: () => _selectDate(context),
          child: InputDecorator(
            decoration: InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(DateFormat.yMMMd().format(_dueDate)),
                Icon(Icons.calendar_today),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeekDayPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Day of Week',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        DropdownButtonFormField<int>(
          value: _dayOfWeek,
          decoration: InputDecoration(border: OutlineInputBorder()),
          items: List.generate(7, (index) {
            return DropdownMenuItem(
              value: index + 1,
              child: Text(_weekDays[index]),
            );
          }),
          onChanged: (value) {
            setState(() {
              _dayOfWeek = value!;
            });
          },
        ),
      ],
    );
  }

  Widget _buildMonthDayPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Day of Month',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        DropdownButtonFormField<int>(
          value: _dayOfMonth,
          decoration: InputDecoration(border: OutlineInputBorder()),
          items: List.generate(31, (index) {
            return DropdownMenuItem(
              value: index + 1,
              child: Text('${index + 1}'),
            );
          }),
          onChanged: (value) {
            setState(() {
              _dayOfMonth = value!;
            });
          },
        ),
      ],
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );

    if (picked != null && picked != _dueDate) {
      setState(() {
        _dueDate = picked;
      });
    }
  }

  void _updateTask() async {
    if (_formKey.currentState!.validate()) {
      final task = Task(
        id: widget.taskId,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        taskType: _taskType,
        createdAt: _task!.createdAt,
        dueDate: _taskType == 'once'
            ? DateFormat('yyyy-MM-dd').format(_dueDate)
            : null,
        dayOfWeek: _taskType == 'weekly' ? _dayOfWeek : null,
        dayOfMonth: _taskType == 'monthly' ? _dayOfMonth : null,
        priority: _priority,
        isActive: _isActive,
        color: _task!.color,
      );

      await _dbHelper.updateTask(task);
      Navigator.pop(context);
    }
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Task'),
        content: Text('Are you sure you want to delete this task?'),
        actions: [
          TextButton(
            child: Text('Cancel'),
            onPressed: () => Navigator.pop(context),
          ),
          TextButton(
            child: Text('Delete'),
            onPressed: () async {
              await _dbHelper.deleteTask(widget.taskId);
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Go back to previous screen
            },
          ),
        ],
      ),
    );
  }

  String _getTaskTypeDisplay(String type) {
    switch (type) {
      case 'once':
        return 'One-time Task';
      case 'daily':
        return 'Daily Task';
      case 'weekly':
        return 'Weekly Task';
      case 'monthly':
        return 'Monthly Task';
      default:
        return type;
    }
  }
}

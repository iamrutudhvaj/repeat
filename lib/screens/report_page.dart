import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/task_with_instance.dart';
import '../services/database_helper.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Filter parameters
  DateTime _startDate = DateTime.now().subtract(Duration(days: 30));
  DateTime _endDate = DateTime.now();
  String? _selectedTaskType;
  bool? _isCompleted;

  List<TaskWithInstance> _filteredTasks = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Task Reports'),
        actions: [
          IconButton(
            icon: Icon(Icons.picture_as_pdf),
            tooltip: 'Export to PDF',
            onPressed: () => _exportToPdf(context),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterSection(),
          Divider(),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator())
                : _filteredTasks.isEmpty
                ? Center(child: Text('No tasks match the filter criteria'))
                : _buildReportContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildIndividualTaskProgressSection() {
    // Skip if we're only looking at one-time tasks
    if (_selectedTaskType == 'once') {
      return SizedBox.shrink();
    }

    // Group tasks by type and title
    Map<String, Map<String, Map<String, dynamic>>> taskGroups = {
      'daily': {},
      'weekly': {},
      'monthly': {},
    };

    // Process tasks and group them
    for (var taskWithInstance in _filteredTasks) {
      String type = taskWithInstance.task.taskType;
      if (type == 'once' || !taskGroups.containsKey(type)) continue;

      String taskId = taskWithInstance.task.id.toString();
      String taskTitle = taskWithInstance.task.title;

      // Initialize task stats if not already tracked
      if (!taskGroups[type]!.containsKey(taskId)) {
        taskGroups[type]![taskId] = {
          'title': taskTitle,
          'total': 0,
          'completed': 0,
        };
      }

      // Update task stats
      taskGroups[type]![taskId]!['total'] =
          taskGroups[type]![taskId]!['total'] + 1;
      if (taskWithInstance.instance.isCompleted) {
        taskGroups[type]![taskId]!['completed'] =
            taskGroups[type]![taskId]!['completed'] + 1;
      }
    }

    // Build sections for each task type
    List<Widget> typeSections = [];

    void buildTypeSection(String type, String typeLabel) {
      // Skip if this type has no tasks or we're filtering to a different type
      if (taskGroups[type]!.isEmpty ||
          (_selectedTaskType != null &&
              _selectedTaskType != type &&
              _selectedTaskType != 'all')) {
        return;
      }

      List<Widget> taskProgressBars = [];

      // Sort tasks alphabetically by title
      List<MapEntry<String, Map<String, dynamic>>> sortedTasks =
          taskGroups[type]!.entries.toList()
            ..sort((a, b) => a.value['title'].compareTo(b.value['title']));

      // Create progress bar for each task
      for (var entry in sortedTasks) {
        Map<String, dynamic> stats = entry.value;

        double percentage = stats['total'] > 0
            ? (stats['completed'] / stats['total']) * 100
            : 0;

        taskProgressBars.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stats['title'],
                  style: TextStyle(fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 6),
                LinearProgressIndicator(
                  value: percentage / 100,
                  minHeight: 8,
                  backgroundColor: Colors.grey[300],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    percentage > 66
                        ? Colors.green
                        : (percentage > 33 ? Colors.orange : Colors.red),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '${stats['completed']} of ${stats['total']} completed (${percentage.toStringAsFixed(1)}%)',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        );
      }

      if (taskProgressBars.isNotEmpty) {
        typeSections.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  typeLabel,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Divider(),
              ...taskProgressBars,
              SizedBox(height: 16),
            ],
          ),
        );
      }
    }

    // Build sections for each type
    buildTypeSection('daily', 'Daily Tasks');
    buildTypeSection('weekly', 'Weekly Tasks');
    buildTypeSection('monthly', 'Monthly Tasks');

    // If no applicable tasks to show, return empty widget
    if (typeSections.isEmpty) {
      return SizedBox.shrink();
    }

    return Card(
      elevation: 4,
      margin: EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Individual Task Completion',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            ...typeSections,
          ],
        ),
      ),
    );
  }

  Widget _buildTypeCompletionProgressSection() {
    // Skip if we're only looking at one-time tasks
    if (_selectedTaskType == 'once') {
      return SizedBox.shrink();
    }

    // Calculate completion rates by type
    Map<String, Map<String, int>> typeStats = {
      'daily': {'total': 0, 'completed': 0},
      'weekly': {'total': 0, 'completed': 0},
      'monthly': {'total': 0, 'completed': 0},
    };

    // Collect stats for each task type
    for (var taskWithInstance in _filteredTasks) {
      String type = taskWithInstance.task.taskType;
      if (type != 'once' && typeStats.containsKey(type)) {
        typeStats[type]!['total'] = (typeStats[type]!['total'] ?? 0) + 1;
        if (taskWithInstance.instance.isCompleted) {
          typeStats[type]!['completed'] =
              (typeStats[type]!['completed'] ?? 0) + 1;
        }
      }
    }

    // Generate progress bars for relevant types
    List<Widget> progressBars = [];

    void addProgressBarIfNeeded(String type, String label) {
      // Skip if this type has no tasks or we're filtering to a different type
      if (typeStats[type]!['total'] == 0 ||
          (_selectedTaskType != null &&
              _selectedTaskType != type &&
              _selectedTaskType != 'all')) {
        return;
      }

      double percentage = typeStats[type]!['total']! > 0
          ? (typeStats[type]!['completed']! / typeStats[type]!['total']!) * 100
          : 0;

      progressBars.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: TextStyle(fontWeight: FontWeight.w500)),
                  Text('${percentage.toStringAsFixed(1)}%'),
                ],
              ),
              SizedBox(height: 6),
              LinearProgressIndicator(
                value: percentage / 100,
                minHeight: 10,
                backgroundColor: Colors.grey[300],
                valueColor: AlwaysStoppedAnimation<Color>(
                  percentage > 66
                      ? Colors.green
                      : (percentage > 33 ? Colors.orange : Colors.red),
                ),
              ),
              SizedBox(height: 4),
              Text(
                '${typeStats[type]!['completed']} of ${typeStats[type]!['total']} tasks completed',
                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
              ),
            ],
          ),
        ),
      );
    }

    // Add progress bars for each type
    addProgressBarIfNeeded('daily', 'Daily Tasks');
    addProgressBarIfNeeded('weekly', 'Weekly Tasks');
    addProgressBarIfNeeded('monthly', 'Monthly Tasks');

    // If no applicable types to show, return empty widget
    if (progressBars.isEmpty) {
      return SizedBox.shrink();
    }

    return Card(
      elevation: 4,
      margin: EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Task Completion by Type',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            ...progressBars,
          ],
        ),
      ),
    );
  }

  Widget _buildFilterSection() {
    return Padding(
      padding: EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filter Options',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _selectDate(context, isStart: true),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Start Date',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: Text(DateFormat.yMMMd().format(_startDate)),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () => _selectDate(context, isStart: false),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'End Date',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    child: Text(DateFormat.yMMMd().format(_endDate)),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  value: _selectedTaskType,
                  decoration: InputDecoration(
                    labelText: 'Task Type',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Types'),
                    ),
                    ...['once', 'daily', 'weekly', 'monthly'].map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(_getTaskTypeDisplay(type)),
                      );
                    }),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedTaskType = value;
                    });
                  },
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<bool?>(
                  value: _isCompleted,
                  decoration: InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    DropdownMenuItem<bool?>(
                      value: null,
                      child: Text('All Status'),
                    ),
                    DropdownMenuItem<bool?>(
                      value: true,
                      child: Text('Completed'),
                    ),
                    DropdownMenuItem<bool?>(
                      value: false,
                      child: Text('Pending'),
                    ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _isCompleted = value;
                    });
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applyFilters,
              child: Text('Apply Filters'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportContent() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSummarySection(),
            SizedBox(height: 24),
            _buildCompletionChart(),
            SizedBox(height: 24),
            _buildTypeCompletionProgressSection(),
            SizedBox(height: 24),
            _buildIndividualTaskProgressSection(),
            SizedBox(height: 24),
            _buildTaskList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSummarySection() {
    int totalTasks = _filteredTasks.length;
    int completedTasks = _filteredTasks
        .where((t) => t.instance.isCompleted)
        .length;
    double completionRate = totalTasks > 0
        ? (completedTasks / totalTasks) * 100
        : 0;

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Summary',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Total Tasks',
                  totalTasks.toString(),
                  Icons.list,
                ),
                _buildSummaryItem(
                  'Completed',
                  completedTasks.toString(),
                  Icons.check_circle,
                ),
                _buildSummaryItem(
                  'Completion Rate',
                  '${completionRate.toStringAsFixed(1)}%',
                  Icons.pie_chart,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 28, color: Theme.of(context).primaryColor),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 4),
        Text(label),
      ],
    );
  }

  Widget _buildCompletionChart() {
    Map<String, int> taskTypeCount = {'completed': 0, 'pending': 0};

    for (var task in _filteredTasks) {
      if (task.instance.isCompleted) {
        taskTypeCount['completed'] = (taskTypeCount['completed'] ?? 0) + 1;
      } else {
        taskTypeCount['pending'] = (taskTypeCount['pending'] ?? 0) + 1;
      }
    }

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Task Completion',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 0,
                  centerSpaceRadius: 40,
                  sections: [
                    PieChartSectionData(
                      color: Colors.green,
                      value: taskTypeCount['completed']!.toDouble(),
                      title: 'Completed',
                      radius: 50,
                      titleStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    PieChartSectionData(
                      color: Colors.red,
                      value: taskTypeCount['pending']!.toDouble(),
                      title: 'Pending',
                      radius: 50,
                      titleStyle: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Task List',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 16),
        ListView.builder(
          shrinkWrap: true,
          physics: NeverScrollableScrollPhysics(),
          itemCount: _filteredTasks.length,
          itemBuilder: (context, index) {
            final taskWithInstance = _filteredTasks[index];
            final task = taskWithInstance.task;
            final instance = taskWithInstance.instance;

            return Card(
              margin: EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  instance.isCompleted
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                  color: instance.isCompleted ? Colors.green : Colors.red,
                ),
                title: Text(task.title),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Type: ${_getTaskTypeDisplay(task.taskType)}'),
                    Text(
                      'Scheduled: ${DateFormat.yMMMd().format(DateTime.parse(instance.scheduledDate))}',
                    ),
                    if (instance.isCompleted && instance.completedAt != null)
                      Text(
                        'Completed: ${DateFormat.yMMMd().format(DateTime.parse(instance.completedAt!))}',
                      ),
                  ],
                ),
                isThreeLine: true,
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _selectDate(
    BuildContext context, {
    required bool isStart,
  }) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_startDate.isAfter(_endDate)) {
            _endDate = _startDate;
          }
        } else {
          _endDate = picked;
          if (_endDate.isBefore(_startDate)) {
            _startDate = _endDate;
          }
        }
      });
    }
  }

  Future<void> _applyFilters() async {
    setState(() {
      _isLoading = true;
    });

    String startDateStr = DateFormat('yyyy-MM-dd').format(_startDate);
    String endDateStr = DateFormat('yyyy-MM-dd').format(_endDate);

    _filteredTasks = await _dbHelper.getFilteredTasks(
      startDate: startDateStr,
      endDate: endDateStr,
      taskType: _selectedTaskType,
      isCompleted: _isCompleted,
    );

    setState(() {
      _isLoading = false;
    });
  }

  String _getTaskTypeDisplay(String type) {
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

  Future<void> _exportToPdf(BuildContext context) async {
    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return Center(
            child: AlertDialog(
              content: Row(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 20),
                  Text("Generating PDF..."),
                ],
              ),
            ),
          );
        },
      );

      // Create a PDF document
      final pdf = pw.Document();

      // Get summary data
      int totalTasks = _filteredTasks.length;
      int completedTasks = _filteredTasks
          .where((t) => t.instance.isCompleted)
          .length;
      double completionRate = totalTasks > 0
          ? (completedTasks / totalTasks) * 100
          : 0;

      // Add app logo or title page
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Center(
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    'Task Report',
                    style: pw.TextStyle(
                      fontSize: 28,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Text(
                    '${DateFormat.yMMMMd().format(_startDate)} - ${DateFormat.yMMMMd().format(_endDate)}',
                    style: pw.TextStyle(fontSize: 16),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Generated on ${DateFormat.yMMMMd().add_jm().format(DateTime.now())}',
                    style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                ],
              ),
            );
          },
        ),
      );

      // Add summary page
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Padding(
              padding: pw.EdgeInsets.all(20),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Summary',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _buildPdfSummaryItem(
                        'Total Tasks',
                        totalTasks.toString(),
                      ),
                      _buildPdfSummaryItem(
                        'Completed Tasks',
                        completedTasks.toString(),
                      ),
                      _buildPdfSummaryItem(
                        'Completion Rate',
                        '${completionRate.toStringAsFixed(1)}%',
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 40),

                  pw.Text(
                    'Task Status',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Row(
                    children: [
                      pw.Container(
                        width: 16,
                        height: 16,
                        color: PdfColors.green,
                      ),
                      pw.SizedBox(width: 8),
                      pw.Text('Completed ($completedTasks)'),
                      pw.SizedBox(width: 20),
                      pw.Container(width: 16, height: 16, color: PdfColors.red),
                      pw.SizedBox(width: 8),
                      pw.Text('Pending (${totalTasks - completedTasks})'),
                    ],
                  ),
                  pw.SizedBox(height: 40),

                  // Add task type breakdown if not filtering to one-time tasks
                  if (_selectedTaskType != 'once') _buildPdfTaskTypeBreakdown(),
                ],
              ),
            );
          },
        ),
      );

      // Add individual task progress section if not filtering to one-time tasks
      // Include this section for all recurring task types (including when All Types is selected)
      if (_selectedTaskType != 'once') {
        // Check if there are any recurring tasks to display
        bool hasRecurringTasks = _filteredTasks.any(
          (taskWithInstance) =>
              taskWithInstance.task.taskType != 'once' &&
              (taskWithInstance.task.taskType == 'daily' ||
                  taskWithInstance.task.taskType == 'weekly' ||
                  taskWithInstance.task.taskType == 'monthly'),
        );

        //   // Make sure we have recurring tasks before adding this section
        if (hasRecurringTasks) {
          pdf.addPage(
            pw.MultiPage(
              pageFormat: PdfPageFormat.a4,
              build: (pw.Context context) {
                return [
                  pw.Header(
                    level: 0,
                    child: pw.Text(
                      'Individual Task Completion',
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  _buildPdfIndividualTaskProgress(),
                ];
              },
            ),
          );
        }
      }

      // Add task list page
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return [
              pw.Header(
                level: 0,
                child: pw.Text(
                  'Task List',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              ..._filteredTasks.map((taskWithInstance) {
                final task = taskWithInstance.task;
                final instance = taskWithInstance.instance;

                return pw.Container(
                  margin: pw.EdgeInsets.only(bottom: 10),
                  padding: pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(5),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(
                        width: 15,
                        height: 15,
                        decoration: pw.BoxDecoration(
                          shape: pw.BoxShape.circle,
                          color: instance.isCompleted
                              ? PdfColors.green
                              : PdfColors.red,
                        ),
                      ),
                      pw.SizedBox(width: 10),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              task.title,
                              style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text(
                              'Type: ${_getTaskTypeDisplay(task.taskType)}',
                            ),
                            pw.Text(
                              'Scheduled: ${DateFormat.yMMMd().format(DateTime.parse(instance.scheduledDate))}',
                            ),
                            if (instance.isCompleted &&
                                instance.completedAt != null)
                              pw.Text(
                                'Completed: ${DateFormat.yMMMd().format(DateTime.parse(instance.completedAt!))}',
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ];
          },
        ),
      );

      // Save the PDF to a temporary file
      final output = await getTemporaryDirectory();
      final String dateTimeStr = DateFormat(
        'yyyyMMdd_HHmmss',
      ).format(DateTime.now());
      final String fileName = 'task_report_$dateTimeStr.pdf';
      final file = File('${output.path}/$fileName');

      await file.writeAsBytes(await pdf.save());

      // Close the loading dialog
      Navigator.pop(context);

      // Show success dialog with options
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('PDF Created'),
            content: Text('The report was successfully generated.'),
            actions: [
              TextButton(
                child: Text('Open'),
                onPressed: () {
                  Navigator.pop(context);
                  OpenFile.open(file.path);
                },
              ),
              TextButton(
                child: Text('Share'),
                onPressed: () {
                  Navigator.pop(context);
                  Share.shareXFiles([XFile(file.path)], text: 'Task Report');
                },
              ),
              TextButton(
                child: Text('Close'),
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
            ],
          );
        },
      );
    } catch (e) {
      // Close the loading dialog if open
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      // Show error dialog
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('Error'),
            content: Text('Failed to generate PDF: ${e.toString()}'),
            actions: [
              TextButton(
                child: Text('OK'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          );
        },
      );
    }
  }

  pw.Widget _buildPdfSummaryItem(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 5),
        pw.Text(label),
      ],
    );
  }

  pw.Widget _buildPdfIndividualTaskProgress() {
    // Group tasks by type and title
    Map<String, Map<String, Map<String, dynamic>>> taskGroups = {
      'daily': {},
      'weekly': {},
      'monthly': {},
    };

    // Process tasks and group them
    for (var taskWithInstance in _filteredTasks) {
      String type = taskWithInstance.task.taskType;
      if (type == 'once' || !taskGroups.containsKey(type)) continue;

      String taskId = taskWithInstance.task.id.toString();
      String taskTitle = taskWithInstance.task.title;

      // Initialize task stats if not already tracked
      if (!taskGroups[type]!.containsKey(taskId)) {
        taskGroups[type]![taskId] = {
          'title': taskTitle,
          'total': 0,
          'completed': 0,
        };
      }

      // Update task stats
      taskGroups[type]![taskId]!['total'] =
          taskGroups[type]![taskId]!['total'] + 1;
      if (taskWithInstance.instance.isCompleted) {
        taskGroups[type]![taskId]!['completed'] =
            taskGroups[type]![taskId]!['completed'] + 1;
      }
    }

    // Build sections for each task type
    List<pw.Widget> typeSections = [];

    void buildTypeSection(String type, String typeLabel) {
      // Skip if this type has no tasks or we're filtering to a different type
      // Allow showing this type if _selectedTaskType is null (All Types)
      if (taskGroups[type]!.isEmpty ||
          (_selectedTaskType != null &&
              _selectedTaskType != type &&
              _selectedTaskType != 'all')) {
        return;
      }

      List<pw.Widget> taskProgressBars = [];

      // Sort tasks alphabetically by title
      List<MapEntry<String, Map<String, dynamic>>> sortedTasks =
          taskGroups[type]!.entries.toList()
            ..sort((a, b) => a.value['title'].compareTo(b.value['title']));

      // Create progress bar for each task
      for (var entry in sortedTasks) {
        Map<String, dynamic> stats = entry.value;

        double percentage = stats['total'] > 0
            ? (stats['completed'] / stats['total']) * 100
            : 0;

        taskProgressBars.add(
          pw.Padding(
            padding: pw.EdgeInsets.only(bottom: 12.0),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                pw.Text(
                  stats['title'],
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 5),
                pw.Container(
                  height: 10,
                  child: pw.Stack(
                    children: [
                      pw.Container(
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey300,
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                        width: 470,
                        height: 10,
                      ),
                      pw.Container(
                        decoration: pw.BoxDecoration(
                          color: percentage > 66
                              ? PdfColors.green
                              : (percentage > 33
                                    ? PdfColors.orange
                                    : PdfColors.red),
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                        width: 470 * (percentage / 100),
                        height: 10,
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  '${stats['completed']} of ${stats['total']} completed (${percentage.toStringAsFixed(1)}%)',
                  style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
        );
      }

      if (taskProgressBars.isNotEmpty) {
        typeSections.add(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Padding(
                padding: pw.EdgeInsets.symmetric(vertical: 8.0),
                child: pw.Text(
                  typeLabel,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Divider(),
              ...taskProgressBars,
              pw.SizedBox(height: 10),
            ],
          ),
        );
      }
    }

    // Build sections for each type
    buildTypeSection('daily', 'Daily Tasks');
    buildTypeSection('weekly', 'Weekly Tasks');
    buildTypeSection('monthly', 'Monthly Tasks');

    // If no applicable tasks to show, return empty widget
    if (typeSections.isEmpty) {
      return pw.Container();
    }

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: typeSections,
    );
  }

  pw.Widget _buildPdfTaskTypeBreakdown() {
    // Calculate completion rates by type
    Map<String, Map<String, int>> typeStats = {
      'daily': {'total': 0, 'completed': 0},
      'weekly': {'total': 0, 'completed': 0},
      'monthly': {'total': 0, 'completed': 0},
    };

    // Collect stats for each task type
    for (var taskWithInstance in _filteredTasks) {
      String type = taskWithInstance.task.taskType;
      if (type != 'once' && typeStats.containsKey(type)) {
        typeStats[type]!['total'] = (typeStats[type]!['total'] ?? 0) + 1;
        if (taskWithInstance.instance.isCompleted) {
          typeStats[type]!['completed'] =
              (typeStats[type]!['completed'] ?? 0) + 1;
        }
      }
    }

    List<pw.Widget> progressBars = [];

    void addProgressBarIfNeeded(String type, String label) {
      // Skip if this type has no tasks or we're filtering to a different type
      if (typeStats[type]!['total'] == 0 ||
          (_selectedTaskType != null &&
              _selectedTaskType != type &&
              _selectedTaskType != 'all')) {
        return;
      }

      double percentage = typeStats[type]!['total']! > 0
          ? (typeStats[type]!['completed']! / typeStats[type]!['total']!) * 100
          : 0;

      progressBars.add(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  label,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text('${percentage.toStringAsFixed(1)}%'),
              ],
            ),
            pw.SizedBox(height: 5),
            pw.Container(
              height: 10,
              child: pw.Stack(
                children: [
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey300,
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    width: 200,
                    height: 10,
                  ),
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      color: percentage > 66
                          ? PdfColors.green
                          : (percentage > 33
                                ? PdfColors.orange
                                : PdfColors.red),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    width: 200 * (percentage / 100),
                    height: 10,
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              '${typeStats[type]!['completed']} of ${typeStats[type]!['total']} tasks completed',
              style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 10),
          ],
        ),
      );
    }

    // Add progress bars for each type
    addProgressBarIfNeeded('daily', 'Daily Tasks');
    addProgressBarIfNeeded('weekly', 'Weekly Tasks');
    addProgressBarIfNeeded('monthly', 'Monthly Tasks');

    // If no applicable types to show, return empty widget
    if (progressBars.isEmpty) {
      return pw.Container();
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Task Completion by Type',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 10),
        ...progressBars,
      ],
    );
  }
}

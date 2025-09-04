class Task {
  int? id;
  String title;
  String? description;
  String taskType; // 'once', 'daily', 'weekly', 'monthly'
  String createdAt;
  String? dueDate;
  int? dayOfWeek;
  int? dayOfMonth;
  bool isActive;
  int priority;
  String? color;

  Task({
    this.id,
    required this.title,
    this.description,
    required this.taskType,
    required this.createdAt,
    this.dueDate,
    this.dayOfWeek,
    this.dayOfMonth,
    this.isActive = true,
    this.priority = 2,
    this.color,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'task_type': taskType,
      'created_at': createdAt,
      'due_date': dueDate,
      'day_of_week': dayOfWeek,
      'day_of_month': dayOfMonth,
      'is_active': isActive ? 1 : 0,
      'priority': priority,
      'color': color,
    };
  }

  factory Task.fromMap(Map<String, dynamic> map) {
    return Task(
      id: map['id'],
      title: map['title'],
      description: map['description'],
      taskType: map['task_type'],
      createdAt: map['created_at'],
      dueDate: map['due_date'],
      dayOfWeek: map['day_of_week'],
      dayOfMonth: map['day_of_month'],
      isActive: map['is_active'] == 1,
      priority: map['priority'] ?? 2,
      color: map['color'],
    );
  }
}

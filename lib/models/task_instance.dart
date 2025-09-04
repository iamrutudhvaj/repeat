class TaskInstance {
  int? id;
  int taskId;
  String scheduledDate;
  bool isCompleted;
  String? completedAt;
  String? notes;

  TaskInstance({
    this.id,
    required this.taskId,
    required this.scheduledDate,
    this.isCompleted = false,
    this.completedAt,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'task_id': taskId,
      'scheduled_date': scheduledDate,
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt,
      'notes': notes,
    };
  }

  factory TaskInstance.fromMap(Map<String, dynamic> map) {
    return TaskInstance(
      id: map['id'],
      taskId: map['task_id'],
      scheduledDate: map['scheduled_date'],
      isCompleted: map['is_completed'] == 1,
      completedAt: map['completed_at'],
      notes: map['notes'],
    );
  }
}

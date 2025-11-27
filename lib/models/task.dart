// lib/models/task.dart
class Task {
  final String id;
  final String title;
  final String description;
  final DateTime? dueDate;

  Task({required this.id, required this.title, required this.description, this.dueDate});

  factory Task.fromMap(Map<String, dynamic> m) {
    return Task(
      id: m['id']?.toString() ?? '',
      title: m['title'] ?? '',
      description: m['description'] ?? '',
      dueDate: m['due_date'] != null ? DateTime.tryParse(m['due_date'].toString()) : null,
    );
  }
}

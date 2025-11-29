class Task {
  final String id;
  final String userId;
  final String title;
  final String? description;

  final DateTime? plannedAt;
  final DateTime? dueAt;

  final bool completed;
  final int points;

  final DateTime? createdAt;
  final DateTime? updatedAt; // <-- IMPORTANT

  Task({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    this.plannedAt,
    this.dueAt,
    this.completed = false,
    this.points = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    DateTime? parseTs(dynamic v) {
      if (v == null) return null;
      if (v is String) return DateTime.parse(v).toLocal();
      if (v is DateTime) return v.toLocal();
      return null;
    }

    return Task(
      id: json['id'] ?? '',
      userId: json['user_id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'],
      plannedAt: parseTs(json['planned_at']),
      dueAt: parseTs(json['due_at']),
      completed: json['completed'] == true || json['status'] == 'done',
      points: json['points'] is int ? json['points'] : int.tryParse('${json['points']}') ?? 0,
      createdAt: parseTs(json['created_at']),
      updatedAt: parseTs(json['updated_at']), // <-- REQUIRED
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'description': description,
      'planned_at': plannedAt?.toUtc().toIso8601String(),
      'due_at': dueAt?.toUtc().toIso8601String(),
      'completed': completed,
      'points': points,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }
}

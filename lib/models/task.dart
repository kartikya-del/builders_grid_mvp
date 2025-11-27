// lib/models/task.dart
import 'package:meta/meta.dart';

@immutable
class Task {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String status; // todo | in_progress | done | skipped
  final DateTime? dueAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool completed;
  final int points;
  final Map<String, dynamic> metadata;

  const Task({
    required this.id,
    required this.userId,
    required this.title,
    this.description,
    required this.status,
    this.dueAt,
    required this.createdAt,
    required this.updatedAt,
    required this.completed,
    required this.points,
    required this.metadata,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      status: json['status'] as String? ?? 'todo',
      dueAt: json['due_at'] != null ? DateTime.parse(json['due_at'] as String) : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      completed: json['completed'] as bool? ?? false,
      points: (json['points'] as int?) ?? 0,
      metadata: (json['metadata'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{},
    );
  }

  Map<String, dynamic> toJsonForInsert() {
    return {
      'title': title,
      'description': description,
      'status': status,
      'due_at': dueAt?.toUtc().toIso8601String(),
      'completed': completed,
      'points': points,
      'metadata': metadata,
    };
  }

  Task copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    String? status,
    DateTime? dueAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? completed,
    int? points,
    Map<String, dynamic>? metadata,
  }) {
    return Task(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      dueAt: dueAt ?? this.dueAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      completed: completed ?? this.completed,
      points: points ?? this.points,
      metadata: metadata ?? this.metadata,
    );
  }
}

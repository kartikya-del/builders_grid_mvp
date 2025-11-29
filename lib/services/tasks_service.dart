// lib/services/tasks_service.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/task.dart';

class TasksService {
  final SupabaseClient supabase = Supabase.instance.client;
  final String table = 'tasks';

  // Create a task
   // Create a task
  Future<Task> createTask({
    required String title,
    String? description,
    DateTime? plannedAt,   // <--- new
    DateTime? dueAt,
    int points = 0,
  }) async {
    final user = supabase.auth.currentUser;

    // DEBUG — check whether user is logged in
    print('DEBUG USER: ${user?.id}');

    // Build payload BEFORE insert
    final payload = {
      'user_id': user?.id,
      'title': title,
      'description': description,
      // include planned_at and due_at (nullable)
      'planned_at': plannedAt?.toUtc().toIso8601String(),
      'due_at': dueAt?.toUtc().toIso8601String(),
      'points': points,
    };

    print('DEBUG PAYLOAD: $payload');

    if (user?.id == null) {
      throw Exception('Not authenticated — cannot create task');
    }

    final res = await supabase
        .from(table)
        .insert(payload)
        .select()
        .single();

    if (res == null) throw Exception('Failed to create task (null response)');

    return Task.fromJson(Map<String, dynamic>.from(res as Map));
  }

  // Fetch list of tasks for the current user
  Future<List<Task>> fetchTasks({
    String? status,
    int limit = 100,
    int offset = 0,
  }) async {
    final user = supabase.auth.currentUser;
    if (user == null) throw Exception('Not authenticated');

    // Chain query builders — avoid assigning to a variable and reassigning
    final query = supabase.from(table).select();

    // apply filters by chaining
    final filtered = (status != null)
        ? query.eq('user_id', user.id).eq('status', status).range(offset, offset + limit - 1)
        : query.eq('user_id', user.id).range(offset, offset + limit - 1);

    final res = await filtered;

    if (res is List) {
      return res.map((r) => Task.fromJson(Map<String, dynamic>.from(r as Map))).toList();
    } else {
      throw Exception('Unexpected response format when fetching tasks: $res');
    }
  }

  // Realtime stream of tasks for current user (requires real-time enabled)
  Stream<List<Task>> watchTasks() {
    final user = supabase.auth.currentUser;
    if (user == null) return Stream.value(<Task>[]);

    final stream = supabase
        .from('tasks')
        .stream(primaryKey: ['id'])
        .eq('user_id', user.id);

    return stream.map((rows) {
      return (rows as List<dynamic>)
          .map((r) => Task.fromJson(Map<String, dynamic>.from(r as Map)))
          .toList();
    });
  }

  // Update a task
  Future<Task> updateTask(
    String id, {
    String? title,
    String? description,
    String? status,
    DateTime? dueAt,
    bool? completed,
    int? points,
    Map<String, dynamic>? metadata,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (status != null) updates['status'] = status;
    if (dueAt != null) updates['due_at'] = dueAt.toUtc().toIso8601String();
    if (completed != null) updates['completed'] = completed;
    if (points != null) updates['points'] = points;
    if (metadata != null) updates['metadata'] = metadata;

    if (updates.isEmpty) throw Exception('Nothing to update');

    final res = await supabase
        .from(table)
        .update(updates)
        .eq('id', id)
        .select()
        .single();

    if (res == null) throw Exception('Failed to update task (null response)');
    return Task.fromJson(Map<String, dynamic>.from(res as Map));
  }

  // Delete a task
  Future<void> deleteTask(String id) async {
    await supabase.from(table).delete().eq('id', id);
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:supabase/supabase.dart' show OAuthProvider;

class SupabaseService {
  final client = Supabase.instance.client;

  // ---------------------------------------------------------------------------
  // AUTH
  // ---------------------------------------------------------------------------

 Future<void> signInWithGoogle() async {
  await Supabase.instance.client.auth.signInWithOAuth(
    OAuthProvider.google,
  );

}


  Future<void> signOut() async {
    await client.auth.signOut();
  }

  String? currentUserId() {
    return client.auth.currentUser?.id;
  }

  // ---------------------------------------------------------------------------
  // FETCH TASKS
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> fetchTasksForDate(String yyyymmdd) async {
    try {
      final res = await client
          .from('tasks')
          .select()
          .eq('date', yyyymmdd)
          .order('due_date', ascending: true);

      if (res == null) return [];
      final list = res as List<dynamic>;
      return list.map((e) => (e as Map<String, dynamic>)).toList();
    } catch (e) {
      print("fetchTasksForDate error: $e");
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchUpcomingTasks(
      DateTime fromInclusive, DateTime toInclusive) async {
    try {
      final fromIso = fromInclusive.toUtc().toIso8601String();
      final toIso = toInclusive.toUtc().toIso8601String();

      final res = await client
          .from('tasks')
          .select()
          .gte('due_date', fromIso)
          .lte('due_date', toIso)
          .order('due_date', ascending: true);

      if (res == null) return [];
      final list = res as List<dynamic>;
      return list.map((e) => (e as Map<String, dynamic>)).toList();
    } catch (e) {
      print("fetchUpcomingTasks error: $e");
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchOverdueTasks(DateTime today) async {
    try {
      final todayIso = today.toUtc().toIso8601String();

      final res = await client
          .from('tasks')
          .select()
          .lt('due_date', todayIso)
          .order('due_date', ascending: false);

      if (res == null) return [];
      final list = res as List<dynamic>;
      return list.map((e) => (e as Map<String, dynamic>)).toList();
    } catch (e) {
      print("fetchOverdueTasks error: $e");
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // CREATE TASK
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>?> createTask({
    required String title,
    String? description,
    DateTime? plannedDate,
    DateTime? due,
  }) async {
    try {
      final owner = currentUserId();

      final planned = plannedDate != null
          ? plannedDate.toIso8601String().split('T').first
          : DateTime.now().toIso8601String().split('T').first;

      final payload = {
        'title': title,
        'description': description,
        'owner': owner,
        'date': planned,
        'due_date': due?.toUtc().toIso8601String(),
      };

      final res = await client.from('tasks').insert(payload).select().single();
      return res as Map<String, dynamic>?;
    } catch (e) {
      print("createTask error: $e");
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // LOGS
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>?> createLog(
      Map<String, dynamic> payload) async {
    try {
      final actor = currentUserId();
      if (actor != null && !payload.containsKey('actor')) {
        payload['actor'] = actor;
      }

      // scoring
      if (!payload.containsKey('score')) {
        final status = (payload['status'] ?? '').toString().toLowerCase();

        int score = 0;
        if (status == 'completed') {
          score = payload['proof_url'] != null ? 10 : 5;
        } else if (status == 'skipped') {
          score = 0;
        } else if (status == 'text') {
          score = 5;
        }

        payload['score'] = score;
      }

      final res = await client.from('logs').insert(payload).select().single();
      return res as Map<String, dynamic>?;
    } catch (e) {
      print("createLog error: $e");
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchTodayTasks() async {
    final todayStr = DateTime.now().toIso8601String().split('T').first;
    return fetchTasksForDate(todayStr);
  }

  Future<List<Map<String, dynamic>>> fetchLogs({
    String? forTaskId,
    int limit = 100,
  }) async {
    try {
      var query = client.from('logs').select();

      if (forTaskId != null) {
        query = query.eq('task_id', forTaskId);
      }

      final res =
          await query.order('created_at', ascending: false).limit(limit);

      if (res == null) return [];
      final list = res as List<dynamic>;
      return list.map((e) => (e as Map<String, dynamic>)).toList();
    } catch (e) {
      print("fetchLogs error: $e");
      return [];
    }
  }

  Future<Map<String, dynamic>> fetchMetrics() async {
    try {
      final user = currentUserId();
      if (user == null) return {'completed': 0, 'skipped': 0};

      final completed = await client
          .from('logs')
          .select()
          .eq('actor', user)
          .eq('status', 'completed');

      final skipped = await client
          .from('logs')
          .select()
          .eq('actor', user)
          .eq('status', 'skipped');

      return {
        'completed': (completed as List).length,
        'skipped': (skipped as List).length,
      };
    } catch (e) {
      print("fetchMetrics error: $e");
      return {'completed': 0, 'skipped': 0};
    }
  }
}

// lib/screens/logs_screen.dart
import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({Key? key}) : super(key: key);

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  bool loading = true;
  List<Map<String, dynamic>> logs = [];

  final supabaseService = SupabaseService(); // ✅ instance

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);

    final fetched = await supabaseService.fetchLogs(limit: 200);

    logs = fetched;

    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : logs.isEmpty
              ? const Center(child: Text('No logs yet. Complete tasks to create logs.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: logs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final l = logs[i];

                    final createdAt = (l['created_at'] ?? '').toString();
                    final status = (l['status'] ?? '').toString();
                    final title = l['task_title'] ?? 'Task'; // fallback
                    final proofUrl = l['proof_url'];

                    return Card(
                      child: ListTile(
                        leading: proofUrl != null
                            ? Image.network(
                                proofUrl,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                              )
                            : const Icon(Icons.image_not_supported, size: 40),
                        title: Text(title),
                        subtitle: Text('$status • $createdAt'),
                      ),
                    );
                  },
                ),
    );
  }
}

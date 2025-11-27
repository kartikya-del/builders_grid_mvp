// lib/screens/tasks_screen.dart
import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/cloudinary_service.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({Key? key}) : super(key: key);

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool loading = true;

  List<Map<String, dynamic>> todayTasks = [];
  List<Map<String, dynamic>> upcomingTasks = [];
  List<Map<String, dynamic>> overdueTasks = [];

  final supabaseService = SupabaseService();   // ✅ FIX: instance service

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);

    final today = DateTime.now();
    final todayStr = today.toIso8601String().split('T').first;

    todayTasks = await supabaseService.fetchTasksForDate(todayStr);

    final from = today;
    final to = today.add(const Duration(days: 14));

    upcomingTasks = await supabaseService.fetchUpcomingTasks(from, to);

    overdueTasks = await supabaseService.fetchOverdueTasks(today);

    setState(() => loading = false);
  }

  Future<void> _openCreate() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _CreateTaskScreen()));
    await _loadAll();
  }

  Future<void> _markDone(Map<String, dynamic> task) async {
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _DoneDialog(),
    );

    if (res == null) return;

    if (res['action'] == 'upload') {
      final url = await CloudinaryService.uploadImage();
      final created = await supabaseService.createLog({
        'task_id': task['id'],
        'proof_url': url,
        'status': 'completed',
      });

      if (created != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked completed')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to save log')));
      }
    } else {
      final created = await supabaseService.createLog({
        'task_id': task['id'],
        'proof_url': null,
        'status': 'skipped',
      });

      if (created != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked skipped')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to save log')));
      }
    }

    await _loadAll();
  }

  Widget _buildList(List<Map<String, dynamic>> list) {
    if (list.isEmpty) return const Center(child: Text('No tasks'));

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final t = list[i];
        final due = t['due_date'];
        final dueStr = due != null ? due.toString().split('T').first : 'No due date';

        return Card(
          child: ListTile(
            title: Text(t['title'] ?? ''),
            subtitle: Text('${t['description'] ?? ''}\nDue: $dueStr'),
            isThreeLine: true,
            trailing: ElevatedButton(
              onPressed: () => _markDone(t),
              child: const Text('Mark Done'),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daily Tasks'),
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Today'),
              Tab(text: 'Upcoming'),
              Tab(text: 'Overdue'),
            ],
          ),
          actions: [
            IconButton(onPressed: _loadAll, icon: const Icon(Icons.refresh)),
          ],
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildList(todayTasks),
                  _buildList(upcomingTasks),
                  _buildList(overdueTasks),
                ],
              ),
        floatingActionButton: FloatingActionButton(
          onPressed: _openCreate,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

// Done dialog unchanged
class _DoneDialog extends StatelessWidget {
  const _DoneDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark task'),
      content: const Text('Choose how you want to mark this task. Upload a photo or skip.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, {'action': 'skip'}), child: const Text('Skip')),
        ElevatedButton(onPressed: () => Navigator.pop(context, {'action': 'upload'}), child: const Text('Upload Photo')),
      ],
    );
  }
}

// CreateTask screen with planned date + due date
class _CreateTaskScreen extends StatefulWidget {
  const _CreateTaskScreen({Key? key}) : super(key: key);

  @override
  State<_CreateTaskScreen> createState() => __CreateTaskScreenState();
}

class __CreateTaskScreenState extends State<_CreateTaskScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  DateTime? _planned;
  DateTime? _due;
  bool _saving = false;

  final supabaseService = SupabaseService(); // INSTANCE FIX

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickPlanned() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _planned ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _planned = d);
  }

  Future<void> _pickDue() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _due = d);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Title required')));
      return;
    }

    setState(() => _saving = true);

    final created = await supabaseService.createTask(
      title: title,
      description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      plannedDate: _planned,
      due: _due,
    );

    setState(() => _saving = false);

    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to create task')));
      return;
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Task')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 8),
            TextField(controller: _desc, decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(_planned == null ? 'Planned: today' : 'Planned: ${_planned!.toLocal().toString().split(' ')[0]}'),
                const Spacer(),
                TextButton(onPressed: _pickPlanned, child: const Text('Set Planned')),
              ],
            ),
            Row(
              children: [
                Text(_due == null ? 'Due: none' : 'Due: ${_due!.toLocal().toString().split(' ')[0]}'),
                const Spacer(),
                TextButton(onPressed: _pickDue, child: const Text('Set Due')),
              ],
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving ? const CircularProgressIndicator() : const Text('Save'),
              ),
            )
          ],
        ),
      ),
    );
  }
}

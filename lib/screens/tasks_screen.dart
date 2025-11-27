// lib/screens/tasks_screen.dart
import 'package:flutter/material.dart';
import '../services/tasks_service.dart';
import '../models/task.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({Key? key}) : super(key: key);

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool loading = true;

  List<Task> todayTasks = [];
  List<Task> upcomingTasks = [];
  List<Task> overdueTasks = [];

  final tasksService = TasksService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);

    try {
      // fetch all tasks for current user (then split client-side)
      final all = await tasksService.fetchTasks(limit: 1000);

      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final todayEnd = todayStart.add(const Duration(days: 1));

      todayTasks = all.where((t) {
        if (t.dueAt == null) return false;
        return t.dueAt!.isAfter(todayStart) && t.dueAt!.isBefore(todayEnd);
      }).toList();

      upcomingTasks = all.where((t) {
        if (t.dueAt == null) return false;
        return t.dueAt!.isAfter(todayEnd) && t.dueAt!.isBefore(now.add(const Duration(days: 14)));
      }).toList();

      overdueTasks = all.where((t) {
        if (t.dueAt == null) return false;
        return t.dueAt!.isBefore(todayStart) && !t.completed;
      }).toList();
    } catch (e) {
      // show error and keep lists empty
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load tasks: $e')));
      todayTasks = [];
      upcomingTasks = [];
      overdueTasks = [];
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _openCreate() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _CreateTaskScreen()));
    await _loadAll();
  }

  Future<void> _markDone(Task task) async {
    final res = await showDialog<String?>(
      context: context,
      builder: (_) => const _DoneDialog(),
    );

    if (res == null) return;

    try {
      if (res == 'upload') {
        // Placeholder: we don't have Cloudinary wiring in this step.
        // Mark completed without proof for now.
        await tasksService.updateTask(task.id, completed: true, status: 'done');
      } else {
        await tasksService.updateTask(task.id, completed: true, status: 'skipped');
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked completed')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to mark: $e')));
    }

    await _loadAll();
  }

  Widget _buildList(List<Task> list) {
    if (list.isEmpty) return const Center(child: Text('No tasks'));

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final t = list[i];
        final due = t.dueAt;
        final dueStr = due != null ? due.toLocal().toString().split(' ')[0] : 'No due date';

        return Card(
          child: ListTile(
            title: Text(t.title),
            subtitle: Text('${t.description ?? ''}\nDue: $dueStr'),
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
        TextButton(onPressed: () => Navigator.pop(context, 'skip'), child: const Text('Skip')),
        ElevatedButton(onPressed: () => Navigator.pop(context, 'upload'), child: const Text('Upload Photo')),
      ],
    );
  }
}

// CreateTask screen with planned date + due date (uses TasksService.createTask)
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

  final tasksService = TasksService();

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

    try {
      await tasksService.createTask(
        title: title,
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        dueAt: _due,
        points: 0,
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to create task: $e')));
    } finally {
      setState(() => _saving = false);
    }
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

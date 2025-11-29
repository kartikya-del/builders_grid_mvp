// lib/screens/tasks_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../services/tasks_service.dart';
import '../models/task.dart';
import 'edit_task_screen.dart'; // create this file (code provided earlier)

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

  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
    _scheduleMidnightRefresh();
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final msUntilMidnight = tomorrow.difference(now);
    _midnightTimer = Timer(msUntilMidnight, () {
      // Refresh at midnight and then reschedule for next day
      _loadAll();
      _scheduleMidnightRefresh();
    });
  }

  // Helper to get only the date part (local)
  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // Helper: scheduled date (dueAt preferred, otherwise plannedAt)
  DateTime? _scheduledDate(Task t) {
    if (t.dueAt != null) return _dateOnly(t.dueAt!);
    if (t.plannedAt != null) return _dateOnly(t.plannedAt!);
    return null;
  }

  // Check whether this completed task was completed today (use updatedAt as completion timestamp)
  bool _completedToday(Task t) {
    if (t.completed != true) return false;
    if (t.updatedAt == null) return false;
    return _dateOnly(t.updatedAt!).isAtSameMomentAs(_dateOnly(DateTime.now()));
  }

  Future<void> _loadAll() async {
    setState(() => loading = true);

    try {
      final all = await tasksService.fetchTasks(limit: 1000);

      final now = DateTime.now();
      final todayDate = DateTime(now.year, now.month, now.day); // midnight local
      final upcomingEndDate = todayDate.add(const Duration(days: 14));

      // TODAY filter:
      // - include tasks completed today (regardless of scheduled date)
      // - hide tasks completed before today
      // - include unscheduled tasks
      // - include tasks scheduled for today
     todayTasks = all.where((t) {
  // 1) Completed today → show in Today
  if (t.completed == true && _completedToday(t)) return true;

  // 2) Completed earlier → hide
  if (t.completed == true && !_completedToday(t)) return false;

  final sd = _scheduledDate(t);

  // ---- UNDO CASE FIX ----
  // If the task is NOT completed (user undone)
  // and its schedule was overdue → do not show in Today
  if (t.completed != true && sd != null && sd.isBefore(todayDate)) {
    return false;
  }

  // 3) Unscheduled tasks → Today
  if (sd == null) return true;

  // 4) Scheduled for today → Today
  if (sd.isAtSameMomentAs(todayDate)) return true;

  // everything else → not Today
  return false;
}).toList();


      // Sorting: pending first, completedToday at the bottom
      todayTasks.sort((a, b) {
        final aCompleted = a.completed == true && _completedToday(a);
        final bCompleted = b.completed == true && _completedToday(b);

        if (aCompleted != bCompleted) {
          return aCompleted ? 1 : -1;
        }

        final aKey = _scheduledDate(a) ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bKey = _scheduledDate(b) ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return aKey.compareTo(bKey);
      });

      // UPCOMING: scheduled date strictly after today and up to upcomingEndDate,
      // exclude completed tasks
      upcomingTasks = all.where((t) {
        if (t.completed == true) return false;
        final sd = _scheduledDate(t);
        if (sd == null) return false;
        return sd.isAfter(todayDate) && (sd.isBefore(upcomingEndDate) || sd.isAtSameMomentAs(upcomingEndDate));
      }).toList();

      upcomingTasks.sort((a, b) {
        final aKey = _scheduledDate(a) ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bKey = _scheduledDate(b) ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return aKey.compareTo(bKey);
      });

      // OVERDUE: only incomplete tasks whose dueAt < todayDate
      // do not show tasks completed today or previously
      overdueTasks = all.where((t) {
        // If completed today or earlier → do not show in overdue
        if (t.completed == true && _completedToday(t)) return false;
        if (t.completed == true && !_completedToday(t)) return false;

        if (t.dueAt == null) return false;
        final dueDateOnly = _dateOnly(t.dueAt!);
        return dueDateOnly.isBefore(todayDate);
      }).toList();

      overdueTasks.sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load tasks: $e')));
      }
      todayTasks = [];
      upcomingTasks = [];
      overdueTasks = [];
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // Count helpers: pending counts (not completed)
  int get _todayPendingCount => todayTasks.where((t) => t.completed != true).length;
  int get _upcomingPendingCount => upcomingTasks.where((t) => t.completed != true).length;
  int get _overduePendingCount => overdueTasks.where((t) => t.completed != true).length;

  // Toggle completion on the circular control. We'll mark completed = true and call service.updateTask.
  // It will set status='done' and set completed true.
  Future<void> _toggleComplete(Task t) async {
    try {
      final completed = !(t.completed == true);
      final status = completed ? 'done' : 'todo';
      final updated = await tasksService.updateTask(t.id, completed: completed, status: status);
      // If your DB updates updated_at automatically, updated.updatedAt should be non-null.
      // Reload lists to get immediate effect and keep done items at bottom for today.
      await _loadAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update task: $e')));
    }
  }

  Widget _buildList(List<Task> list) {
    if (list.isEmpty) return const Center(child: Text('No tasks'));

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final t = list[i];
        final scheduled = _scheduledDate(t);
        final scheduledStr = scheduled != null ? scheduled.toLocal().toString().split(' ')[0] : 'No due date';

        // Determine text style: strike-through if completed
        final textStyle = (t.completed == true)
            ? const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey)
            : const TextStyle();

        // Show a circular leading widget to toggle complete
        final leading = InkWell(
          onTap: () => _toggleComplete(t),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: t.completed == true ? Colors.green : Colors.grey, width: 2),
              color: t.completed == true ? Colors.green.withOpacity(0.15) : Colors.transparent,
            ),
            child: Center(
              child: t.completed == true
                  ? const Icon(Icons.check, size: 18, color: Colors.green)
                  : const Icon(Icons.circle_outlined, size: 18, color: Colors.grey),
            ),
          ),
        );

        return Card(
          child: ListTile(
            leading: leading,
            title: Text(t.title, style: textStyle),
            subtitle: Text('${t.description ?? ''}\nScheduled: $scheduledStr'),
            isThreeLine: true,
            trailing: PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'edit') {
                  final updated = await Navigator.of(context).push<Task>(
                    MaterialPageRoute(builder: (_) => EditTaskScreen(task: t)),
                  );
                  if (updated != null) await _loadAll();
                } else if (value == 'delete') {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete task?'),
                      content: const Text('This will permanently delete the task.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    try {
                      await tasksService.deleteTask(t.id);
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Task deleted')));
                      await _loadAll();
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
                    }
                  }
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Tab labels with pending counts
    final todayLabel = 'Today (${_todayPendingCount})';
    final upcomingLabel = 'Upcoming (${_upcomingPendingCount})';
    final overdueLabel = 'Overdue (${_overduePendingCount})';

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daily Tasks'),
          bottom: TabBar(
            controller: _tabController,
            tabs: [
              Tab(text: todayLabel),
              Tab(text: upcomingLabel),
              Tab(text: overdueLabel),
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
          onPressed: () async {
            await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _CreateTaskScreen()));
            await _loadAll();
          },
          child: const Icon(Icons.add),
        ),
      ),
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
        plannedAt: _planned,
        dueAt: _due,
        points: 0,
      );

      Navigator.pop(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to create task: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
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

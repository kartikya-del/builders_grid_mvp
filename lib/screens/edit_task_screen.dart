// lib/screens/edit_task_screen.dart
import 'package:flutter/material.dart';
import '../models/task.dart';
import '../services/tasks_service.dart';

class EditTaskScreen extends StatefulWidget {
  final Task task;
  const EditTaskScreen({Key? key, required this.task}) : super(key: key);

  @override
  State<EditTaskScreen> createState() => _EditTaskScreenState();
}

class _EditTaskScreenState extends State<EditTaskScreen> {
  late TextEditingController _title;
  late TextEditingController _desc;
  DateTime? _planned;
  DateTime? _due;
  bool _saving = false;
  final tasksService = TasksService();

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.task.title);
    _desc = TextEditingController(text: widget.task.description ?? '');
    _planned = widget.task.plannedAt;
    _due = widget.task.dueAt;
  }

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
      // Primary update: title, description, dueAt
      final updated = await tasksService.updateTask(
        widget.task.id,
        title: title,
        description: _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        dueAt: _due,
      );

      // Try to update planned_at as well (if updateTask supports plannedAt param)
      try {
        await tasksService.updateTask(widget.task.id, metadata: {'planned_at': _planned?.toUtc().toIso8601String()});
      } catch (_) {
        // ignore if service doesn't support metadata param
      }

      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Task')),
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
                Text(_planned == null ? 'Planned: none' : 'Planned: ${_planned!.toLocal().toString().split(' ')[0]}'),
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
                child: _saving ? const CircularProgressIndicator() : const Text('Save changes'),
              ),
            )
          ],
        ),
      ),
    );
  }
}

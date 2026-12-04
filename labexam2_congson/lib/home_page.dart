import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../main.dart' show TodoApp;
import 'task_service.dart';

/// Single page of the app: input field + live list of tasks.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TaskService _service = TaskService();
  final TextEditingController _taskController = TextEditingController();

  static const int _maxLength = 100;

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _validate(String value) {
    final text = value.trim();
    if (text.isEmpty) return 'Task cannot be empty.';
    if (text.length > _maxLength) {
      return 'Task must be at most $_maxLength characters.';
    }
    return null;
  }

  Future<void> _addTask() async {
    final error = _validate(_taskController.text);
    if (error != null) {
      _showMessage(error);
      return;
    }

    try {
      _taskController.clear();
      if (mounted) FocusScope.of(context).unfocus();
      
    } catch (e) {
      _showMessage('Failed to add task. Please try again.');
    }
  }
  
  Future<void> _openEditDialog(String id, String currentTitle) {
  return showDialog<void>(
    context: context,
    builder: (_) => _EditTaskDialog(
      id: id,
      initialTitle: currentTitle,
      service: _service,
      validate: _validate,
    ),
  );
}


  Future<void> _confirmDelete(String id, String title) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Task'),
        content: Text('Delete "$title"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              try {
                await _service.deleteTask(id);
              } catch (e) {
                _showMessage('Failed to delete task.');
              }
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Labexam2_Congson')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: [
            _buildInputRow(),
            const SizedBox(height: 16),
            Expanded(child: _buildTaskList()),
          ],
        ),
      ),
    );
  }

  /// TextField + Add button.
  Widget _buildInputRow() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _taskController,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addTask(),
            decoration: InputDecoration(
              hintText: 'Add a new task...',
              filled: true,
              fillColor: const Color(0xFFEFF2F5),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 52,
          height: 52,
          child: FilledButton(
            onPressed: _addTask,
            style: FilledButton.styleFrom(
              backgroundColor: TodoApp.primaryColor,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Icon(Icons.add, size: 28, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildTaskList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _service.getTasks(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Something went wrong.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text('No tasks yet. Add your first one!'),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.only(bottom: 16),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final title = (doc.data()['title'] ?? '') as String;
            return _buildTaskCard(doc.id, title);
          },
        );
      },
    );
  }

Widget _buildTaskCard(String id, String title) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FC),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, color: Color(0xFF2B2B2F)),
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: Colors.grey.shade700,
            onPressed: () => _openEditDialog(id, title),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline, size: 20),
            color: Colors.red,
            onPressed: () => _confirmDelete(id, title),
          ),
        ],
      ),
    );
  }
}

/// Edit dialog that owns (and disposes) its own controller.
class _EditTaskDialog extends StatefulWidget {
  final String id;
  final String initialTitle;
  final TaskService service;
  final String? Function(String) validate;

  const _EditTaskDialog({
    required this.id,
    required this.initialTitle,
    required this.service,
    required this.validate,
  });

  @override
  State<_EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<_EditTaskDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialTitle);
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose(); // Disposed only when the dialog is truly gone.
    super.dispose();
  }

  Future<void> _save() async {
    final error = widget.validate(_controller.text);
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    try {
      await widget.service.updateTask(widget.id, _controller.text.trim());
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _errorText = 'Failed to update task.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Task'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 100,
        decoration: InputDecoration(
          hintText: 'Task name',
          errorText: _errorText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: TodoApp.primaryColor,
          ),
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
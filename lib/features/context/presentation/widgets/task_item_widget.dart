import 'package:flutter/material.dart';
import '../../data/models/context_blueprint.dart';
import '../providers/context_provider.dart';

class TaskItemWidget extends StatelessWidget {
  final ExpectedTask task;
  final TaskStatusInfo? status;
  final void Function(String status, String? note) onUpdate;

  const TaskItemWidget({
    super.key,
    required this.task,
    this.status,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = status?.status == 'completed';
    final isFailed = status?.status == 'failed';

    return ListTile(
      leading: Icon(
        isDone
            ? Icons.check_circle
            : isFailed
                ? Icons.cancel
                : Icons.radio_button_unchecked,
        color: isDone
            ? Colors.green
            : isFailed
                ? Colors.red
                : null,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              task.name,
              style: TextStyle(
                decoration: isDone ? TextDecoration.lineThrough : null,
                color: isDone ? Colors.grey : null,
              ),
            ),
          ),
          if (task.targetTime != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                task.targetTime!,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: status?.note != null
          ? Text(status!.note!, style: const TextStyle(fontSize: 12))
          : null,
      trailing: TextButton(
        onPressed: () => _showStatusSheet(context),
        child: Text(status == null ? '操作' : '修改'),
      ),
    );
  }

  Future<void> _showStatusSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TaskStatusSheet(onUpdate: onUpdate),
    );
  }
}

class _TaskStatusSheet extends StatefulWidget {
  final void Function(String status, String? note) onUpdate;

  const _TaskStatusSheet({required this.onUpdate});

  @override
  State<_TaskStatusSheet> createState() => _TaskStatusSheetState();
}

class _TaskStatusSheetState extends State<_TaskStatusSheet> {
  final _noteController = TextEditingController();
  bool _showNoteField = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('更新状态', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          if (!_showNoteField) ...[
            FilledButton.icon(
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('完成'),
              onPressed: () {
                widget.onUpdate('completed', null);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('寄了（放弃/跳过）'),
              onPressed: () {
                widget.onUpdate('failed', null);
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.edit_note),
              label: const Text('其他（自由输入）'),
              onPressed: () => setState(() => _showNoteField = true),
            ),
          ] else ...[
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: '备注',
                hintText: '输入情况说明...',
                border: OutlineInputBorder(),
              ),
              autofocus: true,
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _showNoteField = false),
                    child: const Text('返回'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      widget.onUpdate('other', _noteController.text.trim());
                      Navigator.pop(context);
                    },
                    child: const Text('确认'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

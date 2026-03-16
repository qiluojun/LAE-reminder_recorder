import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'providers/reminders_provider.dart';
import '../domain/models/reminder_config.dart';

class RemindersConfigScreen extends ConsumerStatefulWidget {
  const RemindersConfigScreen({super.key});

  @override
  ConsumerState<RemindersConfigScreen> createState() => _RemindersConfigScreenState();
}

class _RemindersConfigScreenState extends ConsumerState<RemindersConfigScreen> {
  void _showEditDialog([ReminderConfig? existing]) async {
    TimeOfDay selectedTime = existing?.time ?? const TimeOfDay(hour: 8, minute: 30);
    final textController = TextEditingController(text: existing?.text ?? '新的一天。基线任务准备启动。');

    // Create a local stateful widget to manage the time picker within dialog
    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(existing == null ? '新增提醒' : '编辑提醒'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('提醒时间'),
                    trailing: Text(selectedTime.format(context)),
                    onTap: () async {
                      final TimeOfDay? picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                      );
                      if (picked != null && picked != selectedTime) {
                         setState(() {
                           selectedTime = picked;
                         });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: textController,
                    decoration: const InputDecoration(labelText: '提醒文案', hintText: '带有暗示性的强提醒'),
                    maxLines: 2,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final newConfig = ReminderConfig(
                      id: existing?.id ?? const Uuid().v4(),
                      time: selectedTime,
                      text: textController.text.trim(),
                      isEnabled: existing?.isEnabled ?? true,
                    );

                    if (existing == null) {
                      ref.read(remindersProvider.notifier).addReminder(newConfig);
                    } else {
                      ref.read(remindersProvider.notifier).updateReminder(newConfig);
                    }
                    Navigator.pop(context);
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(remindersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('时间线提醒配置'),
      ),
      body: reminders.isEmpty
          ? const Center(child: Text('暂无提醒，请点击右下角添加'))
          : ListView.builder(
              itemCount: reminders.length,
              itemBuilder: (context, index) {
                final reminder = reminders[index];
                return ListTile(
                  title: Text(
                    reminder.time.format(context),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: reminder.isEnabled ? null : Colors.grey,
                        ),
                  ),
                  subtitle: Text(
                    reminder.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: reminder.isEnabled ? null : Colors.grey,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: reminder.isEnabled,
                        onChanged: (val) {
                          ref.read(remindersProvider.notifier).toggleReminder(reminder.id, val);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          ref.read(remindersProvider.notifier).deleteReminder(reminder.id);
                        },
                      ),
                    ],
                  ),
                  onTap: () => _showEditDialog(reminder),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEditDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

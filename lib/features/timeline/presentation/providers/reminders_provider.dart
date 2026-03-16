import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/storage/storage_providers.dart';
import '../../domain/models/reminder_config.dart';
import '../../../../core/notifications/native_alarm_manager.dart';

class RemindersNotifier extends Notifier<List<ReminderConfig>> {
  @override
  List<ReminderConfig> build() {
    final box = ref.watch(remindersBoxProvider);
    box.listenable().addListener(() {
      _loadReminders();
    });
    return _loadReminders();
  }

  List<ReminderConfig> _loadReminders() {
    final box = ref.read(remindersBoxProvider);
    final reminders = box.values.toList();
    reminders.sort((a, b) => _timeToDouble(a.time).compareTo(_timeToDouble(b.time)));
    
    // Asynchronously reschedule when state loads to ensure they are active
    Future.microtask(() => _rescheduleAll(reminders));
    return reminders;
  }
  
  double _timeToDouble(TimeOfDay myTime) => myTime.hour + myTime.minute/60.0;

  Future<void> addReminder(ReminderConfig reminder) async {
    final box = ref.read(remindersBoxProvider);
    await box.put(reminder.id, reminder);
    state = _loadReminders();
  }

  Future<void> updateReminder(ReminderConfig reminder) async {
    final box = ref.read(remindersBoxProvider);
    await box.put(reminder.id, reminder);
    state = _loadReminders();
  }

  Future<void> deleteReminder(String id) async {
    final box = ref.read(remindersBoxProvider);
    await box.delete(id);
    
    // Cancel the notification immediately
    NativeAlarmManager.cancelAlarm(id);
    
    state = _loadReminders();
  }

  Future<void> toggleReminder(String id, bool isEnabled) async {
    final box = ref.read(remindersBoxProvider);
    final reminder = box.get(id);
    if (reminder != null) {
      final updated = ReminderConfig(
        id: reminder.id,
        time: reminder.time,
        text: reminder.text,
        isEnabled: isEnabled,
      );
      await box.put(id, updated);
      state = _loadReminders();
    }
  }

  Future<void> _rescheduleAll(List<ReminderConfig> reminders) async {
    // Collect all IDs to cancel, then set new ones (or we could expose a clearAll)
    // Actually, passing the whole list to flutter works, or just cancel all and set
    final allIds = reminders.map((r) => r.id).toList();
    await NativeAlarmManager.cancelAlarms(allIds);

    for (var r in reminders) {
      if (!r.isEnabled) continue;

      await NativeAlarmManager.setAlarm(
        id: r.id,
        hour: r.time.hour,
        minute: r.time.minute,
        message: r.text,
      );
    }
  }
}

final remindersProvider = NotifierProvider<RemindersNotifier, List<ReminderConfig>>(() {
  return RemindersNotifier();
});

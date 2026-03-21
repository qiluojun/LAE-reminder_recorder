import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../data/schedule_repository.dart';
import '../../domain/models/scheduled_event.dart';
import '../../../../core/notifications/native_alarm_manager.dart';

final _dateFormat = DateFormat('yyyy-MM-dd');

final scheduleRepositoryProvider = Provider<ScheduleRepository>((ref) {
  return ScheduleRepository(Supabase.instance.client);
});

class ScheduleNotifier extends AsyncNotifier<List<ScheduledEvent>> {
  @override
  Future<List<ScheduledEvent>> build() async {
    return _fetchAndSchedule();
  }

  Future<List<ScheduledEvent>> _fetchAndSchedule() async {
    final now = DateTime.now();
    final today = _dateFormat.format(now);
    final tomorrow = _dateFormat.format(now.add(const Duration(days: 1)));

    final repo = ref.read(scheduleRepositoryProvider);
    final events = await repo.fetchRemindEvents(today: today, tomorrow: tomorrow);

    await _scheduleNotifications(events);
    return events;
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _fetchAndSchedule());
  }

  Future<void> _scheduleNotifications(List<ScheduledEvent> events) async {
    final now = DateTime.now();

    for (final event in events) {
      final dt = event.scheduledDateTime;
      if (dt == null) continue; // skip events without precise start_time

      final triggerDt = event.reminderDateTime ?? dt;
      if (triggerDt.isBefore(now)) continue; // skip if trigger time already passed

      final earlyNote = event.remindEarlyMinutes != null
          ? '（${_formatMinutes(event.remindEarlyMinutes!)}后开始）'
          : '';
      await NativeAlarmManager.scheduleAt(
        id: event.id,
        scheduledDate: triggerDt,
        message:
            '${event.name}$earlyNote${event.description != null && event.description!.isNotEmpty ? '\n${event.description}' : ''}',
      );
    }
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes分钟';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h小时' : '$h小时$m分钟';
  }
}

final scheduleProvider =
    AsyncNotifierProvider<ScheduleNotifier, List<ScheduledEvent>>(
  ScheduleNotifier.new,
);

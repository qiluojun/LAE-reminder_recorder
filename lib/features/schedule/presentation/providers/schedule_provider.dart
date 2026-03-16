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
      if (dt.isBefore(now)) continue; // skip past events

      await NativeAlarmManager.scheduleAt(
        id: event.id,
        scheduledDate: dt,
        message: '${event.name}${event.description != null && event.description!.isNotEmpty ? '\n${event.description}' : ''}',
      );
    }
  }
}

final scheduleProvider =
    AsyncNotifierProvider<ScheduleNotifier, List<ScheduledEvent>>(
  ScheduleNotifier.new,
);

import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/models/scheduled_event.dart';

class ScheduleRepository {
  final SupabaseClient _client;

  ScheduleRepository(this._client);

  /// Fetches events for [today] and [tomorrow] (YYYY-MM-DD format),
  /// filtered to only those with remind == true in time_attributes.
  Future<List<ScheduledEvent>> fetchRemindEvents({
    required String today,
    required String tomorrow,
  }) async {
    final response = await _client
        .from('scheduled_events')
        .select('id, event_date, start_time, name, description, notes, time_attributes, status')
        .inFilter('event_date', [today, tomorrow])
        .isFilter('archived_at', null)
        .order('start_time', ascending: true);

    final events = (response as List<dynamic>)
        .map((row) => ScheduledEvent.fromMap(row as Map<String, dynamic>))
        .where((e) => e.isRemind)
        .toList();

    return events;
  }
}

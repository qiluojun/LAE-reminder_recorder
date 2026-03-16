import 'dart:convert';

class ScheduledEvent {
  final String id;
  final String eventDate; // YYYY-MM-DD
  final String? startTime; // HH:MM or null
  final String name;
  final String? description;
  final String? notes;
  final String status;
  final bool isRemind;

  const ScheduledEvent({
    required this.id,
    required this.eventDate,
    this.startTime,
    required this.name,
    this.description,
    this.notes,
    required this.status,
    required this.isRemind,
  });

  factory ScheduledEvent.fromMap(Map<String, dynamic> map) {
    return ScheduledEvent(
      id: map['id'] as String,
      eventDate: map['event_date'] as String,
      startTime: map['start_time'] as String?,
      name: map['name'] as String,
      description: map['description'] as String?,
      notes: map['notes'] as String?,
      status: map['status'] as String? ?? 'planned',
      isRemind: _parseRemind(map['time_attributes'] as String?),
    );
  }

  static bool _parseRemind(String? timeAttributes) {
    if (timeAttributes == null || timeAttributes.isEmpty) return false;
    try {
      final map = jsonDecode(timeAttributes) as Map<String, dynamic>;
      return map['remind'] == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Returns a DateTime for scheduling notifications.
  /// Returns null if startTime is null or cannot be parsed.
  DateTime? get scheduledDateTime {
    if (startTime == null) return null;
    try {
      final parts = startTime!.split(':');
      if (parts.length < 2) return null;
      final dateParts = eventDate.split('-');
      if (dateParts.length < 3) return null;
      return DateTime(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
        int.parse(parts[0]),
        int.parse(parts[1]),
      );
    } catch (_) {
      return null;
    }
  }

  /// Stable int ID for use with NotificationService (always positive, fits int32).
  int get notificationId => id.hashCode.abs() % 2000000000;
}

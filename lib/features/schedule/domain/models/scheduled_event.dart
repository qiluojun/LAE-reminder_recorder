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
  final int? remindEarlyMinutes; // minutes to remind before start_time, null = no early reminder

  const ScheduledEvent({
    required this.id,
    required this.eventDate,
    this.startTime,
    required this.name,
    this.description,
    this.notes,
    required this.status,
    required this.isRemind,
    this.remindEarlyMinutes,
  });

  factory ScheduledEvent.fromMap(Map<String, dynamic> map) {
    final timeAttributes = map['time_attributes'] as String?;
    return ScheduledEvent(
      id: map['id'] as String,
      eventDate: map['event_date'] as String,
      startTime: map['start_time'] as String?,
      name: map['name'] as String,
      description: map['description'] as String?,
      notes: map['notes'] as String?,
      status: map['status'] as String? ?? 'planned',
      isRemind: _parseRemind(timeAttributes),
      remindEarlyMinutes: _parseRemindEarly(timeAttributes),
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

  /// Parses "remind_early" from time_attributes, e.g. "5min" → 5, "80min" → 80.
  static int? _parseRemindEarly(String? timeAttributes) {
    if (timeAttributes == null || timeAttributes.isEmpty) return null;
    try {
      final map = jsonDecode(timeAttributes) as Map<String, dynamic>;
      final raw = map['remind_early'] as String?;
      if (raw == null) return null;
      final match = RegExp(r'^(\d+)min$').firstMatch(raw.trim());
      if (match == null) return null;
      return int.parse(match.group(1)!);
    } catch (_) {
      return null;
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

  /// The actual time the alarm will fire: start_time minus remindEarlyMinutes (if any).
  /// Falls back to scheduledDateTime when no early reminder is set.
  DateTime? get reminderDateTime {
    final dt = scheduledDateTime;
    if (dt == null || remindEarlyMinutes == null) return dt;
    return dt.subtract(Duration(minutes: remindEarlyMinutes!));
  }

  /// Stable int ID for use with NotificationService (always positive, fits int32).
  int get notificationId => id.hashCode.abs() % 2000000000;
}

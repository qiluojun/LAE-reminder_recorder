import 'package:hive/hive.dart';
import 'package:flutter/material.dart';

part 'context_setting.g.dart';

@HiveType(typeId: 22)
class ContextSetting extends HiveObject {
  @HiveField(0)
  final String id; // e.g., '1' for morning, '2' for nap, '3' for dinner, '4' for sleep

  @HiveField(1)
  String name;

  @HiveField(2)
  int defaultTriggerHour;

  @HiveField(3)
  int defaultTriggerMinute;

  @HiveField(4)
  int defaultDurationMinutes;

  @HiveField(5)
  List<String> activeTagIds;

  ContextSetting({
    required this.id,
    required this.name,
    required this.defaultTriggerHour,
    required this.defaultTriggerMinute,
    required this.defaultDurationMinutes,
    required this.activeTagIds,
  });

  TimeOfDay get defaultTriggerTime => TimeOfDay(hour: defaultTriggerHour, minute: defaultTriggerMinute);

  set defaultTriggerTime(TimeOfDay time) {
    defaultTriggerHour = time.hour;
    defaultTriggerMinute = time.minute;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'default_trigger_hour': defaultTriggerHour,
      'default_trigger_minute': defaultTriggerMinute,
      'default_duration_minutes': defaultDurationMinutes,
      'active_tag_ids': activeTagIds,
    };
  }

  factory ContextSetting.fromJson(Map<String, dynamic> json) {
    return ContextSetting(
      id: json['id'] as String,
      name: json['name'] as String,
      defaultTriggerHour: json['default_trigger_hour'] as int,
      defaultTriggerMinute: json['default_trigger_minute'] as int,
      defaultDurationMinutes: json['default_duration_minutes'] as int,
      activeTagIds: List<String>.from(json['active_tag_ids'] ?? []),
    );
  }
}

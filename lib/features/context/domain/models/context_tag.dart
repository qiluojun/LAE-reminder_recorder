import 'package:hive/hive.dart';

part 'context_tag.g.dart';

@HiveType(typeId: 20)
enum ContextTagType {
  @HiveField(0)
  staticReminder,
  @HiveField(1)
  timedReminder,
  @HiveField(2)
  monitor,
  @HiveField(3)
  relativeTimer,
}

@HiveType(typeId: 21)
class ContextTag extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  ContextTagType type;

  @HiveField(3)
  int? timedOffsetMinutes;

  /// 仅对 relativeTimer 标签有效（旧行为兼容）：当该标签的提醒被用户"确认"后，
  /// 自动安排 followUpMinutes 分钟后的跟进闹钟。null 表示不设置。
  @HiveField(4)
  int? followUpMinutes;

  /// 仅对 relativeTimer 标签有效：所依赖的 timedReminder 标签的 ID。
  /// 当该 timedReminder 的闹钟被用户"开始/确认"后，本标签的计时才开始。
  /// null = 旧行为（勾选后立即计时，向后兼容）。
  @HiveField(5)
  String? dependsOnTagId;

  /// 仅对 monitor 标签有效：触发条件标签 ID。
  /// 当该标签被用户勾选/确认后，本监控才自动激活。
  /// null = 无触发条件（默认开启）。
  @HiveField(6)
  String? triggerTagId;

  ContextTag({
    required this.id,
    required this.name,
    required this.type,
    this.timedOffsetMinutes,
    this.followUpMinutes,
    this.dependsOnTagId,
    this.triggerTagId,
  });

  factory ContextTag.create({
    required String name,
    required ContextTagType type,
    int? timedOffsetMinutes,
    int? followUpMinutes,
    String? dependsOnTagId,
    String? triggerTagId,
  }) {
    return ContextTag(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      type: type,
      timedOffsetMinutes: timedOffsetMinutes,
      followUpMinutes: followUpMinutes,
      dependsOnTagId: dependsOnTagId,
      triggerTagId: triggerTagId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'timed_offset_minutes': timedOffsetMinutes,
      'follow_up_minutes': followUpMinutes,
      'depends_on_tag_id': dependsOnTagId,
      'trigger_tag_id': triggerTagId,
    };
  }

  factory ContextTag.fromJson(Map<String, dynamic> json) {
    return ContextTag(
      id: json['id'] as String,
      name: json['name'] as String,
      type: ContextTagType.values.firstWhere((e) => e.name == json['type'], orElse: () => ContextTagType.staticReminder),
      timedOffsetMinutes: json['timed_offset_minutes'] as int?,
      followUpMinutes: json['follow_up_minutes'] as int?,
      dependsOnTagId: json['depends_on_tag_id'] as String?,
      triggerTagId: json['trigger_tag_id'] as String?,
    );
  }
}

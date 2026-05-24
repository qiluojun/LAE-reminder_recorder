import 'package:hive/hive.dart';
import 'context_tag.dart';

part 'context_log.g.dart';

@HiveType(typeId: 23)
class ContextLog extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String contextId; // The ID of the ContextSetting

  @HiveField(2)
  final DateTime startTime;

  @HiveField(3)
  final DateTime endTime;

  @HiveField(4)
  final int durationMinutes;

  @HiveField(5)
  final List<ContextTag> selectedTags; // Snapshot of the tags selected during this context

  ContextLog({
    required this.id,
    required this.contextId,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.selectedTags,
  });
}

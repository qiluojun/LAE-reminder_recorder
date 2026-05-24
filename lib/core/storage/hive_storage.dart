import 'package:hive_flutter/hive_flutter.dart';
import '../../features/logger/domain/models/log_entry.dart';
import '../../features/logger/domain/models/tag.dart';
import '../../features/timeline/domain/models/reminder_config.dart';
import '../../features/fixed_notes/domain/models/fixed_note.dart';
import '../../features/survey/domain/models/survey_blueprint.dart';
import '../../features/survey/domain/models/survey_response.dart';
import '../../features/context/domain/models/context_setting.dart';
import '../../features/context/domain/models/context_tag.dart';
import '../../features/context/domain/models/context_log.dart';

class HiveStorage {
  static const String logsBox = 'logs';
  static const String tagsBox = 'tags';
  static const String remindersBox = 'reminders';
  static const String notesBox = 'fixed_notes';
  static const String contextSettingsBox = 'context_settings';
  static const String contextTagsBox = 'context_tags';
  static const String contextLogsBox = 'context_logs';
  static const String surveyBlueprintsBox = 'survey_blueprints';
  static const String surveyResponsesBox = 'survey_responses';

  static Future<void> init() async {
    await Hive.initFlutter();

    Hive.registerAdapter(LogEntryAdapter());
    Hive.registerAdapter(TagAdapter());
    Hive.registerAdapter(ReminderConfigAdapter());
    Hive.registerAdapter(FixedNoteAdapter());
    Hive.registerAdapter(SurveyBlueprintAdapter());
    Hive.registerAdapter(SurveyResponseAdapter());
    Hive.registerAdapter(ContextTagTypeAdapter());
    Hive.registerAdapter(ContextTagAdapter());
    Hive.registerAdapter(ContextSettingAdapter());
    Hive.registerAdapter(ContextLogAdapter());

    await Hive.openBox<LogEntry>(logsBox);
    await Hive.openBox<Tag>(tagsBox);
    await Hive.openBox<ReminderConfig>(remindersBox);
    await Hive.openBox<FixedNote>(notesBox);
    await Hive.openBox<ContextSetting>(contextSettingsBox);
    await Hive.openBox<ContextTag>(contextTagsBox);
    await Hive.openBox<ContextLog>(contextLogsBox);
    await Hive.openBox<SurveyBlueprint>(surveyBlueprintsBox);
    await Hive.openBox<SurveyResponse>(surveyResponsesBox);
  }
}

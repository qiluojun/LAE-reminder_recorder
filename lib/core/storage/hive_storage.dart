import 'package:hive_flutter/hive_flutter.dart';
import '../../features/logger/domain/models/log_entry.dart';
import '../../features/logger/domain/models/tag.dart';
import '../../features/timeline/domain/models/reminder_config.dart';
import '../../features/fixed_notes/domain/models/fixed_note.dart';

class HiveStorage {
  static const String logsBox = 'logs';
  static const String tagsBox = 'tags';
  static const String remindersBox = 'reminders';
  static const String notesBox = 'fixed_notes';

  static Future<void> init() async {
    await Hive.initFlutter();

    Hive.registerAdapter(LogEntryAdapter());
    Hive.registerAdapter(TagAdapter());
    Hive.registerAdapter(ReminderConfigAdapter());
    Hive.registerAdapter(FixedNoteAdapter());

    await Hive.openBox<LogEntry>(logsBox);
    await Hive.openBox<Tag>(tagsBox);
    await Hive.openBox<ReminderConfig>(remindersBox);
    await Hive.openBox<FixedNote>(notesBox);
  }
}

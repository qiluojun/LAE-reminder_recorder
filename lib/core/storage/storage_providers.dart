import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'hive_storage.dart';
import '../../features/logger/domain/models/log_entry.dart';
import '../../features/logger/domain/models/tag.dart';
import '../../features/timeline/domain/models/reminder_config.dart';
import '../../features/fixed_notes/domain/models/fixed_note.dart';

final logsBoxProvider = Provider<Box<LogEntry>>((ref) => Hive.box<LogEntry>(HiveStorage.logsBox));
final tagsBoxProvider = Provider<Box<Tag>>((ref) => Hive.box<Tag>(HiveStorage.tagsBox));
final remindersBoxProvider = Provider<Box<ReminderConfig>>((ref) => Hive.box<ReminderConfig>(HiveStorage.remindersBox));
final notesBoxProvider = Provider<Box<FixedNote>>((ref) => Hive.box<FixedNote>(HiveStorage.notesBox));

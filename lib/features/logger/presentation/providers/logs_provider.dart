import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/storage/storage_providers.dart';
import '../../domain/models/log_entry.dart';
import 'package:uuid/uuid.dart';

class LogsNotifier extends Notifier<List<LogEntry>> {
  @override
  List<LogEntry> build() {
    final box = ref.watch(logsBoxProvider);
    box.listenable().addListener(() {
      _loadLogs();
    });
    return _getSortedLogs(box.values.toList());
  }

  void _loadLogs() {
    final box = ref.read(logsBoxProvider);
    state = _getSortedLogs(box.values.toList());
  }

  List<LogEntry> _getSortedLogs(List<LogEntry> logs) {
    logs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return logs;
  }

  Future<void> addLog(String content, List<String> tags, {String type = 'manual'}) async {
    final box = ref.read(logsBoxProvider);
    final entry = LogEntry(
      id: const Uuid().v4(),
      content: content,
      tags: tags,
      createdAt: DateTime.now(),
      type: type,
    );
    await box.put(entry.id, entry);
  }

  Future<void> deleteLog(String id) async {
    final box = ref.read(logsBoxProvider);
    await box.delete(id);
  }
}

final logsProvider = NotifierProvider<LogsNotifier, List<LogEntry>>(() {
  return LogsNotifier();
});

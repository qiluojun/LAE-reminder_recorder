import 'package:hive/hive.dart';

class LogEntry {
  final String id;
  final String content;
  final List<String> tags;
  final DateTime createdAt;
  final String type; // 'manual', 'sos'

  LogEntry({
    required this.id,
    required this.content,
    required this.tags,
    required this.createdAt,
    this.type = 'manual',
  });
}

class LogEntryAdapter extends TypeAdapter<LogEntry> {
  @override
  final int typeId = 0;

  @override
  LogEntry read(BinaryReader reader) {
    return LogEntry(
      id: reader.readString(),
      content: reader.readString(),
      tags: reader.readStringList(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(reader.readInt()),
      type: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, LogEntry obj) {
    writer.writeString(obj.id);
    writer.writeString(obj.content);
    writer.writeStringList(obj.tags);
    writer.writeInt(obj.createdAt.millisecondsSinceEpoch);
    writer.writeString(obj.type);
  }
}

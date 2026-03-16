import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

class ReminderConfig {
  final String id;
  final TimeOfDay time;
  final String text;
  final bool isEnabled;

  ReminderConfig({
    required this.id,
    required this.time,
    required this.text,
    this.isEnabled = true,
  });
}

class ReminderConfigAdapter extends TypeAdapter<ReminderConfig> {
  @override
  final int typeId = 2;

  @override
  ReminderConfig read(BinaryReader reader) {
    return ReminderConfig(
      id: reader.readString(),
      time: TimeOfDay(hour: reader.readInt(), minute: reader.readInt()),
      text: reader.readString(),
      isEnabled: reader.readBool(),
    );
  }

  @override
  void write(BinaryWriter writer, ReminderConfig obj) {
    writer.writeString(obj.id);
    writer.writeInt(obj.time.hour);
    writer.writeInt(obj.time.minute);
    writer.writeString(obj.text);
    writer.writeBool(obj.isEnabled);
  }
}

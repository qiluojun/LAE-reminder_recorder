// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'context_log.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ContextLogAdapter extends TypeAdapter<ContextLog> {
  @override
  final int typeId = 23;

  @override
  ContextLog read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ContextLog(
      id: fields[0] as String,
      contextId: fields[1] as String,
      startTime: fields[2] as DateTime,
      endTime: fields[3] as DateTime,
      durationMinutes: fields[4] as int,
      selectedTags: (fields[5] as List).cast<ContextTag>(),
    );
  }

  @override
  void write(BinaryWriter writer, ContextLog obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.contextId)
      ..writeByte(2)
      ..write(obj.startTime)
      ..writeByte(3)
      ..write(obj.endTime)
      ..writeByte(4)
      ..write(obj.durationMinutes)
      ..writeByte(5)
      ..write(obj.selectedTags);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContextLogAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

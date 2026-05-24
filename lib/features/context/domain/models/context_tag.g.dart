// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'context_tag.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ContextTagAdapter extends TypeAdapter<ContextTag> {
  @override
  final int typeId = 21;

  @override
  ContextTag read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ContextTag(
      id: fields[0] as String,
      name: fields[1] as String,
      type: fields[2] as ContextTagType,
      timedOffsetMinutes: fields[3] as int?,
      followUpMinutes: fields[4] as int?,
      dependsOnTagId: fields[5] as String?,
      triggerTagId: fields[6] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ContextTag obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.type)
      ..writeByte(3)
      ..write(obj.timedOffsetMinutes)
      ..writeByte(4)
      ..write(obj.followUpMinutes)
      ..writeByte(5)
      ..write(obj.dependsOnTagId)
      ..writeByte(6)
      ..write(obj.triggerTagId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContextTagAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ContextTagTypeAdapter extends TypeAdapter<ContextTagType> {
  @override
  final int typeId = 20;

  @override
  ContextTagType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return ContextTagType.staticReminder;
      case 1:
        return ContextTagType.timedReminder;
      case 2:
        return ContextTagType.monitor;
      case 3:
        return ContextTagType.relativeTimer;
      default:
        return ContextTagType.staticReminder;
    }
  }

  @override
  void write(BinaryWriter writer, ContextTagType obj) {
    switch (obj) {
      case ContextTagType.staticReminder:
        writer.writeByte(0);
        break;
      case ContextTagType.timedReminder:
        writer.writeByte(1);
        break;
      case ContextTagType.monitor:
        writer.writeByte(2);
        break;
      case ContextTagType.relativeTimer:
        writer.writeByte(3);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContextTagTypeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

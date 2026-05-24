// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'context_setting.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ContextSettingAdapter extends TypeAdapter<ContextSetting> {
  @override
  final int typeId = 22;

  @override
  ContextSetting read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ContextSetting(
      id: fields[0] as String,
      name: fields[1] as String,
      defaultTriggerHour: fields[2] as int,
      defaultTriggerMinute: fields[3] as int,
      defaultDurationMinutes: fields[4] as int,
      activeTagIds: (fields[5] as List).cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, ContextSetting obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.defaultTriggerHour)
      ..writeByte(3)
      ..write(obj.defaultTriggerMinute)
      ..writeByte(4)
      ..write(obj.defaultDurationMinutes)
      ..writeByte(5)
      ..write(obj.activeTagIds);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContextSettingAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

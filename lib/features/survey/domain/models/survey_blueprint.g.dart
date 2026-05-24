// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'survey_blueprint.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class SurveyBlueprintAdapter extends TypeAdapter<SurveyBlueprint> {
  @override
  final int typeId = 10;

  @override
  SurveyBlueprint read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SurveyBlueprint(
      id: fields[0] as String,
      title: fields[1] as String,
      triggerType: fields[2] as String,
      questionsJsonStr: fields[3] as String,
    );
  }

  @override
  void write(BinaryWriter writer, SurveyBlueprint obj) {
    writer
      ..writeByte(4)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.title)
      ..writeByte(2)
      ..write(obj.triggerType)
      ..writeByte(3)
      ..write(obj.questionsJsonStr);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SurveyBlueprintAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

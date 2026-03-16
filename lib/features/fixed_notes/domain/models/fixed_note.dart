import 'package:hive/hive.dart';

class FixedNote {
  final String id;
  final String contentJson;

  FixedNote({
    required this.id,
    required this.contentJson,
  });
}

class FixedNoteAdapter extends TypeAdapter<FixedNote> {
  @override
  final int typeId = 3;

  @override
  FixedNote read(BinaryReader reader) {
    return FixedNote(
      id: reader.readString(),
      contentJson: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, FixedNote obj) {
    writer.writeString(obj.id);
    writer.writeString(obj.contentJson);
  }
}

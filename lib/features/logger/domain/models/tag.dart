import 'package:hive/hive.dart';

class Tag {
  final String id;
  final String name;
  final String? colorHex;

  Tag({required this.id, required this.name, this.colorHex});
}

class TagAdapter extends TypeAdapter<Tag> {
  @override
  final int typeId = 1;

  @override
  Tag read(BinaryReader reader) {
    return Tag(
      id: reader.readString(),
      name: reader.readString(),
      colorHex: reader.readBool() ? reader.readString() : null,
    );
  }

  @override
  void write(BinaryWriter writer, Tag obj) {
    writer.writeString(obj.id);
    writer.writeString(obj.name);
    final hasColor = obj.colorHex != null;
    writer.writeBool(hasColor);
    if (hasColor) writer.writeString(obj.colorHex!);
  }
}

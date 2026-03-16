import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/storage/storage_providers.dart';
import '../../domain/models/tag.dart';
import 'package:uuid/uuid.dart';

class TagsNotifier extends Notifier<List<Tag>> {
  @override
  List<Tag> build() {
    final box = ref.watch(tagsBoxProvider);
    
    // Seed default tags if empty
    if (box.isEmpty) {
      _seedDefaultTags(box);
    }
    
    box.listenable().addListener(() {
      _loadTags();
    });
    return box.values.toList();
  }
  
  void _seedDefaultTags(Box<Tag> box) {
    final defaults = [
      Tag(id: const Uuid().v4(), name: '#作息', colorHex: 'FF2196F3'),
      Tag(id: const Uuid().v4(), name: '#活动', colorHex: 'FF4CAF50'),
      Tag(id: const Uuid().v4(), name: '#运动', colorHex: 'FFFF9800'),
      Tag(id: const Uuid().v4(), name: '#焦虑水平', colorHex: 'FFF44336'),
      Tag(id: const Uuid().v4(), name: '#抑郁水平', colorHex: 'FF9C27B0'),
      Tag(id: const Uuid().v4(), name: '#心情', colorHex: 'FFFFEB3B'),
      Tag(id: const Uuid().v4(), name: '#身体不适', colorHex: 'FF795548'),
    ];
    for (var tag in defaults) {
      box.put(tag.id, tag);
    }
  }

  void _loadTags() {
    final box = ref.read(tagsBoxProvider);
    state = box.values.toList();
  }

  Future<void> addTag(String name, {String? colorHex}) async {
    final box = ref.read(tagsBoxProvider);
    final tag = Tag(id: const Uuid().v4(), name: name, colorHex: colorHex);
    await box.put(tag.id, tag);
  }

  Future<void> updateTag(Tag tag) async {
    final box = ref.read(tagsBoxProvider);
    await box.put(tag.id, tag);
  }

  Future<void> deleteTag(String id) async {
    final box = ref.read(tagsBoxProvider);
    await box.delete(id);
  }
}

final tagsProvider = NotifierProvider<TagsNotifier, List<Tag>>(() {
  return TagsNotifier();
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/storage/storage_providers.dart';
import '../../domain/models/fixed_note.dart';

class FixedNotesNotifier extends Notifier<FixedNote?> {
  static const String _defaultNoteId = 'main_note';

  @override
  FixedNote? build() {
    final box = ref.watch(notesBoxProvider);
    box.listenable().addListener(() {
      _loadNote();
    });
    return box.get(_defaultNoteId);
  }

  void _loadNote() {
    final box = ref.read(notesBoxProvider);
    state = box.get(_defaultNoteId);
  }

  Future<void> saveNote(String contentJson) async {
    final box = ref.read(notesBoxProvider);
    final note = FixedNote(id: _defaultNoteId, contentJson: contentJson);
    await box.put(_defaultNoteId, note);
  }
}

final fixedNotesProvider = NotifierProvider<FixedNotesNotifier, FixedNote?>(() {
  return FixedNotesNotifier();
});

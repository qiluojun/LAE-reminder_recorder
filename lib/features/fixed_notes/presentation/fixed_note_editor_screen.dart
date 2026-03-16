import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'providers/fixed_notes_provider.dart';

class FixedNoteEditorScreen extends ConsumerStatefulWidget {
  const FixedNoteEditorScreen({super.key});

  @override
  ConsumerState<FixedNoteEditorScreen> createState() => _FixedNoteEditorScreenState();
}

class _FixedNoteEditorScreenState extends ConsumerState<FixedNoteEditorScreen> {
  QuillController _controller = QuillController.basic();

  @override
  void initState() {
    super.initState();
    final note = ref.read(fixedNotesProvider);
    if (note != null && note.contentJson.isNotEmpty) {
      try {
        final doc = Document.fromJson(jsonDecode(note.contentJson));
        _controller = QuillController(
          document: doc,
          selection: const TextSelection.collapsed(offset: 0),
        );
      } catch (e) {
        // Fallback to basic
      }
    }
  }

  void _save() {
    final jsonStr = jsonEncode(_controller.document.toDelta().toJson());
    ref.read(fixedNotesProvider.notifier).saveNote(jsonStr);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑目标'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: QuillSimpleToolbar(
                controller: _controller,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: QuillEditor.basic(
                  controller: _controller,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

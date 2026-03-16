import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import '../../fixed_notes/presentation/providers/fixed_notes_provider.dart';
import '../../logger/presentation/widgets/logger_input_area.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixedNote = ref.watch(fixedNotesProvider);

    QuillController? quillController;
    if (fixedNote != null && fixedNote.contentJson.isNotEmpty) {
      try {
        final doc = Document.fromJson(jsonDecode(fixedNote.contentJson));
        quillController = QuillController(
          document: doc,
          selection: const TextSelection.collapsed(offset: 0),
          readOnly: true,
        );
      } catch (e) {
        // Fallback
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('LAE Center'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () {
              context.push('/reminders');
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_note),
            onPressed: () {
              context.push('/edit_note');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
              child: quillController != null
                  ? QuillEditor.basic(
                      controller: quillController,
                    )
                  : Center(
                      child: Text(
                        '点击右上角编辑本周目标/固定提醒',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    ),
            ),
          ),
          const LoggerInputArea(),
        ],
      ),
    );
  }
}

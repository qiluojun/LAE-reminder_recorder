import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/logs_provider.dart';
import '../providers/tags_provider.dart';

class LoggerInputArea extends ConsumerStatefulWidget {
  const LoggerInputArea({super.key});

  @override
  ConsumerState<LoggerInputArea> createState() => _LoggerInputAreaState();
}

class _LoggerInputAreaState extends ConsumerState<LoggerInputArea> {
  final _controller = TextEditingController();

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    // Extract tags from the text (words starting with #)
    final extractedTags = RegExp(r'#\S+').allMatches(text).map((m) => m.group(0)!).toList();

    ref.read(logsProvider.notifier).addLog(text, extractedTags);
    _controller.clear();
    FocusScope.of(context).unfocus();
  }

  void _insertTag(String tagName) {
    final currentText = _controller.text;
    final selection = _controller.selection;
    final insertText = '$tagName ';

    if (selection.isValid) {
      final newText = currentText.replaceRange(selection.start, selection.end, insertText);
      _controller.value = _controller.value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: selection.start + insertText.length),
      );
    } else {
      _controller.text = currentText + insertText;
      _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(tagsProvider);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(maxHeight: 120),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8.0,
                runSpacing: -4.0,
                children: [
                  ...tags.map((tag) {
                    final Color markerColor = tag.colorHex != null 
                        ? Color(int.parse(tag.colorHex!, radix: 16)) 
                        : Theme.of(context).primaryColor;
                        
                    return ActionChip(
                      label: Text(tag.name),
                      onPressed: () => _insertTag(tag.name),
                      avatar: CircleAvatar(
                        backgroundColor: markerColor,
                        radius: 8,
                      ),
                    );
                  }),
                  ActionChip(
                    label: const Icon(Icons.edit, size: 16),
                    onPressed: () {
                      context.push('/tags');
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  maxLines: 3,
                  minLines: 1,
                  decoration: const InputDecoration(
                    hintText: '有什么想记录的？',
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                onPressed: _submit,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/tags_provider.dart';
import '../domain/models/tag.dart';

class TagManagementScreen extends ConsumerStatefulWidget {
  const TagManagementScreen({super.key});

  @override
  ConsumerState<TagManagementScreen> createState() => _TagManagementScreenState();
}

class _TagManagementScreenState extends ConsumerState<TagManagementScreen> {
  final _nameController = TextEditingController();

  void _addTag() {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      ref.read(tagsProvider.notifier).addTag(name);
      _nameController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  void _deleteTag(String id) {
    ref.read(tagsProvider.notifier).deleteTag(id);
  }

  Future<void> _editTag(Tag tag) async {
    final nameController = TextEditingController(text: tag.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('修改标签'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: '标签名'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('保存'),
            ),
          ],
        );
      }
    );

    if (confirmed == true && nameController.text.trim().isNotEmpty) {
      final newTag = Tag(id: tag.id, name: nameController.text.trim(), colorHex: tag.colorHex);
      ref.read(tagsProvider.notifier).updateTag(newTag);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(tagsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('管理标签')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: '#新标签',
                      prefixIcon: Icon(Icons.add),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _addTag,
                  icon: const Icon(Icons.check),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: tags.length,
              itemBuilder: (context, index) {
                final tag = tags[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: tag.colorHex != null
                        ? Color(int.parse(tag.colorHex!, radix: 16))
                        : Theme.of(context).primaryColor,
                    radius: 12,
                  ),
                  title: Text(tag.name),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: () => _editTag(tag),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                        onPressed: () => _deleteTag(tag.id),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

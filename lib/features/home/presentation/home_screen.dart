import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import '../../fixed_notes/presentation/providers/fixed_notes_provider.dart';
import '../../logger/presentation/widgets/logger_input_area.dart';
import '../../survey/presentation/providers/survey_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fixedNote = ref.watch(fixedNotesProvider);
    final surveyBlueprints = ref.watch(surveyBlueprintsProvider);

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
            icon: const Icon(Icons.sync),
            tooltip: '同步云端问卷数据',
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('正在同步数据...')));
              try {
                await ref.read(surveyBlueprintsProvider.notifier).sync();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('同步完成')));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('同步失败: $e')));
                }
              }
            },
          ),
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
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '问卷设置',
            onPressed: () {
              context.push('/survey_settings');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 150),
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
                  if (surveyBlueprints.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('每日问卷与提醒', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 80,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: surveyBlueprints.length,
                              itemBuilder: (context, index) {
                                final bp = surveyBlueprints[index];
                                return Container(
                                  width: 300,
                                  margin: const EdgeInsets.only(right: 8.0),
                                  child: Card(
                                    child: ListTile(
                                      title: Text(bp.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      subtitle: Text(bp.triggerType == 'time_scheduled' ? '定时问卷' : '手动问卷'),
                                      trailing: ElevatedButton(
                                        onPressed: () {
                                          context.push('/survey/${bp.id}');
                                        },
                                        child: const Text('填写'),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const LoggerInputArea(),
        ],
      ),
    );
  }
}

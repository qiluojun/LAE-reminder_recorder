import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/repositories/context_repository.dart';
import '../../domain/models/context_setting.dart';
import '../providers/running_context_provider.dart';
import 'context_settings_screen.dart';

class ContextScreen extends ConsumerStatefulWidget {
  const ContextScreen({super.key});

  @override
  ConsumerState<ContextScreen> createState() => _ContextScreenState();
}

class _ContextScreenState extends ConsumerState<ContextScreen> {
  final _repository = ContextRepository();

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    await _repository.initDefaultSettings();
    setState(() {});
  }

  void _startContext(ContextSetting setting) async {
    final runningState = ref.read(runningContextProvider);
    if (runningState != null) {
      if (runningState.setting.id == setting.id) {
        // Already running this one, just resume
        context.push('/context_execution/${setting.id}');
        return;
      } else {
        // Another context is running
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('强制结束当前情境？'),
            content: Text('情境「${runningState.setting.name}」正在运行，是否强制结束并开始「${setting.name}」？'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(ctx, true), 
                child: const Text('强制结束'),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    await ref.read(runningContextProvider.notifier).startContext(setting);
    if (mounted) {
      context.push('/context_execution/${setting.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final logs = _repository.getAllLogs();
    final settings = _repository.getAllSettings();
    final runningState = ref.watch(runningContextProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('情境'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ContextSettingsScreen()),
              ).then((_) => setState(() {}));
            },
          )
        ],
      ),
      body: Column(
        children: [
          // ── Active Context Banner ──
          if (runningState != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Card(
                color: Colors.green.shade50,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: Colors.green.shade300, width: 1.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: InkWell(
                  onTap: () => context.push('/context_execution/${runningState.setting.id}'),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.play_circle_fill, color: Colors.green.shade600, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '「${runningState.setting.name}」正在运行中',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '已进行 ${DateTime.now().difference(runningState.startTime).inMinutes} 分钟，点击回到实时界面',
                                style: TextStyle(fontSize: 12, color: Colors.green.shade800),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.green.shade600),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ── Quick Start Buttons ──
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.play_circle_outline, size: 18, color: Colors.grey[600]),
                        const SizedBox(width: 6),
                        Text(
                          '手动开始情境',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: settings.map((s) {
                        return FilledButton.tonal(
                          onPressed: () => _startContext(s),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(s.name, style: const TextStyle(fontSize: 13)),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── History Logs ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Icon(Icons.history, size: 16, color: Colors.grey[500]),
                const SizedBox(width: 6),
                Text(
                  '历史记录',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[500]),
                ),
              ],
            ),
          ),
          Expanded(
            child: logs.isEmpty
                ? Center(
                    child: Text('暂无情境记录', style: TextStyle(color: Colors.grey[400])),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: logs.length,
                    itemBuilder: (context, index) {
                      final log = logs[index];
                      final dateStr =
                          '${log.startTime.month}/${log.startTime.day} '
                          '${log.startTime.hour}:${log.startTime.minute.toString().padLeft(2, '0')}';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 4),
                        child: ListTile(
                          dense: true,
                          title: Text(log.contextId),
                          subtitle: Text(
                            '持续: ${log.durationMinutes}分钟  ·  标签: ${log.selectedTags.length}个',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Text(dateStr, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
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

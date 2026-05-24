import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/admin_provider.dart';
import 'blueprint_edit_screen.dart';
import 'rule_edit_screen.dart';
import 'log_edit_screen.dart';

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('管理'),
          actions: [
            _SyncDownButton(),
            _SyncUpButton(),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: '情景蓝图'),
              Tab(text: '行为规则'),
              Tab(text: '历史记录'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _BlueprintListTab(),
            _RuleListTab(),
            _LogListTab(),
          ],
        ),
      ),
    );
  }
}

// ─── Sync Buttons ─────────────────────────────────────────────────────────────

class _SyncDownButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSyncing = ref.watch(adminProvider).isSyncing;
    return IconButton(
      icon: const Icon(Icons.cloud_download_outlined),
      tooltip: '向下同步（从Supabase拉取）',
      onPressed: isSyncing
          ? null
          : () async {
              await ref.read(adminProvider.notifier).syncDown();
              final msg = ref.read(adminProvider).message;
              if (msg != null && context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(msg)));
              }
            },
    );
  }
}

class _SyncUpButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSyncing = ref.watch(adminProvider).isSyncing;
    return IconButton(
      icon: const Icon(Icons.cloud_upload_outlined),
      tooltip: '向上同步（推送到Supabase）',
      onPressed: isSyncing
          ? null
          : () async {
              await ref.read(adminProvider.notifier).syncUp();
              final msg = ref.read(adminProvider).message;
              if (msg != null && context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(msg)));
              }
            },
    );
  }
}

// ─── Blueprint List Tab ───────────────────────────────────────────────────────

class _BlueprintListTab extends ConsumerWidget {
  const _BlueprintListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blueprints = ref.watch(adminProvider).blueprints;
    final isSyncing = ref.watch(adminProvider).isSyncing;

    if (isSyncing) {
      return const Center(child: CircularProgressIndicator());
    }

    if (blueprints.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.nightlight_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text('暂无草稿数据', style: TextStyle(color: Colors.grey[500])),
            const SizedBox(height: 8),
            Text('先点击"向下同步"从Supabase加载，或新增一个',
                style: TextStyle(color: Colors.grey[400], fontSize: 13)),
          ],
        ),
      );
    }

    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: blueprints.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) =>
              _BlueprintCard(data: blueprints[i]),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'add_blueprint',
            icon: const Icon(Icons.add),
            label: const Text('新增情景'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const BlueprintEditScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _BlueprintCard extends ConsumerWidget {
  final Map<String, dynamic> data;

  const _BlueprintCard({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = data['is_active'] as bool? ?? true;
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.nightlight,
          color: isActive ? null : Colors.grey[400],
        ),
        title: Text(
          data['name'] as String? ?? '(无名称)',
          style: TextStyle(
            color: isActive ? null : Colors.grey[400],
            decoration: isActive ? null : TextDecoration.lineThrough,
          ),
        ),
        subtitle: Text(
          data['blueprint_id'] as String? ?? '',
          style: const TextStyle(fontSize: 11),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: '编辑',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => BlueprintEditScreen(existing: data)),
              ),
            ),
            IconButton(
              icon: Icon(
                isActive ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: isActive ? Colors.orange : Colors.green,
              ),
              tooltip: isActive ? '停用（标记 is_active=false）' : '启用',
              onPressed: () => _toggleActive(context, ref, isActive),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: '永久删除',
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, bool currentlyActive) async {
    final action = currentlyActive ? '停用' : '启用';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action情景'),
        content: Text('确定要$action「${data['name']}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('确认$action'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final updated = Map<String, dynamic>.from(data)
        ..['is_active'] = !currentlyActive;
      ref.read(adminProvider.notifier).upsertBlueprint(updated);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除情景'),
        content: Text('确定要永久删除「${data['name']}」吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final msg = ScaffoldMessenger.of(context);
      try {
        await ref.read(adminProvider.notifier).deleteBlueprint(data['blueprint_id'] as String);
      } catch (e) {
        msg.showSnackBar(SnackBar(content: Text('删除失败: $e')));
      }
    }
  }
}

// ─── Rule List Tab ────────────────────────────────────────────────────────────

class _RuleListTab extends ConsumerWidget {
  const _RuleListTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(adminProvider).rules;
    final isSyncing = ref.watch(adminProvider).isSyncing;

    if (isSyncing) {
      return const Center(child: CircularProgressIndicator());
    }

    if (rules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rule_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 12),
            Text('暂无草稿数据', style: TextStyle(color: Colors.grey[500])),
            const SizedBox(height: 8),
            Text('先点击"向下同步"从Supabase加载，或新增一条',
                style: TextStyle(color: Colors.grey[400], fontSize: 13)),
          ],
        ),
      );
    }

    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: rules.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) => _RuleCard(data: rules[i]),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'add_rule',
            icon: const Icon(Icons.add),
            label: const Text('新增规则'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RuleEditScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _RuleCard extends ConsumerWidget {
  final Map<String, dynamic> data;

  const _RuleCard({required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = data['is_active'] as bool? ?? true;
    return Card(
      child: ListTile(
        leading: Icon(
          Icons.rule,
          color: isActive ? null : Colors.grey[400],
        ),
        title: Text(
          data['name'] as String? ?? '(无名称)',
          style: TextStyle(
            color: isActive ? null : Colors.grey[400],
            decoration: isActive ? null : TextDecoration.lineThrough,
          ),
        ),
        subtitle: Text(
          data['rule_id'] as String? ?? '',
          style: const TextStyle(fontSize: 11),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: '编辑',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => RuleEditScreen(existing: data)),
              ),
            ),
            IconButton(
              icon: Icon(
                isActive ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: isActive ? Colors.orange : Colors.green,
              ),
              tooltip: isActive ? '停用' : '启用',
              onPressed: () => _toggleActive(context, ref, isActive),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: '永久删除',
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, bool currentlyActive) async {
    final action = currentlyActive ? '停用' : '启用';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action规则'),
        content: Text('确定要$action「${data['name']}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('确认$action'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final updated = Map<String, dynamic>.from(data)
        ..['is_active'] = !currentlyActive;
      ref.read(adminProvider.notifier).upsertRule(updated);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('确定要永久删除「${data['name']}」吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final msg = ScaffoldMessenger.of(context);
      try {
        await ref.read(adminProvider.notifier).deleteRule(data['rule_id'] as String);
      } catch (e) {
        msg.showSnackBar(SnackBar(content: Text('删除失败: $e')));
      }
    }
  }
}

// ─── Log List Tab ─────────────────────────────────────────────────────────────

class _LogListTab extends ConsumerWidget {
  const _LogListTab();

  static final _dtFmt = DateFormat('MM/dd HH:mm:ss');

  String _formatTs(dynamic ts) {
    if (ts == null) return '-';
    final ms = ts is int ? ts : int.tryParse(ts.toString()) ?? 0;
    return _dtFmt.format(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  Color _typeColor(BuildContext context, String? type) {
    return switch (type) {
      'context_switch' => Colors.blue,
      'task_progress' => Colors.green,
      'state_checkin' => Colors.orange,
      'rule_triggered' => Colors.purple,
      _ => Colors.grey,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminState = ref.watch(adminProvider);
    final logs = adminState.logs;
    final isLoading = adminState.isLoadingLogs;

    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        // Toolbar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Text(
                logs.isEmpty ? '暂无记录' : '共 ${logs.length} 条（最近200条）',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('加载'),
                onPressed: () =>
                    ref.read(adminProvider.notifier).loadLogs(),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: logs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history, size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 12),
                      Text('点击"加载"从数据库读取记录',
                          style: TextStyle(color: Colors.grey[500])),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: logs.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 16),
                  itemBuilder: (context, i) =>
                      _LogTile(log: logs[i], formatTs: _formatTs, typeColor: _typeColor),
                ),
        ),
      ],
    );
  }
}

class _LogTile extends ConsumerWidget {
  final Map<String, dynamic> log;
  final String Function(dynamic) formatTs;
  final Color Function(BuildContext, String?) typeColor;

  const _LogTile({
    required this.log,
    required this.formatTs,
    required this.typeColor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recordType = log['record_type'] as String?;
    final status = log['status'] as String? ?? '';
    final sessionId = log['context_session_id'] as String?;
    final color = typeColor(context, recordType);

    return ListTile(
      dense: true,
      leading: Container(
        width: 4,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              recordType ?? '?',
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Text(status,
              style: const TextStyle(fontSize: 12)),
          const Spacer(),
          Text(
            formatTs(log['timestamp']),
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
        ],
      ),
      subtitle: sessionId != null
          ? Text(
              sessionId,
              style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: '编辑',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => LogEditScreen(log: log)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
            tooltip: '删除',
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: Text(
            '确定要永久删除这条「${log['record_type']}」记录吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref
            .read(adminProvider.notifier)
            .deleteLog(log['log_id'] as String);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('删除失败: $e')),
          );
        }
      }
    }
  }
}

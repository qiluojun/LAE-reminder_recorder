import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/context_provider.dart';
import '../providers/admin_provider.dart';
import '../widgets/task_item_widget.dart';
import '../widgets/anxiety_checkin_sheet.dart';
import '../widgets/activity_recommendation_widget.dart';
import '../../data/models/context_blueprint.dart';
import '../../../../core/notifications/native_alarm_manager.dart';

class ContextTabScreen extends ConsumerStatefulWidget {
  const ContextTabScreen({super.key});

  @override
  ConsumerState<ContextTabScreen> createState() => _ContextTabScreenState();
}

class _ContextTabScreenState extends ConsumerState<ContextTabScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Rebuild every minute to update elapsed time display
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });

    NativeAlarmManager.setBedtimeStartHandler((String bpId) {
      if (mounted) _startBedtimeContext(bpId);
    });
  }

  void _startBedtimeContext(String bpId) async {
    final bps = await ref.read(blueprintsProvider.future);
    try {
      final bedtimeBp = bps.firstWhere((bp) => bp.blueprintId == bpId, orElse: () => bps.firstWhere((bp) => bp.name.contains('睡前')));
      final rules = await ref.read(contextRepositoryProvider).fetchRulesForContext(bedtimeBp.blueprintId);
      ref.read(contextProvider.notifier).activateContext(bedtimeBp, rules);
    } catch (_) {
      // Not found
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contextState = ref.watch(contextProvider);
    if (contextState != null) {
      return _ActiveView(contextState: contextState);
    }
    return const _IdleView();
  }
}

// ─── IDLE VIEW ───────────────────────────────────────────────────────────────

class _IdleView extends ConsumerWidget {
  const _IdleView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blueprintsAsync = ref.watch(blueprintsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('情景'),
        actions: const [_SyncButton()],
      ),
      body: blueprintsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (blueprints) =>
            _BlueprintList(blueprints: blueprints),
      ),
    );
  }
}

class _BlueprintList extends ConsumerWidget {
  final List<ContextBlueprint> blueprints;

  const _BlueprintList({required this.blueprints});

  int _timeToMinutes(String s) {
    final parts = s.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  bool _isApplicable(ContextBlueprint bp) {
    final now = TimeOfDay.now();
    final nowMin = now.hour * 60 + now.minute;
    final conditions =
        bp.recognitionConditions['conditions'] as List<dynamic>? ?? [];
    for (final cond in conditions) {
      final c = cond as Map<String, dynamic>;
      if (c['type'] == 'time_range') {
        final start = _timeToMinutes(c['start'] as String? ?? '00:00');
        final end = _timeToMinutes(c['end'] as String? ?? '23:59');
        if (nowMin < start || nowMin > end) return false;
      }
      // manual_trigger: always passes (user explicitly taps)
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applicable = blueprints.where(_isApplicable).toList();

    if (applicable.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.nightlight_round, size: 72, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              '当前时段无可用情景',
              style: TextStyle(
                  color: Colors.grey[500], fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              '睡前准备将在 21:30 后出现',
              style:
                  TextStyle(color: Colors.grey[400], fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: applicable.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final bp = applicable[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.nightlight),
                    const SizedBox(width: 8),
                    Text(bp.name,
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  bp.expectedTasks.map((t) => t.name).join(' · '),
                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _activate(context, ref, bp),
                    child: const Text('开始情景'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _activate(
      BuildContext context, WidgetRef ref, ContextBlueprint bp) async {
    final rules = await ref
        .read(contextRepositoryProvider)
        .fetchRulesForContext(bp.blueprintId);
    await ref.read(contextProvider.notifier).activateContext(bp, rules);
  }
}

// ─── ACTIVE VIEW ─────────────────────────────────────────────────────────────

class _ActiveView extends ConsumerWidget {
  final ActiveContextState contextState;

  const _ActiveView({required this.contextState});

  String _elapsed(DateTime start) {
    final diff = DateTime.now().difference(start);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    if (h > 0) return '已进行 $h小时 $m分钟';
    return '已进行 $m分钟';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(contextProvider.notifier);
    final bp = contextState.blueprint;
    final threshold = bp.expectedAnxietyMax ?? 3.5;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            const Icon(Icons.nightlight, size: 20),
            const SizedBox(width: 8),
            Text(bp.name),
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: Colors.green.withValues(alpha: 0.4)),
              ),
              child: const Text(
                '● 进行中',
                style: TextStyle(fontSize: 12, color: Colors.green),
              ),
            ),
          ],
        ),
        actions: const [_SyncButton()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Elapsed time
            Center(
              child: Chip(
                avatar: const Icon(Icons.timer_outlined, size: 16),
                label: Text(_elapsed(contextState.startTime)),
              ),
            ),
            const SizedBox(height: 16),

            // Task list
            Text('任务清单',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: Colors.grey)),
            const SizedBox(height: 6),
            Card(
              child: Column(
                children: [
                  for (final task in bp.expectedTasks)
                    TaskItemWidget(
                      task: task,
                      status: contextState.taskStatuses[task.taskId],
                      onUpdate: (status, note) =>
                          notifier.updateTask(task.taskId, status, note: note),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Anxiety check-in
            Text('焦虑评估',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: Colors.grey)),
            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (contextState.lastAnxiety != null)
                          Text(
                            '当前焦虑: ${contextState.lastAnxiety!.toStringAsFixed(1)}',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        const Spacer(),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.psychology_outlined,
                              size: 18),
                          label: Text(contextState.lastAnxiety == null
                              ? '评估焦虑'
                              : '重新评估'),
                          onPressed: () async {
                            final value =
                                await showAnxietyCheckinSheet(context);
                            if (value != null) {
                              await notifier.checkInAnxiety(value);
                            }
                          },
                        ),
                      ],
                    ),
                    if (contextState.recommendation != null &&
                        contextState.lastAnxiety != null) ...[
                      const SizedBox(height: 12),
                      ActivityRecommendationWidget(
                        anxiety: contextState.lastAnxiety!,
                        recommendation: contextState.recommendation!,
                        threshold: threshold,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),

            // End context button
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red[700],
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('情景结束'),
              onPressed: () => _confirmEnd(context, ref),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmEnd(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('结束情景'),
        content: Text('确定要结束「${contextState.blueprint.name}」吗？系统将生成本次记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认结束'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(contextProvider.notifier).endContext();
    }
  }
}

// ─── SHARED SYNC BUTTON ───────────────────────────────────────────────────────

class _SyncButton extends ConsumerWidget {
  const _SyncButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      icon: const Icon(Icons.sync),
      tooltip: '同步',
      onPressed: () async {
        ref.read(blueprintsProvider.notifier).refresh();
        final msg = await ref.read(adminProvider.notifier).syncUpLogs();
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      },
    );
  }
}

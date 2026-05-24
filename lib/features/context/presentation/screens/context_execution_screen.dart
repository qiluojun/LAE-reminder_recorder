import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/models/context_tag.dart';
import '../../../../core/notifications/native_alarm_manager.dart';
import '../providers/running_context_provider.dart';

class ContextExecutionScreen extends ConsumerStatefulWidget {
  final String contextId;
  const ContextExecutionScreen({super.key, required this.contextId});

  @override
  ConsumerState<ContextExecutionScreen> createState() => _ContextExecutionScreenState();
}

class _ContextExecutionScreenState extends ConsumerState<ContextExecutionScreen> {
  @override
  void initState() {
    super.initState();
    _registerNativeHandlers();
  }

  void _registerNativeHandlers() {
    NativeAlarmManager.setContextHandlers(
      onContextEnd: (String contextId) {
        if (mounted) {
          final state = ref.read(runningContextProvider);
          if (state != null && !state.isEnding) {
            ref.read(runningContextProvider.notifier).endContext();
            if (mounted && context.canPop()) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('情境已结束并记录')));
              context.go('/');
            }
          }
        }
      },
      onContextStart: (String contextId) {
        if (mounted) {
          ref.read(runningContextProvider.notifier).nativeContextStartHandler(contextId);
        }
      },
    );
  }

  // ─── 生命周期 ─────────────────────────────────────────────────────────────────
  
  @override
  void dispose() {
    // 移除这里自动取消结束闹钟的代码！保证滑出后后台继续运行
    super.dispose();
  }

  Future<void> _endContext() async {
    await ref.read(runningContextProvider.notifier).endContext();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('情境已结束并记录')));
      context.go('/');
    }
  }

  // ─── 对话框 ──────────────────────────────────────────────────────────────────

  void _showEditTagDialog(ContextTag tag, RunningContextState ctxState, RunningContextNotifier notifier) {
    final initialOffset = ctxState.effectiveOffset(tag);
    final initialFollowUp = ctxState.effectiveFollowUp(tag);

    final nameCtrl = TextEditingController(text: tag.name);
    final offsetCtrl = TextEditingController(text: initialOffset.toString());
    final followUpCtrl = TextEditingController(
      text: initialFollowUp > 0 ? initialFollowUp.toString() : '',
    );
    
    String? selectedDependsOnTagId = tag.dependsOnTagId;
    String? selectedTriggerTagId = tag.triggerTagId;
    
    final isTimedRelated = tag.type == ContextTagType.timedReminder || tag.type == ContextTagType.relativeTimer;
    final isRelative = tag.type == ContextTagType.relativeTimer;
    final isMonitor = tag.type == ContextTagType.monitor;
    
    final availableParents = ctxState.workingTags.where((t) => t.id != tag.id).toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('编辑标签（仅本次有效）'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '标签名称'),
                  autofocus: true,
                ),
                if (isRelative && availableParents.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: availableParents.any((t) => t.id == selectedDependsOnTagId) ? selectedDependsOnTagId : null,
                    decoration: const InputDecoration(
                      labelText: '依赖的活动',
                      helperText: '该活动被确认后，本计时开始',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('— 无（勾选时开始）—')),
                      ...availableParents.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                    ],
                    onChanged: (val) => setDialogState(() => selectedDependsOnTagId = val),
                  ),
                ],
                if (isMonitor && availableParents.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    initialValue: availableParents.any((t) => t.id == selectedTriggerTagId) ? selectedTriggerTagId : null,
                    decoration: const InputDecoration(
                      labelText: '触发条件（可选）',
                      helperText: '条件满足时自动激活',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('— 无（立即激活）—')),
                      ...availableParents.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                    ],
                    onChanged: (val) => setDialogState(() => selectedTriggerTagId = val),
                  ),
                ],
                if (isTimedRelated) ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: offsetCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: isRelative ? '活动开始后多少分钟触发' : '情境开始后多少分钟触发',
                      suffixText: '分钟',
                    ),
                  ),
                  if (isRelative && selectedDependsOnTagId == null)
                    TextField(
                      controller: followUpCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: '确认后自动起床提醒（0=不安排）',
                        suffixText: '分钟',
                        helperText: '点击"确认"而非"延后"时触发',
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                
                int? offset;
                int followUp = 0;
                if (isTimedRelated) {
                  offset = int.tryParse(offsetCtrl.text.trim());
                  if (offset == null || offset < 0) return;
                  if (isRelative && selectedDependsOnTagId == null) {
                    followUp = int.tryParse(followUpCtrl.text.trim()) ?? 0;
                  }
                }

                // Get current state to update it
                final current = ref.read(runningContextProvider)!;
                var newOffsetOverrides = Map<String, int>.from(current.offsetOverrides);
                var newFollowUpOverrides = Map<String, int>.from(current.followUpOverrides);
                
                if (isTimedRelated && offset != null) {
                  newOffsetOverrides[tag.id] = offset;
                  newFollowUpOverrides[tag.id] = followUp;
                }
                
                final newTag = ContextTag.create(
                  name: name,
                  type: tag.type,
                  timedOffsetMinutes: isTimedRelated ? offset : tag.timedOffsetMinutes,
                  followUpMinutes: followUp > 0 ? followUp : tag.followUpMinutes,
                  dependsOnTagId: isRelative ? selectedDependsOnTagId : tag.dependsOnTagId,
                  triggerTagId: isMonitor ? selectedTriggerTagId : tag.triggerTagId,
                );
                
                final overrideTag = ContextTag(
                  id: tag.id,
                  name: newTag.name,
                  type: newTag.type,
                  timedOffsetMinutes: newTag.timedOffsetMinutes,
                  followUpMinutes: newTag.followUpMinutes,
                  dependsOnTagId: newTag.dependsOnTagId,
                  triggerTagId: newTag.triggerTagId,
                );
                
                var newTagOverrides = Map<String, ContextTag>.from(current.tagOverrides);
                newTagOverrides[tag.id] = overrideTag;

                notifier.updateState(current.copyWith(
                  offsetOverrides: newOffsetOverrides,
                  followUpOverrides: newFollowUpOverrides,
                  tagOverrides: newTagOverrides,
                ));

                if (isTimedRelated && !current.canceledAlarmTagIds.contains(tag.id)) {
                  notifier.rescheduleTagAlarm(tag, offset!);
                }
                
                Navigator.pop(ctx);
              },
              child: const Text('确认'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDurationDialog(RunningContextState ctxState, RunningContextNotifier notifier) {
    final ctrl = TextEditingController(text: ctxState.effectiveDurationMinutes.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('调整情境总时长'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: '总时长',
            suffixText: '分钟',
            helperText: '从情境开始时刻起算，修改后立即重新调度结束闹钟',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: () {
              final newDuration = int.tryParse(ctrl.text.trim());
              if (newDuration == null || newDuration <= 0) return;

              final newEndTime = ctxState.startTime.add(Duration(minutes: newDuration));
              final delay = newEndTime.difference(DateTime.now()).inMinutes;
              if (delay < 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('结束时间已过，请输入更大的值')),
                );
                return;
              }

              notifier.updateState(ctxState.copyWith(effectiveDurationMinutes: newDuration));
              NativeAlarmManager.cancelContextAlarmOnce(ctxState.setting.id);
              if (delay > 0) {
                NativeAlarmManager.setContextAlarmOnce(
                  id: ctxState.setting.id,
                  delayMinutes: delay,
                  contextName: '${ctxState.setting.name} - 时间到了',
                  alertType: 'end',
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );
  }

  void _showAddTagDialog(RunningContextState ctxState, RunningContextNotifier notifier) {
    ContextTagType selectedType = ContextTagType.staticReminder;
    String? selectedDependsOnTagId;
    final nameCtrl = TextEditingController();
    final offsetCtrl = TextEditingController(text: '10');
    final followUpCtrl = TextEditingController(text: '20');

    final availableParents = ctxState.workingTags;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('临时添加标签'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '标签名称'),
                  autofocus: true,
                ),
                const SizedBox(height: 12),
                const Text('类型', style: TextStyle(fontSize: 12, color: Colors.grey)),
                RadioGroup<ContextTagType>(
                  groupValue: selectedType,
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() {
                        selectedType = val;
                        selectedDependsOnTagId = null;
                      });
                    }
                  },
                  child: Column(
                    children: ContextTagType.values
                        .map((type) => RadioListTile<ContextTagType>(
                              title: Row(
                                children: [
                                  Icon(_typeIcon(type), size: 16, color: _typeColor(type)),
                                  const SizedBox(width: 6),
                                  Text(_typeName(type)),
                                ],
                              ),
                              value: type,
                              dense: true,
                            ))
                        .toList(),
                  ),
                ),
                if (selectedType == ContextTagType.relativeTimer && availableParents.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedDependsOnTagId,
                    decoration: const InputDecoration(
                      labelText: '依赖的活动',
                      helperText: '该活动确认后本计时开始',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('— 无（勾选时开始）—')),
                      ...availableParents.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                    ],
                    onChanged: (val) => setDialogState(() => selectedDependsOnTagId = val),
                  ),
                ],
                if (selectedType == ContextTagType.monitor && availableParents.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: null,
                    decoration: const InputDecoration(
                      labelText: '触发条件（可选）',
                      helperText: '勾选该标签后，本监控自动激活',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('— 无（立即激活）—')),
                      ...availableParents.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))),
                    ],
                    onChanged: (val) {},
                  ),
                ],
                if (selectedType == ContextTagType.timedReminder ||
                    selectedType == ContextTagType.relativeTimer) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: offsetCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: selectedType == ContextTagType.timedReminder
                          ? '情境开始后 N 分钟触发'
                          : (selectedDependsOnTagId != null
                              ? '活动开始后 N 分钟触发'
                              : '勾选后 N 分钟触发'),
                      suffixText: '分钟',
                    ),
                  ),
                  if (selectedType == ContextTagType.relativeTimer &&
                      selectedDependsOnTagId == null)
                    TextField(
                      controller: followUpCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: '确认后起床提醒（0=不安排）',
                        suffixText: '分钟',
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final offset = int.tryParse(offsetCtrl.text.trim());
                final followUp = (selectedType == ContextTagType.relativeTimer &&
                        selectedDependsOnTagId == null)
                    ? int.tryParse(followUpCtrl.text.trim())
                    : null;
                final newTag = ContextTag.create(
                  name: name,
                  type: selectedType,
                  timedOffsetMinutes:
                      (selectedType == ContextTagType.timedReminder ||
                              selectedType == ContextTagType.relativeTimer)
                          ? offset
                          : null,
                  followUpMinutes: followUp,
                  dependsOnTagId: selectedType == ContextTagType.relativeTimer
                      ? selectedDependsOnTagId
                      : null,
                );
                
                final current = ref.read(runningContextProvider)!;
                final newTempAdded = List<ContextTag>.from(current.tempAddedTags)..add(newTag);
                final newSelected = Set<String>.from(current.selectedTagIds)..add(newTag.id);
                
                notifier.updateState(current.copyWith(
                  tempAddedTags: newTempAdded,
                  selectedTagIds: newSelected,
                ));

                if (selectedType == ContextTagType.monitor) {
                  NativeAlarmManager.startScreenMonitor();
                }

                if (selectedType == ContextTagType.timedReminder && offset != null) {
                  final trigger = current.startTime.add(Duration(minutes: offset));
                  final delay = trigger.difference(DateTime.now()).inMinutes;
                  if (delay >= 0) {
                    NativeAlarmManager.setContextAlarmOnce(
                      id: 'tag_${newTag.id}',
                      delayMinutes: delay,
                      contextName: '${current.setting.name} - $name',
                      contextId: current.setting.id,
                    );
                    notifier.checkAndExtendEndTime(trigger);
                  }
                } else if (selectedType == ContextTagType.relativeTimer && offset != null) {
                  if (selectedDependsOnTagId != null) {
                    if (newSelected.contains(selectedDependsOnTagId)) {
                      NativeAlarmManager.setContextAlarmOnce(
                        id: 'tag_${newTag.id}',
                        delayMinutes: offset,
                        contextName: '${current.setting.name} - $name',
                        contextId: current.setting.id,
                      );
                      notifier.checkAndExtendEndTime(DateTime.now().add(Duration(minutes: offset)));
                    }
                  } else {
                    NativeAlarmManager.setContextAlarmOnce(
                      id: 'tag_${newTag.id}',
                      delayMinutes: offset,
                      contextName: '${current.setting.name} - $name',
                      contextId: current.setting.id,
                    );
                    notifier.checkAndExtendEndTime(DateTime.now().add(Duration(minutes: offset)));
                  }
                }
                Navigator.pop(ctx);
              },
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 构建 UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final ctxState = ref.watch(runningContextProvider);
    final notifier = ref.read(runningContextProvider.notifier);

    if (ctxState == null) {
      return const Scaffold(body: Center(child: Text('情境已结束或未启动')));
    }

    final grouped = <ContextTagType, List<ContextTag>>{};
    for (final tag in ctxState.workingTags) {
      grouped.putIfAbsent(tag.type, () => []).add(tag);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('执行: ${ctxState.setting.name}'),
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '开始: ${ctxState.startTime.hour}:${ctxState.startTime.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 16),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _showEditDurationDialog(ctxState, notifier),
                  icon: Icon(Icons.timer_outlined, size: 15, color: Colors.grey[600]),
                  label: Text(
                    '预计 ${ctxState.effectiveDurationMinutes} 分钟',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: [
                  for (final type in ContextTagType.values)
                    if (grouped[type]?.isNotEmpty == true)
                      _buildTypeSection(type, grouped[type]!, ctxState, notifier),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showAddTagDialog(ctxState, notifier),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('临时添加标签'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: ctxState.isEnding ? null : _endContext,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: Colors.redAccent,
                    ),
                    child: const Text(
                      '结束情境',
                      style: TextStyle(fontSize: 17, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── 分组区块 ─────────────────────────────────────────────────────────────────

  Widget _buildTypeSection(ContextTagType type, List<ContextTag> tags, RunningContextState ctxState, RunningContextNotifier notifier) {
    final color = _typeColor(type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 4),
          child: Row(
            children: [
              Icon(_typeIcon(type), size: 14, color: color),
              const SizedBox(width: 5),
              Text(
                _typeName(type),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
        ...tags.map((tag) => _buildTagCard(tag, color, ctxState, notifier)),
      ],
    );
  }

  // ─── 标签卡片 ─────────────────────────────────────────────────────────────────

  Widget _buildTagCard(ContextTag tag, Color typeColor, RunningContextState ctxState, RunningContextNotifier notifier) {
    final isSelected = ctxState.selectedTagIds.contains(tag.id);
    final isCanceled = ctxState.canceledAlarmTagIds.contains(tag.id);
    final hasTimed = tag.type == ContextTagType.timedReminder ||
        tag.type == ContextTagType.relativeTimer;
    final offset = ctxState.effectiveOffset(tag);

    String? timingLabel;
    bool isWaiting = false;

    if (tag.type == ContextTagType.timedReminder) {
      if (isSelected) {
        timingLabel = '已触发';
      } else if (isCanceled) {
        timingLabel = '闹钟已取消';
        isWaiting = true;
      } else {
        final triggerTime = ctxState.startTime.add(Duration(minutes: offset));
        final hh = triggerTime.hour.toString().padLeft(2, '0');
        final mm = triggerTime.minute.toString().padLeft(2, '0');
        timingLabel = '情境开始后 $offset 分钟触发 → 预计 $hh:$mm';
      }
    } else if (tag.type == ContextTagType.relativeTimer) {
      if (isSelected) {
        timingLabel = '已触发';
      } else if (isCanceled) {
        timingLabel = '闹钟已取消';
        isWaiting = true;
      } else if (tag.dependsOnTagId != null) {
        final parentName = ctxState.parentTagName(tag);
        if (ctxState.isParentActivityStarted(tag)) {
          timingLabel = '「$parentName」活动已触发，${offset}分钟后提醒';
        } else {
          timingLabel = '等待「$parentName」被触发...';
          isWaiting = true;
        }
      } else {
        final followUp = ctxState.effectiveFollowUp(tag);
        timingLabel = '触发后 $offset 分钟提醒';
        if (followUp > 0) {
          timingLabel = '$timingLabel（确认后 $followUp 分钟起床提醒）';
        }
      }
    } else if (tag.type == ContextTagType.monitor && tag.triggerTagId != null) {
      final triggerTag = ctxState.workingTags.where((t) => t.id == tag.triggerTagId).firstOrNull;
      final triggerName = triggerTag?.name ?? '触发条件';
      if (isSelected) {
        timingLabel = '由「$triggerName」触发，已激活';
      } else {
        timingLabel = '等待「$triggerName」被勾选后激活';
        isWaiting = true;
      }
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 3),
      elevation: isSelected ? 2 : 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? typeColor : Colors.grey.shade200,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: isWaiting ? Colors.grey.shade400 : typeColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
            ),
            Checkbox(
              value: isSelected,
              activeColor: typeColor,
              onChanged: (val) {
                if (val != null) notifier.onTagToggled(tag, val);
              },
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tag.name, style: const TextStyle(fontSize: 15)),
                    if (timingLabel != null)
                      Text(
                        timingLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: isWaiting ? Colors.grey[500] : typeColor,
                          fontStyle: isWaiting ? FontStyle.italic : FontStyle.normal,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (hasTimed && isCanceled)
              IconButton(
                icon: Icon(Icons.restore, size: 17, color: Colors.blue[400]),
                tooltip: '恢复闹钟排期',
                onPressed: () => notifier.restoreTagAlarm(tag),
              ),
            if (hasTimed && !isSelected && !isCanceled)
              IconButton(
                icon: Icon(Icons.cancel_outlined, size: 17, color: Colors.red[300]),
                tooltip: '取消闹钟排期',
                onPressed: () => notifier.cancelTagAlarm(tag),
              ),
            IconButton(
              icon: Icon(Icons.edit, size: 17, color: typeColor),
              tooltip: '修改标签',
              onPressed: () => _showEditTagDialog(tag, ctxState, notifier),
            ),
            IconButton(
              icon: Icon(Icons.remove_circle_outline,
                  size: 17, color: Colors.grey[400]),
              tooltip: '本次临时删除',
              onPressed: () => notifier.removeTagTemporarily(tag),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 类型辅助 ─────────────────────────────────────────────────────────────────

  Color _typeColor(ContextTagType type) {
    switch (type) {
      case ContextTagType.staticReminder:
        return Colors.blueGrey;
      case ContextTagType.timedReminder:
        return Colors.blue;
      case ContextTagType.monitor:
        return Colors.orange;
      case ContextTagType.relativeTimer:
        return Colors.green;
    }
  }

  IconData _typeIcon(ContextTagType type) {
    switch (type) {
      case ContextTagType.staticReminder:
        return Icons.check_circle_outline;
      case ContextTagType.timedReminder:
        return Icons.access_time_rounded;
      case ContextTagType.monitor:
        return Icons.visibility_outlined;
      case ContextTagType.relativeTimer:
        return Icons.link;
    }
  }

  String _typeName(ContextTagType type) {
    switch (type) {
      case ContextTagType.staticReminder:
        return '静态提醒';
      case ContextTagType.timedReminder:
        return '定时提醒';
      case ContextTagType.monitor:
        return '状态监控';
      case ContextTagType.relativeTimer:
        return '活动计时';
    }
  }
}

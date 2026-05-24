import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/context_setting.dart';
import '../../domain/models/context_tag.dart';
import '../../domain/models/context_log.dart';
import '../../data/repositories/context_repository.dart';
import '../../../../core/notifications/native_alarm_manager.dart';

class RunningContextState {
  final ContextSetting setting;
  final DateTime startTime;
  final List<ContextTag> contextTags;
  final Set<String> tempRemovedTagIds;
  final List<ContextTag> tempAddedTags;
  final Map<String, ContextTag> tagOverrides;
  final Map<String, int> offsetOverrides;
  final Map<String, int> followUpOverrides;
  final Set<String> selectedTagIds;
  final Set<String> canceledAlarmTagIds;
  final int effectiveDurationMinutes;
  final bool isEnding;

  RunningContextState({
    required this.setting,
    required this.startTime,
    required this.contextTags,
    this.tempRemovedTagIds = const {},
    this.tempAddedTags = const [],
    this.tagOverrides = const {},
    this.offsetOverrides = const {},
    this.followUpOverrides = const {},
    this.selectedTagIds = const {},
    this.canceledAlarmTagIds = const {},
    required this.effectiveDurationMinutes,
    this.isEnding = false,
  });

  RunningContextState copyWith({
    ContextSetting? setting,
    DateTime? startTime,
    List<ContextTag>? contextTags,
    Set<String>? tempRemovedTagIds,
    List<ContextTag>? tempAddedTags,
    Map<String, ContextTag>? tagOverrides,
    Map<String, int>? offsetOverrides,
    Map<String, int>? followUpOverrides,
    Set<String>? selectedTagIds,
    Set<String>? canceledAlarmTagIds,
    int? effectiveDurationMinutes,
    bool? isEnding,
  }) {
    return RunningContextState(
      setting: setting ?? this.setting,
      startTime: startTime ?? this.startTime,
      contextTags: contextTags ?? this.contextTags,
      tempRemovedTagIds: tempRemovedTagIds ?? this.tempRemovedTagIds,
      tempAddedTags: tempAddedTags ?? this.tempAddedTags,
      tagOverrides: tagOverrides ?? this.tagOverrides,
      offsetOverrides: offsetOverrides ?? this.offsetOverrides,
      followUpOverrides: followUpOverrides ?? this.followUpOverrides,
      selectedTagIds: selectedTagIds ?? this.selectedTagIds,
      canceledAlarmTagIds: canceledAlarmTagIds ?? this.canceledAlarmTagIds,
      effectiveDurationMinutes: effectiveDurationMinutes ?? this.effectiveDurationMinutes,
      isEnding: isEnding ?? this.isEnding,
    );
  }

  List<ContextTag> get workingTags {
    final base = contextTags.where((t) => !tempRemovedTagIds.contains(t.id));
    final list = [...base, ...tempAddedTags];
    return list.map((t) => tagOverrides[t.id] ?? t).toList();
  }

  int effectiveOffset(ContextTag tag) =>
      offsetOverrides[tag.id] ?? tag.timedOffsetMinutes ?? 0;

  int effectiveFollowUp(ContextTag tag) =>
      followUpOverrides[tag.id] ?? tag.followUpMinutes ?? 0;

  bool isParentActivityStarted(ContextTag tag) =>
      tag.dependsOnTagId != null && selectedTagIds.contains(tag.dependsOnTagId);

  String parentTagName(ContextTag tag) {
    if (tag.dependsOnTagId == null) return '';
    final parent = workingTags.where((t) => t.id == tag.dependsOnTagId).firstOrNull;
    return parent?.name ?? '未知活动';
  }
}

class RunningContextNotifier extends Notifier<RunningContextState?> {
  final ContextRepository _repository = ContextRepository();

  @override
  RunningContextState? build() {
    return null;
  }

  Future<void> startContext(ContextSetting setting) async {
    if (state != null) {
      await endContext(recordLog: false);
    }

    await NativeAlarmManager.cancelContextAlarmOnce(setting.id);
    await NativeAlarmManager.cancelContextAlarm(setting.id);

    final allTags = _repository.getAllTags();
    final contextTags = setting.activeTagIds
        .map((id) => allTags.firstWhere(
              (t) => t.id == id,
              orElse: () => ContextTag(id: '', name: '', type: ContextTagType.staticReminder),
            ))
        .where((t) => t.id.isNotEmpty)
        .toList();

    final selectedTagIds = <String>{};
    for (final tag in contextTags) {
      if (tag.type == ContextTagType.monitor && tag.triggerTagId == null) {
        selectedTagIds.add(tag.id);
      }
    }

    final startTime = DateTime.now();
    int effectiveDurationMinutes = setting.defaultDurationMinutes;

    state = RunningContextState(
      setting: setting,
      startTime: startTime,
      contextTags: contextTags,
      selectedTagIds: selectedTagIds,
      effectiveDurationMinutes: effectiveDurationMinutes,
    );

    final hasImmediateMonitor = contextTags.any(
      (t) => t.type == ContextTagType.monitor && t.triggerTagId == null,
    );
    if (hasImmediateMonitor) {
      await NativeAlarmManager.startScreenMonitor();
    }

    for (final tag in contextTags) {
      if (tag.type == ContextTagType.timedReminder) {
        final offset = tag.timedOffsetMinutes ?? 0;
        final triggerTime = startTime.add(Duration(minutes: offset));
        final delay = triggerTime.difference(DateTime.now()).inMinutes;
        if (delay >= 0) {
          await NativeAlarmManager.setContextAlarmOnce(
            id: 'tag_${tag.id}',
            delayMinutes: delay,
            contextName: '${setting.name} - ${tag.name}',
            contextId: setting.id,
          );
          final currentEnd = startTime.add(Duration(minutes: effectiveDurationMinutes));
          if (triggerTime.isAfter(currentEnd)) {
            effectiveDurationMinutes = triggerTime.difference(startTime).inMinutes + 3;
          }
        }
      } else if (tag.type == ContextTagType.relativeTimer) {
        if (tag.dependsOnTagId == null) {
          final offset = tag.timedOffsetMinutes ?? 0;
          final triggerTime = DateTime.now().add(Duration(minutes: offset));
          await NativeAlarmManager.setContextAlarmOnce(
            id: 'tag_${tag.id}',
            delayMinutes: offset,
            contextName: '${setting.name} - ${tag.name}',
            contextId: setting.id,
          );
          final currentEnd = startTime.add(Duration(minutes: effectiveDurationMinutes));
          if (triggerTime.isAfter(currentEnd)) {
            effectiveDurationMinutes = triggerTime.difference(startTime).inMinutes + 3;
          }
        }
      }
    }

    state = state!.copyWith(effectiveDurationMinutes: effectiveDurationMinutes);

    if (effectiveDurationMinutes > 0) {
      final newEndTime = startTime.add(Duration(minutes: effectiveDurationMinutes));
      final delay = newEndTime.difference(DateTime.now()).inMinutes;
      if (delay > 0) {
        await NativeAlarmManager.setContextAlarmOnce(
          id: setting.id,
          delayMinutes: delay,
          contextName: '${setting.name} - 时间到了',
          alertType: 'end',
        );
      }
    }
  }

  void updateState(RunningContextState newState) {
    state = newState;
  }

  bool checkAndExtendEndTime(DateTime newTriggerTime) {
    final current = state;
    if (current == null) return false;

    final currentEndTime = current.startTime.add(Duration(minutes: current.effectiveDurationMinutes));
    if (newTriggerTime.isAfter(currentEndTime)) {
      final newDuration = newTriggerTime.difference(current.startTime).inMinutes + 3;
      state = current.copyWith(effectiveDurationMinutes: newDuration);
      
      final newEndTime = current.startTime.add(Duration(minutes: newDuration));
      final delay = newEndTime.difference(DateTime.now()).inMinutes;
      
      NativeAlarmManager.cancelContextAlarmOnce(current.setting.id);
      if (delay > 0) {
        NativeAlarmManager.setContextAlarmOnce(
          id: current.setting.id,
          delayMinutes: delay,
          contextName: '${current.setting.name} - 时间到了',
          alertType: 'end',
        );
      }
      return true;
    }
    return false;
  }

  void scheduleActivityDependents(String parentTagId) {
    final current = state;
    if (current == null) return;

    for (final depTag in current.workingTags) {
      // BUG FIX: relativeTimer should ONLY be scheduled if it is NOT already triggered (selected)
      // and NOT manually canceled.
      if (depTag.type == ContextTagType.relativeTimer &&
          depTag.dependsOnTagId == parentTagId &&
          !current.selectedTagIds.contains(depTag.id) &&
          !current.canceledAlarmTagIds.contains(depTag.id)) {
        final offset = current.effectiveOffset(depTag);
        NativeAlarmManager.setContextAlarmOnce(
          id: 'tag_${depTag.id}',
          delayMinutes: offset,
          contextName: '${current.setting.name} - ${depTag.name}',
          contextId: current.setting.id,
        );
        checkAndExtendEndTime(DateTime.now().add(Duration(minutes: offset)));
      }
    }
  }

  void onTagTriggered(String tagId) {
    final current = state;
    if (current == null) return;
    if (current.selectedTagIds.contains(tagId)) return;

    final newSelected = Set<String>.from(current.selectedTagIds)..add(tagId);
    state = current.copyWith(selectedTagIds: newSelected);

    scheduleActivityDependents(tagId);

    bool shouldStartMonitor = false;
    for (final monitorTag in current.workingTags) {
      if (monitorTag.type == ContextTagType.monitor &&
          monitorTag.triggerTagId == tagId &&
          !newSelected.contains(monitorTag.id)) {
        newSelected.add(monitorTag.id);
        shouldStartMonitor = true;
      }
    }
    
    if (shouldStartMonitor) {
      state = current.copyWith(selectedTagIds: newSelected);
      NativeAlarmManager.startScreenMonitor();
    }
  }

  void onTagToggled(ContextTag tag, bool isSelected) {
    final current = state;
    if (current == null) return;

    if (isSelected) {
      if (tag.type == ContextTagType.timedReminder || tag.type == ContextTagType.relativeTimer) {
        NativeAlarmManager.cancelContextAlarmOnce('tag_${tag.id}');
        NativeAlarmManager.cancelContextAlarmOnce('followup_${tag.id}');
      }
      onTagTriggered(tag.id);
      
      if (tag.type == ContextTagType.monitor) {
        NativeAlarmManager.startScreenMonitor();
      }
    } else {
      final newSelected = Set<String>.from(current.selectedTagIds)..remove(tag.id);
      state = current.copyWith(selectedTagIds: newSelected);
      
      if (tag.type == ContextTagType.monitor) {
        final anyMonitorActive = current.workingTags.any(
          (t) => t.type == ContextTagType.monitor && newSelected.contains(t.id),
        );
        if (!anyMonitorActive) NativeAlarmManager.stopScreenMonitor();
      }
    }
  }

  void cancelTagAlarm(ContextTag tag) {
    final current = state;
    if (current == null) return;

    final newCanceled = Set<String>.from(current.canceledAlarmTagIds)..add(tag.id);
    state = current.copyWith(canceledAlarmTagIds: newCanceled);
    
    NativeAlarmManager.cancelContextAlarmOnce('tag_${tag.id}');
    NativeAlarmManager.cancelContextAlarmOnce('followup_${tag.id}');
  }

  void restoreTagAlarm(ContextTag tag) {
    final current = state;
    if (current == null) return;

    final newCanceled = Set<String>.from(current.canceledAlarmTagIds)..remove(tag.id);
    state = current.copyWith(canceledAlarmTagIds: newCanceled);
    
    rescheduleTagAlarm(tag, current.effectiveOffset(tag));
  }

  void rescheduleTagAlarm(ContextTag tag, int newOffset) {
    final current = state;
    if (current == null) return;

    final alarmId = 'tag_${tag.id}';
    NativeAlarmManager.cancelContextAlarmOnce(alarmId);
    if (tag.type == ContextTagType.timedReminder) {
      final trigger = current.startTime.add(Duration(minutes: newOffset));
      final delay = trigger.difference(DateTime.now()).inMinutes;
      if (delay >= 0) {
        NativeAlarmManager.setContextAlarmOnce(
          id: alarmId,
          delayMinutes: delay,
          contextName: '${current.setting.name} - ${tag.name}',
          contextId: current.setting.id,
        );
        checkAndExtendEndTime(trigger);
      }
    } else if (tag.type == ContextTagType.relativeTimer) {
      if (tag.dependsOnTagId != null) {
        if (current.isParentActivityStarted(tag)) {
          NativeAlarmManager.setContextAlarmOnce(
            id: alarmId,
            delayMinutes: newOffset,
            contextName: '${current.setting.name} - ${tag.name}',
            contextId: current.setting.id,
          );
          checkAndExtendEndTime(DateTime.now().add(Duration(minutes: newOffset)));
        }
      } else {
        NativeAlarmManager.setContextAlarmOnce(
          id: alarmId,
          delayMinutes: newOffset,
          contextName: '${current.setting.name} - ${tag.name}',
          contextId: current.setting.id,
        );
        checkAndExtendEndTime(DateTime.now().add(Duration(minutes: newOffset)));
      }
    }
  }

  void removeTagTemporarily(ContextTag tag) {
    final current = state;
    if (current == null) return;

    final wasTempAdded = current.tempAddedTags.any((t) => t.id == tag.id);
    
    List<ContextTag> newTempAdded = List.from(current.tempAddedTags);
    Set<String> newTempRemoved = Set.from(current.tempRemovedTagIds);
    Set<String> newSelected = Set.from(current.selectedTagIds);

    if (wasTempAdded) {
      newTempAdded.removeWhere((t) => t.id == tag.id);
    } else {
      newTempRemoved.add(tag.id);
    }

    if (newSelected.remove(tag.id)) {
      if (tag.type == ContextTagType.timedReminder || tag.type == ContextTagType.relativeTimer) {
        NativeAlarmManager.cancelContextAlarmOnce('tag_${tag.id}');
        NativeAlarmManager.cancelContextAlarmOnce('followup_${tag.id}');
      }
      if (tag.type == ContextTagType.monitor) {
        final anyMonitorActive = current.workingTags.where((t) => t.id != tag.id).any(
          (t) => t.type == ContextTagType.monitor && newSelected.contains(t.id),
        );
        if (!anyMonitorActive) NativeAlarmManager.stopScreenMonitor();
      }
    }

    state = current.copyWith(
      tempAddedTags: newTempAdded,
      tempRemovedTagIds: newTempRemoved,
      selectedTagIds: newSelected,
    );
  }

  void nativeContextStartHandler(String contextId) {
    final current = state;
    if (current == null) return;
    
    if (contextId.startsWith('tag_')) {
      final tagId = contextId.replaceFirst('tag_', '');
      final tag = current.workingTags.firstWhere(
        (t) => t.id == tagId,
        orElse: () => ContextTag(id: '', name: '', type: ContextTagType.staticReminder),
      );
      if (tag.id.isNotEmpty) {
        onTagTriggered(tagId);
        
        if (tag.type == ContextTagType.relativeTimer) {
          final followUp = current.effectiveFollowUp(tag);
          if (followUp > 0) {
            NativeAlarmManager.setContextAlarmOnce(
              id: 'followup_${tag.id}',
              delayMinutes: followUp,
              contextName: '${current.setting.name} - 起床时间到了！',
              contextId: current.setting.id,
            );
          }
        }
      }
    }
    NativeAlarmManager.cancelContextAlarmOnce(contextId);
  }

  Future<void> endContext({bool recordLog = true}) async {
    final current = state;
    if (current == null || current.isEnding) return;
    
    state = current.copyWith(isEnding: true);

    await NativeAlarmManager.stopScreenMonitor();
    await NativeAlarmManager.cancelContextAlarmOnce(current.setting.id);

    for (final tag in current.workingTags) {
      if (tag.type == ContextTagType.timedReminder || tag.type == ContextTagType.relativeTimer) {
        NativeAlarmManager.cancelContextAlarmOnce('tag_${tag.id}');
        NativeAlarmManager.cancelContextAlarmOnce('followup_${tag.id}');
      }
    }

    if (recordLog) {
      final endTime = DateTime.now();
      final duration = endTime.difference(current.startTime).inMinutes;
      final selectedTags = current.workingTags
          .where((t) => current.selectedTagIds.contains(t.id))
          .toList();

      final log = ContextLog(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        contextId: current.setting.name,
        startTime: current.startTime,
        endTime: endTime,
        durationMinutes: duration,
        selectedTags: selectedTags,
      );
      await _repository.addLog(log);
    }

    await NativeAlarmManager.setContextAlarm(
      id: current.setting.id,
      hour: current.setting.defaultTriggerHour,
      minute: current.setting.defaultTriggerMinute,
      contextName: current.setting.name,
    );

    state = null;
  }
}

final runningContextProvider = NotifierProvider<RunningContextNotifier, RunningContextState?>(() {
  return RunningContextNotifier();
});

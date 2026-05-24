import 'dart:io';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../../data/models/context_blueprint.dart';
import '../../data/models/action_rule.dart';
import '../../data/models/unified_log.dart';
import '../../data/repositories/context_repository.dart';
import '../../data/repositories/unified_log_repository.dart';
import '../../../../core/notifications/native_alarm_manager.dart';
import '../../../../core/storage/hive_storage.dart';

// ─── Repository Providers ────────────────────────────────────────────────────

final contextRepositoryProvider = Provider<ContextRepository>(
  (ref) => ContextRepository(Supabase.instance.client),
);

final unifiedLogRepositoryProvider = Provider<UnifiedLogRepository>(
  (ref) => UnifiedLogRepository(Supabase.instance.client),
);

// ─── Models ──────────────────────────────────────────────────────────────────

class TaskStatusInfo {
  final String status; // completed | failed | other
  final String? note;

  const TaskStatusInfo({required this.status, this.note});
}

class ActiveContextState {
  final String sessionId;
  final ContextBlueprint blueprint;
  final List<ActionRule> rules;
  final DateTime startTime;
  final Map<String, TaskStatusInfo> taskStatuses;
  final double? lastAnxiety;
  final String? recommendation;

  const ActiveContextState({
    required this.sessionId,
    required this.blueprint,
    required this.rules,
    required this.startTime,
    required this.taskStatuses,
    this.lastAnxiety,
    this.recommendation,
  });

  ActiveContextState copyWith({
    Map<String, TaskStatusInfo>? taskStatuses,
    double? lastAnxiety,
    String? recommendation,
  }) {
    return ActiveContextState(
      sessionId: sessionId,
      blueprint: blueprint,
      rules: rules,
      startTime: startTime,
      taskStatuses: taskStatuses ?? this.taskStatuses,
      lastAnxiety: lastAnxiety ?? this.lastAnxiety,
      recommendation: recommendation ?? this.recommendation,
    );
  }
}

// ─── Blueprints Provider ─────────────────────────────────────────────────────

class BlueprintsNotifier extends AsyncNotifier<List<ContextBlueprint>> {
  @override
  Future<List<ContextBlueprint>> build() async {
    final bps = await ref.read(contextRepositoryProvider).fetchActiveBlueprints();
    _scheduleBlueprintPrompts(bps);
    return bps;
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final bps = await ref.read(contextRepositoryProvider).fetchActiveBlueprints();
      _scheduleBlueprintPrompts(bps);
      return bps;
    });
  }

  void _scheduleBlueprintPrompts(List<ContextBlueprint> bps) {
    for (final bp in bps) {
      final conditions = bp.recognitionConditions['conditions'] as List<dynamic>? ?? [];
      for (final cond in conditions) {
        if (cond is Map<String, dynamic> && cond['type'] == 'time_range') {
          final isPrompt = cond['full_screen_prompt'] == true;
          if (isPrompt) {
            final startStr = cond['start'] as String?;
            if (startStr != null) {
              final parts = startStr.split(':');
              if (parts.length == 2) {
                final h = int.tryParse(parts[0]) ?? 21;
                final m = int.tryParse(parts[1]) ?? 30;
                NativeAlarmManager.setAlarm(
                  id: 'bedtime_${bp.blueprintId}',
                  hour: h,
                  minute: m,
                  message: '${bp.name}即将开始，1分钟后自动启动',
                );
              }
            }
          }
        }
      }
    }
  }
}

final blueprintsProvider =
    AsyncNotifierProvider<BlueprintsNotifier, List<ContextBlueprint>>(
  BlueprintsNotifier.new,
);

// ─── Active Context Notifier ─────────────────────────────────────────────────

class ContextNotifier extends Notifier<ActiveContextState?> {
  Process? _blockerProcess;
  final List<Process> _runningProcesses = [];
  bool _isScreenMonitorActive = false;
  Timer? _autoEndTimer;
  static const _keySessionId = 'ctx_session_id';
  static const _keyBlueprintId = 'ctx_blueprint_id';
  static const _keyStartTimeMs = 'ctx_start_time_ms';
  static final _dateFmt = DateFormat('yyyyMMdd');

  Box get _box => Hive.box(HiveStorage.contextSessionBox);
  ContextRepository get _ctxRepo => ref.read(contextRepositoryProvider);
  UnifiedLogRepository get _logRepo => ref.read(unifiedLogRepositoryProvider);

  @override
  ActiveContextState? build() {
    Future.microtask(_restoreFromHive);
    return null;
  }

  // ── Restore on app restart ────────────────────────────────────────────────

  Future<void> _restoreFromHive() async {
    final sessionId = _box.get(_keySessionId) as String?;
    if (sessionId == null) return;

    final blueprintId = _box.get(_keyBlueprintId) as String?;
    final startTimeMs = _box.get(_keyStartTimeMs) as int?;
    if (blueprintId == null || startTimeMs == null) return;

    final blueprint = await _ctxRepo.fetchBlueprint(blueprintId);
    if (blueprint == null) return;

    final rules = await _ctxRepo.fetchRulesForContext(blueprintId);
    final logs = await _logRepo.getLogsForSession(sessionId);

    // Reconstruct task statuses from Supabase logs (cross-device sync)
    final taskStatuses = <String, TaskStatusInfo>{};
    for (final log in logs.where((l) => l.recordType == 'task_progress')) {
      final taskId = log.payload['task_id'] as String?;
      if (taskId != null) {
        taskStatuses[taskId] = TaskStatusInfo(
          status: log.status,
          note: log.payload['note'] as String?,
        );
      }
    }

    // Reconstruct last anxiety + recommendation
    double? lastAnxiety;
    String? recommendation;
    final anxietyLogs =
        logs.where((l) => l.recordType == 'state_checkin').toList();
    if (anxietyLogs.isNotEmpty) {
      lastAnxiety =
          (anxietyLogs.last.payload['anxiety'] as num?)?.toDouble();
      if (lastAnxiety != null) {
        recommendation = _computeRecommendation(lastAnxiety, rules);
      }
    }

    state = ActiveContextState(
      sessionId: sessionId,
      blueprint: blueprint,
      rules: rules,
      startTime: DateTime.fromMillisecondsSinceEpoch(startTimeMs),
      taskStatuses: taskStatuses,
      lastAnxiety: lastAnxiety,
      recommendation: recommendation,
    );
  }

  // ── Activate ──────────────────────────────────────────────────────────────

  Future<void> activateContext(
      ContextBlueprint blueprint, List<ActionRule> rules) async {
    if (state != null) return;

    final sessionId = const Uuid().v4();
    final now = DateTime.now();

    await _logRepo.insertLog(UnifiedLog.create(
      recordType: 'context_switch',
      status: 'in_progress',
      contextSessionId: sessionId,
      payload: {
        'entered_blueprint_id': blueprint.blueprintId,
        'trigger_source': 'manual_ui',
      },
    ));

    await _scheduleContextAlarms(blueprint, rules, now);

    // Persist minimal session info to Hive for cross-restart resilience
    await _box.putAll({
      _keySessionId: sessionId,
      _keyBlueprintId: blueprint.blueprintId,
      _keyStartTimeMs: now.millisecondsSinceEpoch,
    });

    // Parse time_range from recognition conditions for auto-end timer
    final conditions = blueprint.recognitionConditions['conditions'] as List<dynamic>? ?? [];
    for (final cond in conditions) {
      if (cond is Map<String, dynamic> && cond['type'] == 'time_range') {
        final endStr = cond['end'] as String?;
        if (endStr != null) {
          final parts = endStr.split(':');
          if (parts.length == 2) {
            final h = int.tryParse(parts[0]) ?? 23;
            final m = int.tryParse(parts[1]) ?? 59;
            var endDt = DateTime(now.year, now.month, now.day, h, m, 59);
            // If the session starts close to midnight and ends early morning (cross-day)
            if (endDt.isBefore(now)) endDt = endDt.add(const Duration(days: 1));
            
            _autoEndTimer = Timer(endDt.difference(now), () {
              endContext(reason: 'auto_timeout');
            });
          }
        }
      }
    }

    // Execute context_start action rules
    for (final rule in rules) {
      if (rule.triggerConditions['type'] == 'context_start') {
        final action = rule.executionAction;
        final actionType = action['action_type'];
        if (actionType == 'start_process' && Platform.isWindows) {
          try {
            final path = action['path'] as String? ?? '';
            final argsRaw = action['args'] as List<dynamic>? ?? [];
            final args = argsRaw.map((e) => e.toString()).toList();
            if (path.isNotEmpty) {
              final proc = await Process.start(path, args);
              _runningProcesses.add(proc);
            }
          } catch (_) {}
        } else if (actionType == 'start_screen_monitor' && Platform.isAndroid) {
          await NativeAlarmManager.startScreenMonitor();
          _isScreenMonitorActive = true;
        }
      }
    }
  }

  // ── Update Task ───────────────────────────────────────────────────────────

  Future<void> updateTask(String taskId, String status,
      {String? note}) async {
    final current = state;
    if (current == null) return;

    await _logRepo.insertLog(UnifiedLog.create(
      recordType: 'task_progress',
      status: status,
      contextSessionId: current.sessionId,
      payload: {
        'task_id': taskId,
        if (note != null) 'note': note,
      },
    ));

    final updated = Map<String, TaskStatusInfo>.from(current.taskStatuses);
    updated[taskId] = TaskStatusInfo(status: status, note: note);
    state = current.copyWith(taskStatuses: updated);
  }

  // ── Anxiety Check-in ──────────────────────────────────────────────────────

  Future<void> checkInAnxiety(double value) async {
    final current = state;
    if (current == null) return;

    await _logRepo.insertLog(UnifiedLog.create(
      recordType: 'state_checkin',
      status: 'normal',
      contextSessionId: current.sessionId,
      payload: {'anxiety': value},
    ));

    final recommendation = _computeRecommendation(value, current.rules);

    final recRuleIdx = current.rules.indexWhere(
      (r) => r.executionAction['action_type'] == 'ui_recommendation',
    );
    if (recRuleIdx != -1) {
      await _logRepo.insertLog(UnifiedLog.create(
        recordType: 'rule_triggered',
        status: 'normal',
        contextSessionId: current.sessionId,
        payload: {
          'rule_id': current.rules[recRuleIdx].ruleId,
          'action_taken': 'ui_recommendation',
          'recommendation': recommendation,
          'anxiety': value,
        },
      ));
    }

    state = current.copyWith(lastAnxiety: value, recommendation: recommendation);
  }

  // ── End Context ───────────────────────────────────────────────────────────

  Future<void> endContext({String reason = 'manual'}) async {
    final current = state;
    if (current == null) return;

    final summary = <String, dynamic>{};
    for (final task in current.blueprint.expectedTasks) {
      final ts = current.taskStatuses[task.taskId];
      summary[task.taskId] = ts?.status ?? 'not_started';
      if (ts?.note != null) summary['${task.taskId}_note'] = ts!.note;
    }
    if (current.lastAnxiety != null) summary['anxiety_last'] = current.lastAnxiety;

    await _logRepo.insertLog(UnifiedLog.create(
      recordType: 'context_switch',
      status: reason == 'auto_timeout' ? 'abandoned' : 'completed',
      contextSessionId: current.sessionId,
      payload: {
        'exited_blueprint_id': current.blueprint.blueprintId,
        'reason': reason,
        'summary': summary,
      },
    ));

    // Cancel time-based alarms
    final today = _dateFmt.format(current.startTime);
    final tomorrow = _dateFmt
        .format(current.startTime.add(const Duration(days: 1)));
    await NativeAlarmManager.cancelScheduleAlarm('ctx_summary_$today');
    await NativeAlarmManager.cancelScheduleAlarm('ctx_autoend_$tomorrow');

    await _box.deleteAll([_keySessionId, _keyBlueprintId, _keyStartTimeMs]);
    state = null;

    for (final proc in _runningProcesses) {
      proc.kill();
    }
    _runningProcesses.clear();

    if (_isScreenMonitorActive) {
      await NativeAlarmManager.stopScreenMonitor();
      _isScreenMonitorActive = false;
    }

    _autoEndTimer?.cancel();
    _autoEndTimer = null;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<void> _scheduleContextAlarms(
    ContextBlueprint blueprint,
    List<ActionRule> rules,
    DateTime startTime,
  ) async {
    final now = DateTime.now();
    final today = _dateFmt.format(startTime);
    final tomorrow =
        _dateFmt.format(startTime.add(const Duration(days: 1)));

    for (final rule in rules) {
      final tc = rule.triggerConditions;
      if (tc['type'] != 'time_match') continue;

      final timeStr = tc['time'] as String?;
      if (timeStr == null) continue;
      final parts = timeStr.split(':');
      if (parts.length != 2) continue;

      final hour = int.tryParse(parts[0]) ?? 0;
      final minute = int.tryParse(parts[1]) ?? 0;
      final dayOffset = tc['day_offset'] as int? ?? 0;

      final alarmDt = DateTime(
        startTime.year,
        startTime.month,
        startTime.day + dayOffset,
        hour,
        minute,
      );

      if (alarmDt.isBefore(now)) continue; // skip past times

      final ea = rule.executionAction;
      final message =
          ea['content'] as String? ?? ea['title'] as String? ?? blueprint.name;

      final alarmId = dayOffset == 0
          ? 'ctx_summary_$today'
          : 'ctx_autoend_$tomorrow';

      await NativeAlarmManager.scheduleAt(
        id: alarmId,
        scheduledDate: alarmDt,
        message: message,
      );
    }
  }

  String _computeRecommendation(double anxiety, List<ActionRule> rules) {
    try {
      final recRule = rules.firstWhere(
        (r) => r.executionAction['action_type'] == 'ui_recommendation',
      );
      final ea = recRule.executionAction;
      final threshold = (ea['threshold'] as num?)?.toDouble() ?? 3.5;
      return anxiety > threshold
          ? (ea['above'] as String? ?? '断网看书')
          : (ea['below'] as String? ?? '看低多巴胺刺激类的学习视频');
    } catch (_) {
      return '请根据状态自行判断';
    }
  }
}

final contextProvider =
    NotifierProvider<ContextNotifier, ActiveContextState?>(
  ContextNotifier.new,
);

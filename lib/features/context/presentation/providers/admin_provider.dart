import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';
import '../../data/repositories/context_repository.dart';
import '../../data/repositories/unified_log_repository.dart';
import '../../../../core/storage/hive_storage.dart';
import 'context_provider.dart';

// ─── State ────────────────────────────────────────────────────────────────────

class AdminDraftState {
  final List<Map<String, dynamic>> blueprints;
  final List<Map<String, dynamic>> rules;
  final List<Map<String, dynamic>> logs;
  final bool isSyncing;
  final bool isLoadingLogs;
  final String? message;

  const AdminDraftState({
    this.blueprints = const [],
    this.rules = const [],
    this.logs = const [],
    this.isSyncing = false,
    this.isLoadingLogs = false,
    this.message,
  });

  AdminDraftState copyWith({
    List<Map<String, dynamic>>? blueprints,
    List<Map<String, dynamic>>? rules,
    List<Map<String, dynamic>>? logs,
    bool? isSyncing,
    bool? isLoadingLogs,
    String? message,
  }) {
    return AdminDraftState(
      blueprints: blueprints ?? this.blueprints,
      rules: rules ?? this.rules,
      logs: logs ?? this.logs,
      isSyncing: isSyncing ?? this.isSyncing,
      isLoadingLogs: isLoadingLogs ?? this.isLoadingLogs,
      message: message,
    );
  }
}

// ─── Notifier ─────────────────────────────────────────────────────────────────

class AdminNotifier extends Notifier<AdminDraftState> {
  static const _keyBlueprints = 'blueprints';
  static const _keyRules = 'rules';

  Box get _box => Hive.box(HiveStorage.adminDraftsBox);
  ContextRepository get _repo => ref.read(contextRepositoryProvider);
  UnifiedLogRepository get _logRepo => ref.read(unifiedLogRepositoryProvider);

  @override
  AdminDraftState build() {
    Future.microtask(_loadFromHive);
    return const AdminDraftState();
  }

  Future<void> _loadFromHive() async {
    final bpJson = _box.get(_keyBlueprints) as String?;
    final ruleJson = _box.get(_keyRules) as String?;

    final blueprints = bpJson != null
        ? List<Map<String, dynamic>>.from(
            (jsonDecode(bpJson) as List).map((e) => Map<String, dynamic>.from(e as Map)))
        : <Map<String, dynamic>>[];

    final rules = ruleJson != null
        ? List<Map<String, dynamic>>.from(
            (jsonDecode(ruleJson) as List).map((e) => Map<String, dynamic>.from(e as Map)))
        : <Map<String, dynamic>>[];

    state = state.copyWith(blueprints: blueprints, rules: rules);
  }

  void _saveDraftsToHive(
      List<Map<String, dynamic>> bps, List<Map<String, dynamic>> rules) {
    _box.put(_keyBlueprints, jsonEncode(bps));
    _box.put(_keyRules, jsonEncode(rules));
  }

  // ── Sync Down ─────────────────────────────────────────────────────────────

  Future<void> syncDown() async {
    state = state.copyWith(isSyncing: true, message: null);
    try {
      final bps = await _repo.fetchAllBlueprintsRaw();
      final rules = await _repo.fetchAllRulesRaw();
      _saveDraftsToHive(bps, rules);
      state = state.copyWith(
          blueprints: bps, rules: rules, isSyncing: false, message: '向下同步成功');
      ref.invalidate(blueprintsProvider);
    } catch (e) {
      state = state.copyWith(isSyncing: false, message: '向下同步失败: $e');
    }
  }

  // ── Sync Up Logs (Android: upload pending buffered logs) ──────────────────

  Future<String> syncUpLogs() async {
    try {
      final count = await _logRepo.syncPendingLogs();
      return count > 0 ? '已上传 $count 条记录' : '无待上传记录';
    } catch (e) {
      return '上传失败: $e';
    }
  }

  int get pendingLogCount => _logRepo.pendingCount;

  // ── Sync Up ───────────────────────────────────────────────────────────────

  Future<void> syncUp() async {
    state = state.copyWith(isSyncing: true, message: null);
    try {
      for (final bp in state.blueprints) {
        await _repo.upsertBlueprint(bp);
      }
      for (final rule in state.rules) {
        await _repo.upsertRule(rule);
      }
      state = state.copyWith(isSyncing: false, message: '向上同步成功');
      ref.invalidate(blueprintsProvider);
    } catch (e) {
      state = state.copyWith(isSyncing: false, message: '向上同步失败: $e');
    }
  }

  // ── Blueprint CRUD ────────────────────────────────────────────────────────

  void upsertBlueprint(Map<String, dynamic> data) {
    final updated = List<Map<String, dynamic>>.from(state.blueprints);
    final idx = updated.indexWhere(
        (b) => b['blueprint_id'] == data['blueprint_id']);
    if (idx >= 0) {
      updated[idx] = data;
    } else {
      updated.add(data);
    }
    _saveDraftsToHive(updated, state.rules);
    state = state.copyWith(blueprints: updated);
  }

  Future<void> deleteBlueprint(String blueprintId) async {
    try {
      await _repo.deleteBlueprint(blueprintId);
      final updated = state.blueprints.where((b) => b['blueprint_id'] != blueprintId).toList();
      _saveDraftsToHive(updated, state.rules);
      state = state.copyWith(blueprints: updated);
    } catch (e) {
      state = state.copyWith(message: '删除失败: $e');
    }
  }

  // ── Rule CRUD ─────────────────────────────────────────────────────────────

  void upsertRule(Map<String, dynamic> data) {
    final updated = List<Map<String, dynamic>>.from(state.rules);
    final idx =
        updated.indexWhere((r) => r['rule_id'] == data['rule_id']);
    if (idx >= 0) {
      updated[idx] = data;
    } else {
      updated.add(data);
    }
    _saveDraftsToHive(state.blueprints, updated);
    state = state.copyWith(rules: updated);
  }

  Future<void> deleteRule(String ruleId) async {
    try {
      await _repo.deleteRule(ruleId);
      final updated = state.rules.where((r) => r['rule_id'] != ruleId).toList();
      _saveDraftsToHive(state.blueprints, updated);
      state = state.copyWith(rules: updated);
    } catch (e) {
      state = state.copyWith(message: '删除失败: $e');
    }
  }

  // ── Log History ───────────────────────────────────────────────────────────

  Future<void> loadLogs({int limit = 200}) async {
    state = state.copyWith(isLoadingLogs: true);
    try {
      final logs = await _logRepo.fetchRecentLogsRaw(limit: limit);
      state = state.copyWith(logs: logs, isLoadingLogs: false);
    } catch (e) {
      state = state.copyWith(isLoadingLogs: false, message: '加载记录失败: $e');
    }
  }

  Future<void> updateLog(
      String logId, Map<String, dynamic> updatedData) async {
    await _logRepo.updateLogRaw(logId, updatedData);
    final updated = state.logs.map((l) {
      if (l['log_id'] == logId) {
        return Map<String, dynamic>.from(l)..addAll(updatedData);
      }
      return l;
    }).toList();
    state = state.copyWith(logs: updated);
  }

  Future<void> deleteLog(String logId) async {
    await _logRepo.deleteLog(logId);
    state = state.copyWith(
      logs: state.logs.where((l) => l['log_id'] != logId).toList(),
    );
  }

  static String newUuid() => const Uuid().v4();
}

final adminProvider =
    NotifierProvider<AdminNotifier, AdminDraftState>(AdminNotifier.new);

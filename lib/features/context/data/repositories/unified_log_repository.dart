import 'dart:convert';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/unified_log.dart';
import '../../../../core/storage/hive_storage.dart';

class UnifiedLogRepository {
  final SupabaseClient _client;

  UnifiedLogRepository(this._client);

  Box get _pendingBox => Hive.box(HiveStorage.pendingLogsBox);

  /// Buffer to Hive first (outbox pattern), then attempt immediate Supabase insert.
  /// If Supabase fails, the log stays in Hive and can be retried via [syncPendingLogs].
  Future<void> insertLog(UnifiedLog log) async {
    await _pendingBox.put(log.logId, jsonEncode(log.toMap()));
    try {
      await _client.from('unified_logs').insert(log.toMap());
      await _pendingBox.delete(log.logId);
    } catch (_) {
      // Keep in local buffer; will be retried on next syncPendingLogs call
    }
  }

  /// Re-upload all locally buffered logs that failed to reach Supabase.
  /// Returns the number of successfully uploaded logs.
  Future<int> syncPendingLogs() async {
    final keys = _pendingBox.keys.toList();
    int uploaded = 0;
    for (final key in keys) {
      final raw = _pendingBox.get(key) as String?;
      if (raw == null) continue;
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        await _client.from('unified_logs').upsert(map, onConflict: 'log_id');
        await _pendingBox.delete(key);
        uploaded++;
      } catch (_) {
        // Keep for the next sync attempt
      }
    }
    return uploaded;
  }

  int get pendingCount => _pendingBox.length;

  Future<List<UnifiedLog>> getLogsForSession(String sessionId) async {
    final response = await _client
        .from('unified_logs')
        .select()
        .eq('context_session_id', sessionId)
        .order('timestamp', ascending: true);

    return (response as List<dynamic>)
        .map((row) => UnifiedLog.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  // ── Admin CRUD ─────────────────────────────────────────────────────────────

  /// Fetch recent logs for the admin history view (most recent first).
  Future<List<Map<String, dynamic>>> fetchRecentLogsRaw({int limit = 200}) async {
    final response = await _client
        .from('unified_logs')
        .select()
        .order('timestamp', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response as List);
  }

  /// Update specific fields of a log record in Supabase.
  Future<void> updateLogRaw(
      String logId, Map<String, dynamic> data) async {
    await _client.from('unified_logs').update(data).eq('log_id', logId);
  }

  /// Hard-delete a log record from Supabase.
  Future<void> deleteLog(String logId) async {
    await _client.from('unified_logs').delete().eq('log_id', logId);
  }
}

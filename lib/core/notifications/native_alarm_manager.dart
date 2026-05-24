import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

class NativeAlarmManager {
  static const MethodChannel _channel = MethodChannel('lae_reminder/alarm');

  /// Initialize permissions if needed via native
  static Future<void> requestPermissions() async {
    await _channel.invokeMethod('requestPermissions');
  }

  /// Schedule an alarm
  static Future<void> setAlarm({
    required String id,
    required int hour,
    required int minute,
    required String message,
  }) async {
    await _channel.invokeMethod('setAlarm', {
      'id': id,
      'hour': hour,
      'minute': minute,
      'message': message,
    });
  }

  /// Cancel a specific alarm
  static Future<void> cancelAlarm(String id) async {
    await _channel.invokeMethod('cancelAlarm', {
      'id': id,
    });
  }

  /// Cancel all alarms in a given list of ids
  static Future<void> cancelAlarms(List<String> ids) async {
    await _channel.invokeMethod('cancelAlarms', {
      'ids': ids,
    });
  }

  /// Test alarm that triggers after [delaySeconds]
  static Future<void> testAlarm(int delaySeconds, String message) async {
    await _channel.invokeMethod('testAlarm', {
      'delaySeconds': delaySeconds,
      'message': message,
    });
  }

  /// Schedule a one-time alarm at a specific [scheduledDate].
  static Future<void> scheduleAt({
    required String id,
    required DateTime scheduledDate,
    required String message,
  }) async {
    await _channel.invokeMethod('scheduleAt', {
      'id': id,
      'triggerTimeMs': scheduledDate.millisecondsSinceEpoch,
      'message': message,
    });
  }

  /// Cancel a one-time schedule alarm by [id].
  static Future<void> cancelScheduleAlarm(String id) async {
    await _channel.invokeMethod('cancelScheduleAlarm', {
      'id': id,
    });
  }

  /// Start Android screen monitor service
  static Future<void> startScreenMonitor() async {
    await _channel.invokeMethod('startScreenMonitor');
  }

  /// Stop Android screen monitor service
  static Future<void> stopScreenMonitor() async {
    await _channel.invokeMethod('stopScreenMonitor');
  }

  /// Schedule a context trigger alarm (daily repeating)
  static Future<void> setContextAlarm({
    required String id,
    required int hour,
    required int minute,
    required String contextName,
  }) async {
    await _channel.invokeMethod('setContextAlarm', {
      'id': id,
      'hour': hour,
      'minute': minute,
      'contextName': contextName,
    });
  }

  /// Schedule a context trigger alarm once after [delayMinutes].
  /// [alertType] is 'start' or 'end' — controls the native alert UI mode.
  /// [contextId] should be provided for tag alarms (alertType='start') so that
  /// the native snooze logic can auto-extend the context end alarm when needed.
  /// For end alarms, [id] itself is the contextId and this parameter is unused.
  static Future<void> setContextAlarmOnce({
    required String id,
    required int delayMinutes,
    required String contextName,
    String alertType = 'start',
    String? contextId,
  }) async {
    await _channel.invokeMethod('setContextAlarmOnce', {
      'id': id,
      'delayMinutes': delayMinutes,
      'contextName': contextName,
      'alertType': alertType,
      if (contextId != null) 'contextId': contextId,
    });
  }

  /// Cancel a context trigger alarm (daily, uses scheduleContext requestCode)
  static Future<void> cancelContextAlarm(String id) async {
    await _channel.invokeMethod('cancelContextAlarm', {
      'id': id,
    });
  }

  /// Cancel a one-shot context trigger alarm (uses scheduleContextOnce requestCode).
  /// Use this to cancel snooze alarms and duration-end alarms.
  static Future<void> cancelContextAlarmOnce(String id) async {
    await _channel.invokeMethod('cancelContextAlarmOnce', {
      'id': id,
    });
  }

  /// Unified handler for all context-related native callbacks.
  /// Replaces the old separate setBedtimeStartHandler and setContextStartHandler
  /// methods which would overwrite each other's MethodCallHandler.
  static void setContextHandlers({
    void Function(String)? onBedtimeStart,
    void Function(String)? onContextStart,
    void Function(String)? onContextEnd,
  }) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onBedtimeStartRequested':
          final String bpId = call.arguments as String? ?? '';
          onBedtimeStart?.call(bpId);
          break;
        case 'onContextStartRequested':
          final String contextId = call.arguments as String? ?? '';
          onContextStart?.call(contextId);
          break;
        case 'onContextEndRequested':
          final String contextId = call.arguments as String? ?? '';
          onContextEnd?.call(contextId);
          break;
      }
    });
  }

  // ── Deprecated individual handlers (kept for reference) ──────────────────

  /// @deprecated Use [setContextHandlers] instead.
  /// Listen to bedtime start requests from Android Activity
  static void setBedtimeStartHandler(void Function(String) handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onBedtimeStartRequested') {
        final String bpId = call.arguments as String? ?? '';
        handler(bpId);
      }
    });
  }

  /// @deprecated Use [setContextHandlers] instead.
  /// Set handler for when Context is started from the native alert
  static void setContextStartHandler(void Function(String) handler) {
    _channel.setMethodCallHandler((call) async {
      // Need to handle both bedtime and context starts now
      if (call.method == 'onBedtimeStartRequested') {
        // Ignored here if setContextStartHandler overwrites it. 
        // We should really use a central dispatcher if there are multiple listeners.
      } else if (call.method == 'onContextStartRequested') {
        final String contextId = call.arguments as String? ?? '';
        handler(contextId);
      }
    });
  }
}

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
}

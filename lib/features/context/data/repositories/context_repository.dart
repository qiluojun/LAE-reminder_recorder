
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/storage/hive_storage.dart';
import '../../domain/models/context_setting.dart';
import '../../domain/models/context_tag.dart';
import '../../domain/models/context_log.dart';

class ContextRepository {
  final Box<ContextSetting> _settingsBox = Hive.box<ContextSetting>(HiveStorage.contextSettingsBox);
  final Box<ContextTag> _tagsBox = Hive.box<ContextTag>(HiveStorage.contextTagsBox);
  final Box<ContextLog> _logsBox = Hive.box<ContextLog>(HiveStorage.contextLogsBox);

  Future<void> initDefaultSettings() async {
    if (_settingsBox.isEmpty) {
      await _settingsBox.put('1', ContextSetting(
        id: '1',
        name: '早上起床后',
        defaultTriggerHour: 7,
        defaultTriggerMinute: 0,
        defaultDurationMinutes: 30,
        activeTagIds: [],
      ));
      await _settingsBox.put('2', ContextSetting(
        id: '2',
        name: '午睡前后',
        defaultTriggerHour: 13,
        defaultTriggerMinute: 0,
        defaultDurationMinutes: 60,
        activeTagIds: [],
      ));
      await _settingsBox.put('3', ContextSetting(
        id: '3',
        name: '晚饭后',
        defaultTriggerHour: 18,
        defaultTriggerMinute: 30,
        defaultDurationMinutes: 60,
        activeTagIds: [],
      ));
      await _settingsBox.put('4', ContextSetting(
        id: '4',
        name: '晚上睡前',
        defaultTriggerHour: 22,
        defaultTriggerMinute: 30,
        defaultDurationMinutes: 30,
        activeTagIds: [],
      ));
    }

    // Seed default placeholder tags if tag box is empty
    await initDefaultTags();
  }

  /// Populates placeholder tags for all 4 contexts if none exist yet.
  Future<void> initDefaultTags() async {
    if (_tagsBox.isNotEmpty) return;

    Future<ContextTag> addTag(ContextTag tag) async {
      await _tagsBox.put(tag.id, tag);
      await Future.delayed(const Duration(milliseconds: 2));
      return tag;
    }

    // ── 情境 1：早上起床后 ──────────────────────────────────────────────────────
    final ctx1Tags = <ContextTag>[
      await addTag(ContextTag.create(name: '洗漱完毕', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '吃早饭', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '检查日程', type: ContextTagType.timedReminder, timedOffsetMinutes: 10)),
      await addTag(ContextTag.create(name: '不要刷手机', type: ContextTagType.monitor)),
    ];

    // ── 情境 2：午睡前后（示范"活动计时"概念）───────────────────────────────────
    // "设定午睡闹钟"：情境开始后 1 分钟触发，用户点"开始"代表午睡活动已开始
    final napAlarmTag = await addTag(ContextTag.create(
      name: '设定午睡闹钟',
      type: ContextTagType.timedReminder,
      timedOffsetMinutes: 1,
    ));
    // "午睡起床提醒"：依赖"设定午睡闹钟"活动开始后 20 分钟触发
    final ctx2Tags = <ContextTag>[
      await addTag(ContextTag.create(name: '开始吃午饭', type: ContextTagType.monitor)),
      napAlarmTag,
      await addTag(ContextTag.create(
        name: '午睡起床提醒',
        type: ContextTagType.relativeTimer,
        timedOffsetMinutes: 20,
        dependsOnTagId: napAlarmTag.id,
      )),
      await addTag(ContextTag.create(name: '开始午睡', type: ContextTagType.monitor)),
    ];

    // ── 情境 3：晚饭后 ──────────────────────────────────────────────────────────
    final ctx3Tags = <ContextTag>[
      await addTag(ContextTag.create(name: '散步消化', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '准备明日计划', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '回顾今日', type: ContextTagType.timedReminder, timedOffsetMinutes: 20)),
      await addTag(ContextTag.create(name: '不要暴食', type: ContextTagType.monitor)),
    ];

    // ── 情境 4：晚上睡前 ────────────────────────────────────────────────────────
    final ctx4Tags = <ContextTag>[
      await addTag(ContextTag.create(name: '赶紧去洗澡', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '准备睡觉', type: ContextTagType.staticReminder)),
      await addTag(ContextTag.create(name: '关灯提醒', type: ContextTagType.timedReminder, timedOffsetMinutes: 20)),
      await addTag(ContextTag.create(name: '不要玩手机', type: ContextTagType.monitor)),
    ];

    // 将标签 ID 附加到对应情境
    for (final entry in {
      '1': ctx1Tags,
      '2': ctx2Tags,
      '3': ctx3Tags,
      '4': ctx4Tags,
    }.entries) {
      final setting = _settingsBox.get(entry.key);
      if (setting != null) {
        setting.activeTagIds = entry.value.map((t) => t.id).toList();
        await setting.save();
      }
    }
  }

  List<ContextSetting> getAllSettings() {
    return _settingsBox.values.toList();
  }

  ContextSetting? getSettingById(String id) {
    return _settingsBox.get(id);
  }

  Future<void> updateSetting(ContextSetting setting) async {
    await setting.save();
  }

  List<ContextTag> getAllTags() {
    return _tagsBox.values.toList();
  }

  List<ContextTag> getTagsByIds(List<String> ids) {
    return ids
        .map((id) => _tagsBox.get(id))
        .where((tag) => tag != null)
        .cast<ContextTag>()
        .toList();
  }

  Future<void> addTag(ContextTag tag) async {
    await _tagsBox.put(tag.id, tag);
  }

  Future<void> updateTag(ContextTag tag) async {
    await tag.save();
  }

  Future<void> deleteTag(String tagId) async {
    await _tagsBox.delete(tagId);
    // Also remove this tag from any settings that use it
    for (var setting in _settingsBox.values) {
      if (setting.activeTagIds.contains(tagId)) {
        setting.activeTagIds.remove(tagId);
        await setting.save();
      }
    }
  }

  List<ContextLog> getAllLogs() {
    return _logsBox.values.toList()..sort((a, b) => b.startTime.compareTo(a.startTime));
  }

  Future<void> addLog(ContextLog log) async {
    await _logsBox.put(log.id, log);
  }
}

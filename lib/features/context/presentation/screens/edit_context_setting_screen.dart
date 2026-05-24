import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/repositories/context_repository.dart';
import '../../domain/models/context_setting.dart';
import '../../domain/models/context_tag.dart';
import '../../../../core/notifications/native_alarm_manager.dart';

class EditContextSettingScreen extends StatefulWidget {
  final String settingId;
  const EditContextSettingScreen({super.key, required this.settingId});

  @override
  State<EditContextSettingScreen> createState() => _EditContextSettingScreenState();
}

class _EditContextSettingScreenState extends State<EditContextSettingScreen> {
  final _repository = ContextRepository();
  late TextEditingController _nameController;
  late TextEditingController _durationController;
  ContextSetting? _setting;
  List<ContextTag> _tags = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _durationController = TextEditingController();
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _loadData() {
    final setting = _repository.getSettingById(widget.settingId);
    if (setting == null) return;
    _setting = setting;
    _nameController.text = setting.name;
    _durationController.text = setting.defaultDurationMinutes.toString();
    _tags = _repository.getTagsByIds(setting.activeTagIds);
    setState(() {});
  }

  // ── Save all changes ───────────────────────────────────────────────────────

  Future<void> _saveAll() async {
    if (_setting == null) return;

    final newName = _nameController.text.trim();
    if (newName.isNotEmpty) {
      _setting!.name = newName;
    }

    final durationVal = int.tryParse(_durationController.text);
    if (durationVal != null && durationVal > 0) {
      _setting!.defaultDurationMinutes = durationVal;
    }

    await _repository.updateSetting(_setting!);

    // Update native alarm with current trigger time
    await NativeAlarmManager.setContextAlarm(
      id: _setting!.id,
      hour: _setting!.defaultTriggerHour,
      minute: _setting!.defaultTriggerMinute,
      contextName: _setting!.name,
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已保存'), duration: Duration(seconds: 1)),
      );
      Navigator.pop(context);
    }
  }

  // ── Change trigger time ────────────────────────────────────────────────────

  Future<void> _pickTriggerTime() async {
    if (_setting == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: _setting!.defaultTriggerTime,
    );
    if (picked != null) {
      _setting!.defaultTriggerTime = picked;
      setState(() {});
    }
  }

  // ── Tag management ─────────────────────────────────────────────────────────

  Future<void> _addTag() async {
    final result = await showDialog<_TagFormResult>(
      context: context,
      builder: (_) => _AddTagDialog(allTags: _tags),
    );
    if (result == null || _setting == null) return;

    final tag = ContextTag.create(
      name: result.name,
      type: result.type,
      timedOffsetMinutes: result.timedOffsetMinutes,
      dependsOnTagId: result.dependsOnTagId,
      triggerTagId: result.triggerTagId,
    );
    await _repository.addTag(tag);
    _setting!.activeTagIds.add(tag.id);
    await _repository.updateSetting(_setting!);
    _loadData();
  }

  Future<void> _editTag(ContextTag tag) async {
    final result = await showDialog<_TagFormResult>(
      context: context,
      builder: (_) => _EditTagDialog(tag: tag, allTags: _tags),
    );
    if (result == null) return;

    tag.name = result.name;
    tag.type = result.type;
    tag.timedOffsetMinutes = result.timedOffsetMinutes;
    // followUpMinutes preserved (legacy field, not editable via settings UI)
    tag.dependsOnTagId = result.dependsOnTagId;
    tag.triggerTagId = result.triggerTagId;
    await _repository.updateTag(tag);
    _loadData();
  }

  Future<void> _deleteTag(ContextTag tag) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除标签'),
        content: Text('确定要删除「${tag.name}」吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _repository.deleteTag(tag.id);
      _loadData();
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_setting == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final staticTags = _tags.where((t) => t.type == ContextTagType.staticReminder).toList();
    final timedTags = _tags.where((t) => t.type == ContextTagType.timedReminder).toList();
    final relativeTags = _tags.where((t) => t.type == ContextTagType.relativeTimer).toList();
    final monitorTags = _tags.where((t) => t.type == ContextTagType.monitor).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('编辑: ${_setting!.name}'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.save),
            label: const Text('保存'),
            onPressed: _saveAll,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Title ──
          _SectionHeader(title: '情境标题'),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              hintText: '输入情境标题',
              prefixIcon: Icon(Icons.edit_outlined),
            ),
          ),
          const SizedBox(height: 20),

          // ── Trigger time ──
          _SectionHeader(title: '触发时间'),
          const SizedBox(height: 6),
          Card(
            child: ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('默认触发时间'),
              trailing: Text(
                _setting!.defaultTriggerTime.format(context),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              onTap: _pickTriggerTime,
            ),
          ),
          const SizedBox(height: 20),

          // ── Duration ──
          _SectionHeader(title: '默认时长（分钟）'),
          const SizedBox(height: 6),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              hintText: '输入分钟数',
              prefixIcon: Icon(Icons.timelapse),
              suffixText: '分钟',
            ),
          ),
          const SizedBox(height: 24),

          // ── Tags ──
          Row(
            children: [
              _SectionHeader(title: '关联标签'),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增标签'),
                onPressed: _addTag,
              ),
            ],
          ),
          const SizedBox(height: 6),

          if (_tags.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text('暂无标签，点击"新增标签"添加', style: TextStyle(color: Colors.grey[500])),
              ),
            ),

          // Static Reminder tags
          if (staticTags.isNotEmpty) ...[
            _TagCategoryHeader(label: '静态提醒', icon: Icons.sticky_note_2_outlined, color: Colors.blueGrey),
            ...staticTags.map((tag) => _TagTile(
              tag: tag,
              allTags: _tags,
              onEdit: () => _editTag(tag),
              onDelete: () => _deleteTag(tag),
            )),
            const SizedBox(height: 12),
          ],

          // Timed Reminder tags
          if (timedTags.isNotEmpty) ...[
            _TagCategoryHeader(label: '定时提醒', icon: Icons.alarm, color: Colors.blue),
            ...timedTags.map((tag) => _TagTile(
              tag: tag,
              allTags: _tags,
              onEdit: () => _editTag(tag),
              onDelete: () => _deleteTag(tag),
            )),
            const SizedBox(height: 12),
          ],

          // Relative Timer tags (activity-linked)
          if (relativeTags.isNotEmpty) ...[
            _TagCategoryHeader(label: '活动计时', icon: Icons.link, color: Colors.green),
            ...relativeTags.map((tag) => _TagTile(
              tag: tag,
              allTags: _tags,
              onEdit: () => _editTag(tag),
              onDelete: () => _deleteTag(tag),
            )),
            const SizedBox(height: 12),
          ],

          // Monitor tags
          if (monitorTags.isNotEmpty) ...[
            _TagCategoryHeader(label: '状态监控', icon: Icons.visibility_outlined, color: Colors.orange),
            ...monitorTags.map((tag) => _TagTile(
              tag: tag,
              allTags: _tags,
              onEdit: () => _editTag(tag),
              onDelete: () => _deleteTag(tag),
            )),
          ],

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Helper Widgets
// ═══════════════════════════════════════════════════════════════════════════════

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .labelLarge
          ?.copyWith(color: Colors.grey[700], fontWeight: FontWeight.w600),
    );
  }
}

class _TagCategoryHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _TagCategoryHeader({required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

class _TagTile extends StatelessWidget {
  final ContextTag tag;
  final List<ContextTag> allTags;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _TagTile({required this.tag, required this.allTags, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    String subtitle = '';
    if (tag.type == ContextTagType.timedReminder && tag.timedOffsetMinutes != null) {
      subtitle = '情境开始后 ${tag.timedOffsetMinutes} 分钟提醒';
    } else if (tag.type == ContextTagType.relativeTimer) {
      if (tag.dependsOnTagId != null) {
        final parentTag = allTags.where((t) => t.id == tag.dependsOnTagId).firstOrNull;
        final parentName = parentTag?.name ?? '未知活动';
        final offset = tag.timedOffsetMinutes ?? 0;
        subtitle = '「$parentName」活动开始后 $offset 分钟提醒';
      } else if (tag.timedOffsetMinutes != null) {
        subtitle = '勾选后 ${tag.timedOffsetMinutes} 分钟提醒';
      }
    } else if (tag.type == ContextTagType.monitor && tag.triggerTagId != null) {
      final triggerTag = allTags.where((t) => t.id == tag.triggerTagId).firstOrNull;
      subtitle = '由「${triggerTag?.name ?? '?'}」触发后激活';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        dense: true,
        title: Text(tag.name),
        subtitle: subtitle.isNotEmpty ? Text(subtitle, style: const TextStyle(fontSize: 12)) : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18),
              tooltip: '编辑',
              onPressed: onEdit,
            ),
            IconButton(
              icon: Icon(Icons.delete_outline, size: 18, color: Colors.red[300]),
              tooltip: '删除',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Tag Form Result DTO
// ═══════════════════════════════════════════════════════════════════════════════

class _TagFormResult {
  final String name;
  final ContextTagType type;
  final int? timedOffsetMinutes;
  final String? dependsOnTagId;
  final String? triggerTagId;
  const _TagFormResult({
    required this.name,
    required this.type,
    this.timedOffsetMinutes,
    this.dependsOnTagId,
    this.triggerTagId,
  });
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Add Tag Dialog
// ═══════════════════════════════════════════════════════════════════════════════

class _AddTagDialog extends StatefulWidget {
  final List<ContextTag> allTags;
  const _AddTagDialog({required this.allTags});

  @override
  State<_AddTagDialog> createState() => _AddTagDialogState();
}

class _AddTagDialogState extends State<_AddTagDialog> {
  final _nameCtrl = TextEditingController();
  final _offsetCtrl = TextEditingController();
  ContextTagType _selectedType = ContextTagType.staticReminder;
  String? _selectedDependsOnTagId;
  String? _selectedTriggerTagId;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _offsetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTimedRelated = _selectedType == ContextTagType.timedReminder ||
        _selectedType == ContextTagType.relativeTimer;
    final isRelative = _selectedType == ContextTagType.relativeTimer;
    final isMonitor = _selectedType == ContextTagType.monitor;
    final availableParents = widget.allTags;

    return AlertDialog(
      title: const Text('新增标签'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: '标签名称', hintText: '例如：午睡起床提醒'),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<ContextTagType>(
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: '标签类型'),
              items: const [
                DropdownMenuItem(value: ContextTagType.staticReminder, child: Text('静态提醒')),
                DropdownMenuItem(value: ContextTagType.timedReminder, child: Text('定时提醒（情境开始后计时）')),
                DropdownMenuItem(value: ContextTagType.relativeTimer, child: Text('活动计时（依赖某活动开始）')),
                DropdownMenuItem(value: ContextTagType.monitor, child: Text('状态监控')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedType = val;
                    _selectedDependsOnTagId = null;
                    _selectedTriggerTagId = null;
                  });
                }
              },
            ),
            if (isRelative && availableParents.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _selectedDependsOnTagId,
                decoration: const InputDecoration(
                  labelText: '依赖的活动',
                  helperText: '该活动被确认后，本计时开始',
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('— 选择依赖活动 —')),
                  ...availableParents.map((t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name),
                  )),
                ],
                onChanged: (val) => setState(() => _selectedDependsOnTagId = val),
              ),
            ],
            if (isRelative && availableParents.isEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '⚠ 当前情境无可选的依赖标签，请先添加其他标签。',
                style: TextStyle(fontSize: 12, color: Colors.orange[700]),
              ),
            ],
            if (isMonitor && widget.allTags.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _selectedTriggerTagId,
                decoration: const InputDecoration(
                  labelText: '触发条件（可选）',
                  helperText: '勾选该标签后，本监控自动激活；留空则立即开启',
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('— 无（立即激活）—')),
                  ...widget.allTags.map((t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name),
                  )),
                ],
                onChanged: (val) => setState(() => _selectedTriggerTagId = val),
              ),
            ],
            if (isTimedRelated) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _offsetCtrl,
                decoration: InputDecoration(
                  labelText: isRelative ? '活动开始后多少分钟提醒' : '情境开始后多少分钟提醒',
                  hintText: '输入分钟数',
                  suffixText: '分钟',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            int? offset;
            if (isTimedRelated) {
              offset = int.tryParse(_offsetCtrl.text);
            }
            Navigator.pop(context, _TagFormResult(
              name: name,
              type: _selectedType,
              timedOffsetMinutes: offset,
              dependsOnTagId: isRelative ? _selectedDependsOnTagId : null,
              triggerTagId: isMonitor ? _selectedTriggerTagId : null,
            ));
          },
          child: const Text('添加'),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
//  Edit Tag Dialog
// ═══════════════════════════════════════════════════════════════════════════════

class _EditTagDialog extends StatefulWidget {
  final ContextTag tag;
  final List<ContextTag> allTags;
  const _EditTagDialog({required this.tag, required this.allTags});

  @override
  State<_EditTagDialog> createState() => _EditTagDialogState();
}

class _EditTagDialogState extends State<_EditTagDialog> {
  late TextEditingController _nameCtrl;
  late TextEditingController _offsetCtrl;
  late ContextTagType _selectedType;
  String? _selectedDependsOnTagId;
  String? _selectedTriggerTagId;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.tag.name);
    _offsetCtrl = TextEditingController(
      text: widget.tag.timedOffsetMinutes?.toString() ?? '',
    );
    _selectedType = widget.tag.type;
    _selectedDependsOnTagId = widget.tag.dependsOnTagId;
    _selectedTriggerTagId = widget.tag.triggerTagId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _offsetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTimedRelated = _selectedType == ContextTagType.timedReminder ||
        _selectedType == ContextTagType.relativeTimer;
    final isRelative = _selectedType == ContextTagType.relativeTimer;
    final isMonitor = _selectedType == ContextTagType.monitor;

    // Exclude current tag from dependency/trigger options (avoid self-reference)
    final otherTags = widget.allTags.where((t) => t.id != widget.tag.id).toList();
    final availableParents = otherTags;

    return AlertDialog(
      title: const Text('编辑标签'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: '标签名称'),
              autofocus: true,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<ContextTagType>(
              initialValue: _selectedType,
              decoration: const InputDecoration(labelText: '标签类型'),
              items: const [
                DropdownMenuItem(value: ContextTagType.staticReminder, child: Text('静态提醒')),
                DropdownMenuItem(value: ContextTagType.timedReminder, child: Text('定时提醒（情境开始后计时）')),
                DropdownMenuItem(value: ContextTagType.relativeTimer, child: Text('活动计时（依赖某活动开始）')),
                DropdownMenuItem(value: ContextTagType.monitor, child: Text('状态监控')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedType = val;
                    if (val != ContextTagType.relativeTimer) {
                      _selectedDependsOnTagId = null;
                    }
                    if (val != ContextTagType.monitor) {
                      _selectedTriggerTagId = null;
                    }
                  });
                }
              },
            ),
            if (isRelative && availableParents.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: availableParents.any((t) => t.id == _selectedDependsOnTagId)
                    ? _selectedDependsOnTagId
                    : null,
                decoration: const InputDecoration(
                  labelText: '依赖的活动',
                  helperText: '该活动被确认后，本计时开始',
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('— 选择依赖活动 —')),
                  ...availableParents.map((t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name),
                  )),
                ],
                onChanged: (val) => setState(() => _selectedDependsOnTagId = val),
              ),
            ],
            if (isRelative && availableParents.isEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '⚠ 当前情境无可选的「定时提醒」标签。',
                style: TextStyle(fontSize: 12, color: Colors.orange[700]),
              ),
            ],
            if (isMonitor && otherTags.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: otherTags.any((t) => t.id == _selectedTriggerTagId)
                    ? _selectedTriggerTagId
                    : null,
                decoration: const InputDecoration(
                  labelText: '触发条件（可选）',
                  helperText: '勾选该标签后，本监控自动激活；留空则立即开启',
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('— 无（立即激活）—')),
                  ...otherTags.map((t) => DropdownMenuItem(
                    value: t.id,
                    child: Text(t.name),
                  )),
                ],
                onChanged: (val) => setState(() => _selectedTriggerTagId = val),
              ),
            ],
            if (isTimedRelated) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _offsetCtrl,
                decoration: InputDecoration(
                  labelText: isRelative ? '活动开始后多少分钟提醒' : '情境开始后多少分钟提醒',
                  suffixText: '分钟',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            int? offset;
            if (isTimedRelated) {
              offset = int.tryParse(_offsetCtrl.text);
            }
            Navigator.pop(context, _TagFormResult(
              name: name,
              type: _selectedType,
              timedOffsetMinutes: offset,
              dependsOnTagId: isRelative ? _selectedDependsOnTagId : null,
              triggerTagId: isMonitor ? _selectedTriggerTagId : null,
            ));
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}

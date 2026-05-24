import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/admin_provider.dart';

class RuleEditScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? existing;

  const RuleEditScreen({super.key, this.existing});

  @override
  ConsumerState<RuleEditScreen> createState() => _RuleEditScreenState();
}

class _RuleEditScreenState extends ConsumerState<RuleEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _jsonCtrl;

  @override
  void initState() {
    super.initState();
    final d = widget.existing != null
        ? Map<String, dynamic>.from(widget.existing!)
        : {
            'name': '新规则',
            'is_active': true,
            'bind_target': {'context_id': 'uuid'},
            'trigger_conditions': {'type': 'time_match', 'time': '23:20'},
            'execution_action': {'action_type': 'ui_recommendation', 'above': '...', 'below': '...'},
          };
    _jsonCtrl = TextEditingController(text: _prettyJson(d));
  }

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  String _prettyJson(dynamic value) {
    if (value == null) return '{}';
    if (value is String) {
      try {
        return const JsonEncoder.withIndent('  ').convert(jsonDecode(value));
      } catch (_) {
        return value;
      }
    }
    return const JsonEncoder.withIndent('  ').convert(value);
  }

  String? _validateJson(String? value) {
    if (value == null || value.trim().isEmpty) return '不能为空';
    try {
      jsonDecode(value);
      return null;
    } catch (_) {
      return '无效的 JSON 格式';
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    try {
      final data = jsonDecode(_jsonCtrl.text) as Map<String, dynamic>;
      
      final isNew = widget.existing == null;
      data['rule_id'] = widget.existing?['rule_id'] ?? AdminNotifier.newUuid();
      if (widget.existing != null) {
        data['created_at'] = widget.existing!['created_at'];
      } else {
        data['created_at'] ??= DateTime.now().toUtc().toIso8601String();
      }

      ref.read(adminProvider.notifier).upsertRule(data);
      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isNew ? '已新增（记得向上同步）' : '已更新（记得向上同步）')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('保存失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? '新增行为规则' : '编辑行为规则'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('保存草稿'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // JSON Object Editor
            TextFormField(
              controller: _jsonCtrl,
              decoration: const InputDecoration(
                labelText: '完整 JSON 配置',
                border: OutlineInputBorder(),
              ),
              maxLines: 25,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              validator: _validateJson,
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

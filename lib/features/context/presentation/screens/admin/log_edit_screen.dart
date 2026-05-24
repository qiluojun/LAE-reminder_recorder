import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/admin_provider.dart';

class LogEditScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> log;

  const LogEditScreen({super.key, required this.log});

  @override
  ConsumerState<LogEditScreen> createState() => _LogEditScreenState();
}

class _LogEditScreenState extends ConsumerState<LogEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _recordTypeCtrl;
  late final TextEditingController _statusCtrl;
  late final TextEditingController _sessionIdCtrl;
  late final TextEditingController _payloadCtrl;

  static final _dtFmt = DateFormat('yyyy-MM-dd HH:mm:ss');

  @override
  void initState() {
    super.initState();
    final d = widget.log;
    _recordTypeCtrl =
        TextEditingController(text: d['record_type'] as String? ?? '');
    _statusCtrl =
        TextEditingController(text: d['status'] as String? ?? '');
    _sessionIdCtrl =
        TextEditingController(text: d['context_session_id'] as String? ?? '');
    _payloadCtrl =
        TextEditingController(text: _prettyJson(d['payload']));
  }

  @override
  void dispose() {
    _recordTypeCtrl.dispose();
    _statusCtrl.dispose();
    _sessionIdCtrl.dispose();
    _payloadCtrl.dispose();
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

  String _formatTimestamp(dynamic ts) {
    if (ts == null) return '-';
    final ms = ts is int ? ts : int.tryParse(ts.toString()) ?? 0;
    return _dtFmt.format(DateTime.fromMillisecondsSinceEpoch(ms));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final updatedData = <String, dynamic>{
      'record_type': _recordTypeCtrl.text.trim(),
      'status': _statusCtrl.text.trim(),
      'context_session_id': _sessionIdCtrl.text.trim().isEmpty
          ? null
          : _sessionIdCtrl.text.trim(),
      'payload': jsonDecode(_payloadCtrl.text),
    };

    try {
      await ref
          .read(adminProvider.notifier)
          .updateLog(widget.log['log_id'] as String, updatedData);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('记录已更新')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final logId = widget.log['log_id'] as String? ?? '-';
    final ts = _formatTimestamp(widget.log['timestamp']);

    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑记录'),
        actions: [
          TextButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Read-only info
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('log_id  ',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[600])),
                        Expanded(
                          child: SelectableText(
                            logId,
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 11),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          tooltip: '复制 ID',
                          onPressed: () =>
                              Clipboard.setData(ClipboardData(text: logId)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '时间: $ts',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // record_type
            TextFormField(
              controller: _recordTypeCtrl,
              decoration: const InputDecoration(
                labelText: 'record_type *',
                border: OutlineInputBorder(),
                hintText:
                    'context_switch | task_progress | state_checkin | rule_triggered',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? '不能为空' : null,
            ),
            const SizedBox(height: 16),

            // status
            TextFormField(
              controller: _statusCtrl,
              decoration: const InputDecoration(
                labelText: 'status *',
                border: OutlineInputBorder(),
                hintText:
                    'in_progress | completed | failed | normal | abandoned | other',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? '不能为空' : null,
            ),
            const SizedBox(height: 16),

            // context_session_id
            TextFormField(
              controller: _sessionIdCtrl,
              decoration: const InputDecoration(
                labelText: 'context_session_id（可选）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // payload
            Text('payload', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            TextFormField(
              controller: _payloadCtrl,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              maxLines: 10,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              validator: _validateJson,
            ),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

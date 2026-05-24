import 'package:flutter/material.dart';
import '../../data/repositories/context_repository.dart';
import '../../domain/models/context_setting.dart';
import 'edit_context_setting_screen.dart';

class ContextSettingsScreen extends StatefulWidget {
  const ContextSettingsScreen({super.key});

  @override
  State<ContextSettingsScreen> createState() => _ContextSettingsScreenState();
}

class _ContextSettingsScreenState extends State<ContextSettingsScreen> {
  final _repository = ContextRepository();
  List<ContextSetting> _settings = [];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  void _loadSettings() {
    setState(() {
      _settings = _repository.getAllSettings();
    });
  }

  String _formatTime(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('情境设置'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _settings.length,
        itemBuilder: (context, index) {
          final setting = _settings[index];
          final tagCount = setting.activeTagIds.length;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              title: Text(
                setting.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '触发: ${_formatTime(setting.defaultTriggerHour, setting.defaultTriggerMinute)}'
                  '  ·  时长: ${setting.defaultDurationMinutes}分钟'
                  '  ·  标签: $tagCount个',
                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EditContextSettingScreen(settingId: setting.id),
                  ),
                ).then((_) => _loadSettings());
              },
            ),
          );
        },
      ),
    );
  }
}

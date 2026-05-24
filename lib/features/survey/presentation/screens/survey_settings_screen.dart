import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import '../providers/survey_provider.dart';

class SurveySettingsScreen extends ConsumerStatefulWidget {
  const SurveySettingsScreen({super.key});

  @override
  ConsumerState<SurveySettingsScreen> createState() => _SurveySettingsScreenState();
}

class _SurveySettingsScreenState extends ConsumerState<SurveySettingsScreen> {
  final Map<String, TimeOfDay> _times = {};

  @override
  void initState() {
    super.initState();
    _loadTimes();
  }

  Future<void> _loadTimes() async {
    final prefs = await SharedPreferences.getInstance();
    final blueprints = ref.read(surveyBlueprintsProvider);
    
    setState(() {
      for (final bp in blueprints) {
        if (bp.triggerType == 'time_scheduled') {
          final hour = prefs.getInt('survey_time_${bp.id}_hour') ?? 8;
          final min = prefs.getInt('survey_time_${bp.id}_minute') ?? 0;
          _times[bp.id] = TimeOfDay(hour: hour, minute: min);
        }
      }
    });
  }

  Future<void> _pickTime(String id) async {
    final current = _times[id] ?? const TimeOfDay(hour: 8, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
    );
    if (picked != null) {
      setState(() {
        _times[id] = picked;
      });
      await _saveTime(id, picked);
    }
  }

  Future<void> _saveTime(String id, TimeOfDay time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('survey_time_${id}_hour', time.hour);
    await prefs.setInt('survey_time_${id}_minute', time.minute);
    
    // Maintain active ids list for Android native to read
    List<String> activeIds = prefs.getStringList('survey_active_ids') ?? [];
    if (!activeIds.contains(id)) {
      activeIds.add(id);
      await prefs.setStringList('survey_active_ids', activeIds);
    }

    // Call native channel to refresh notifications
    const channel = MethodChannel('lae_reminder/survey');
    try {
      await channel.invokeMethod('refresh_notifications');
    } catch (e) {
      print('Failed to refresh notifications: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final blueprints = ref.watch(surveyBlueprintsProvider)
        .where((bp) => bp.triggerType == 'time_scheduled')
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('问卷时间设置')),
      body: blueprints.isEmpty 
          ? const Center(child: Text('暂无定时问卷'))
          : ListView.builder(
              itemCount: blueprints.length,
              itemBuilder: (context, index) {
                final bp = blueprints[index];
                final time = _times[bp.id] ?? const TimeOfDay(hour: 8, minute: 0);
                return ListTile(
                  title: Text(bp.title),
                  subtitle: Text('触发时间: ${time.format(context)}'),
                  trailing: const Icon(Icons.access_time),
                  onTap: () => _pickTime(bp.id),
                );
              },
            ),
    );
  }
}

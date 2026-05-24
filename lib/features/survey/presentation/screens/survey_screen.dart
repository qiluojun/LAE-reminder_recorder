import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../providers/survey_provider.dart';
import '../../domain/models/survey_response.dart';

class SurveyScreen extends ConsumerStatefulWidget {
  final String blueprintId;
  const SurveyScreen({super.key, required this.blueprintId});

  @override
  ConsumerState<SurveyScreen> createState() => _SurveyScreenState();
}

class _SurveyScreenState extends ConsumerState<SurveyScreen> {
  final Map<String, dynamic> _answers = {};

  @override
  Widget build(BuildContext context) {
    final blueprints = ref.watch(surveyBlueprintsProvider);
    final bp = blueprints.firstWhere(
      (b) => b.id == widget.blueprintId, 
      orElse: () => throw Exception('Blueprint not found'),
    );

    return Scaffold(
      appBar: AppBar(title: Text(bp.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ...bp.questions.map((q) => _buildQuestionWidget(q)),
          const SizedBox(height: 32),
          ElevatedButton(
            onPressed: () => _submit(context, bp.id),
            child: const Text('提交'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionWidget(dynamic question) {
    final qMap = question as Map<String, dynamic>;
    final id = qMap['id'] as String;
    final type = qMap['type'] as String;
    final prompt = qMap['prompt'] as String;
    final isOptional = qMap['optional'] == true;

    Widget inputWidget;
    switch (type) {
      case 'text':
        {
          inputWidget = TextField(
            onChanged: (val) => _answers[id] = val,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: isOptional ? '（选填，可跳过）' : null,
            ),
            maxLines: null,
          );
        }
        break;

      case 'rating':
        {
          final minVal = (qMap['min'] as num?)?.toDouble() ?? 1.0;
          final maxVal = (qMap['max'] as num?)?.toDouble() ?? 5.0;
          final divisions = (maxVal - minVal).toInt();
          final cur = (_answers[id] as double?) ?? minVal;
          inputWidget = Column(
            children: [
              Slider(
                value: cur,
                min: minVal,
                max: maxVal,
                divisions: divisions,
                label: cur.toInt().toString(),
                onChanged: (val) => setState(() => _answers[id] = val),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${minVal.toInt()} 分（最差）',
                      style: Theme.of(context).textTheme.bodySmall),
                  Text('当前：${cur.toInt()} 分',
                      style: Theme.of(context).textTheme.bodyMedium),
                  Text('${maxVal.toInt()} 分（最好）',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          );
        }
        break;

      case 'single_choice':
        {
          final opts = List<String>.from(qMap['options'] ?? []);
          inputWidget = Wrap(
            spacing: 8,
            runSpacing: 4,
            children: opts.map((opt) {
              final isSelected = _answers[id] == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSelected,
                onSelected: (_) => setState(() => _answers[id] = opt),
              );
            }).toList(),
          );
        }
        break;

      case 'multiple_choice':
        {
          final opts = List<String>.from(qMap['options'] ?? []);
          inputWidget = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: opts.map((opt) {
              final isChecked =
                  ((_answers[id] as List<String>?) ?? []).contains(opt);
              return CheckboxListTile(
                title: Text(opt),
                value: isChecked,
                dense: true,
                contentPadding: EdgeInsets.zero,
                onChanged: (checked) {
                  setState(() {
                    final sel = List<String>.from(
                        (_answers[id] as List<String>?) ?? []);
                    if (checked == true) {
                      sel.add(opt);
                    } else {
                      sel.remove(opt);
                    }
                    _answers[id] = sel;
                  });
                },
              );
            }).toList(),
          );
        }
        break;

      default:
        inputWidget = const Text('暂不支持该题目类型');
    }


    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(prompt,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            if (isOptional)
              Text(' 选填',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Colors.grey)),
          ]),
          const SizedBox(height: 8),
          inputWidget,
        ],
      ),
    );
  }

  Future<void> _submit(BuildContext context, String blueprintId) async {
    final response = SurveyResponse(
      id: const Uuid().v4(),
      blueprintId: blueprintId,
      answersJsonStr: jsonEncode(_answers),
      createdAt: DateTime.now(),
    );

    // Save locally
    await ref.read(surveyBlueprintsProvider.notifier).saveResponse(response);

    // Mark as completed for today (for Android OS checks)
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    await prefs.setBool('survey_completed_${blueprintId}_$today', true);

    // Try sync in background
    ref.read(surveyBlueprintsProvider.notifier).sync().ignore();

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('提交成功')));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    }
  }
}

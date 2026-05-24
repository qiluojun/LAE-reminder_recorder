import 'package:hive/hive.dart';
import 'dart:convert';
part 'survey_blueprint.g.dart';

@HiveType(typeId: 10)
class SurveyBlueprint {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String title;
  @HiveField(2)
  final String triggerType;
  @HiveField(3)
  final String questionsJsonStr; 

  SurveyBlueprint({
    required this.id,
    required this.title,
    required this.triggerType,
    required this.questionsJsonStr,
  });

  List<dynamic> get questions => jsonDecode(questionsJsonStr);

  factory SurveyBlueprint.fromJson(Map<String, dynamic> json) {
    return SurveyBlueprint(
      id: json['id'] as String,
      title: json['title'] as String,
      triggerType: json['trigger_type'] as String,
      questionsJsonStr: jsonEncode(json['questions_json'] ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'trigger_type': triggerType,
      'questions_json': jsonDecode(questionsJsonStr),
    };
  }
}

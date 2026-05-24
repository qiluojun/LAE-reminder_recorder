import 'package:hive/hive.dart';
import 'dart:convert';
part 'survey_response.g.dart';

@HiveType(typeId: 11)
class SurveyResponse {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String blueprintId;
  @HiveField(2)
  final String answersJsonStr;
  @HiveField(3)
  final DateTime createdAt;

  SurveyResponse({
    required this.id,
    required this.blueprintId,
    required this.answersJsonStr,
    required this.createdAt,
  });

  Map<String, dynamic> get answers => jsonDecode(answersJsonStr);

  factory SurveyResponse.fromJson(Map<String, dynamic> json) {
    return SurveyResponse(
      id: json['id'] as String,
      blueprintId: json['blueprint_id'] as String,
      answersJsonStr: jsonEncode(json['answers_json'] ?? {}),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'blueprint_id': blueprintId,
      'answers_json': jsonDecode(answersJsonStr),
      'created_at': createdAt.toIso8601String(),
    };
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/storage/hive_storage.dart';
import '../domain/models/survey_blueprint.dart';
import '../domain/models/survey_response.dart';

class SurveyRepository {
  final SupabaseClient _supabase;
  late final Box<SurveyBlueprint> _blueprintsBox;
  late final Box<SurveyResponse> _responsesBox;

  SurveyRepository(this._supabase) {
    _blueprintsBox = Hive.box<SurveyBlueprint>(HiveStorage.surveyBlueprintsBox);
    _responsesBox = Hive.box<SurveyResponse>(HiveStorage.surveyResponsesBox);
  }

  /// Pull blueprints from Supabase and cache locally
  Future<void> pullBlueprints() async {
    try {
      final response = await _supabase.from('survey_blueprints').select();
      
      await _blueprintsBox.clear();
      for (final row in response) {
        final blueprint = SurveyBlueprint.fromJson(row);
        await _blueprintsBox.put(blueprint.id, blueprint);
      }
    } catch (e) {
      print('Error pulling survey blueprints: $e');
      rethrow;
    }
  }

  /// Get locally cached blueprints
  List<SurveyBlueprint> getLocalBlueprints() {
    return _blueprintsBox.values.toList();
  }

  /// Save a response locally
  Future<void> saveResponseLocally(SurveyResponse response) async {
    await _responsesBox.put(response.id, response);
  }

  /// Push all locally cached responses to Supabase and delete them on success
  Future<void> pushResponses() async {
    final localResponses = _responsesBox.values.toList();
    if (localResponses.isEmpty) return;

    try {
      final data = localResponses.map((e) => e.toJson()).toList();
      await _supabase.from('survey_responses').insert(data);
      
      // Clear after successful insert
      await _responsesBox.clear();
    } catch (e) {
      print('Error pushing survey responses: $e');
      rethrow;
    }
  }

  /// Sync: pull blueprints and push responses
  Future<void> syncSurveys() async {
    await pushResponses();
    await pullBlueprints();
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/survey_repository.dart';
import '../../domain/models/survey_blueprint.dart';
import '../../domain/models/survey_response.dart';

final surveyRepositoryProvider = Provider<SurveyRepository>((ref) {
  return SurveyRepository(Supabase.instance.client);
});

final surveyBlueprintsProvider =
    NotifierProvider<SurveyBlueprintsNotifier, List<SurveyBlueprint>>(
        SurveyBlueprintsNotifier.new);

class SurveyBlueprintsNotifier extends Notifier<List<SurveyBlueprint>> {
  late final SurveyRepository _repository;

  @override
  List<SurveyBlueprint> build() {
    _repository = ref.read(surveyRepositoryProvider);
    // 同步初始化本地数据
    return _repository.getLocalBlueprints();
  }

  void loadLocal() {
    state = _repository.getLocalBlueprints();
  }

  Future<void> sync() async {
    await _repository.syncSurveys();
    loadLocal();
  }

  Future<void> saveResponse(SurveyResponse response) async {
    await _repository.saveResponseLocally(response);
  }
}


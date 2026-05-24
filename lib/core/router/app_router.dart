import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/home/presentation/main_screen.dart';
import '../../features/logger/presentation/tag_management_screen.dart';
import '../../features/fixed_notes/presentation/fixed_note_editor_screen.dart';
import '../../features/timeline/presentation/reminders_config_screen.dart';
import '../../features/survey/presentation/screens/survey_screen.dart';
import '../../features/survey/presentation/screens/survey_settings_screen.dart';
import '../../features/context/presentation/screens/context_execution_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const MainScreen(),
      ),
      GoRoute(
        path: '/tags',
        builder: (context, state) => const TagManagementScreen(),
      ),
      GoRoute(
        path: '/edit_note',
        builder: (context, state) => const FixedNoteEditorScreen(),
      ),
      GoRoute(
        path: '/reminders',
        builder: (context, state) => const RemindersConfigScreen(),
      ),
      GoRoute(
        path: '/survey_settings',
        builder: (context, state) => const SurveySettingsScreen(),
      ),
      GoRoute(
        path: '/survey/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return SurveyScreen(blueprintId: id);
        },
      ),
      GoRoute(
        path: '/context_execution/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ContextExecutionScreen(contextId: id);
        },
      ),
    ],
  );
});

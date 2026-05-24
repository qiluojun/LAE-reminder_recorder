import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/storage/hive_storage.dart';
import 'core/notifications/native_alarm_manager.dart';
import 'core/notifications/notification_service.dart';
import 'core/supabase/supabase_config.dart';
import 'features/schedule/presentation/providers/schedule_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive
  await HiveStorage.init();

  // Initialize Supabase
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  @override
  void initState() {
    super.initState();
    _initNotifications();
    _initSchedule();
  }

  Future<void> _initNotifications() async {
    await NotificationService().init();
    await NativeAlarmManager.requestPermissions();
    
    NativeAlarmManager.setContextStartHandler((contextId) {
      ref.read(appRouterProvider).push('/context_execution/$contextId');
    });

    const surveyChannel = MethodChannel('lae_reminder/survey');
    surveyChannel.setMethodCallHandler((call) async {
      if (call.method == 'navigate') {
        final String route = call.arguments as String;
        ref.read(appRouterProvider).push(route);
      }
    });
  }

  void _initSchedule() {
    // Fetch today's & tomorrow's remind events from Supabase and schedule notifications on startup.
    ref.read(scheduleProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'LAE Reminder',
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', ''),
        Locale('en', ''),
      ],
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}

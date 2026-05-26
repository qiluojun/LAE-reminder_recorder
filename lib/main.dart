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
import 'features/context/data/repositories/context_repository.dart';
import 'features/context/presentation/providers/running_context_provider.dart';
import 'features/schedule/presentation/providers/schedule_provider.dart';
import 'features/survey/presentation/providers/survey_provider.dart';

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

    // 全局情境事件处理器：统一处理所有来自原生层的情境事件。
    // 此处替换旧的 setContextStartHandler（已废弃），并避免被 ContextExecutionScreen
    // 的局部注册覆盖——执行界面不再自行注册 MethodChannel 处理器。
    NativeAlarmManager.setContextHandlers(
      onContextStart: (contextId) {
        if (contextId.startsWith('tag_')) {
          // 标签闹钟响起：委托给正在运行的情境处理器
          ref.read(runningContextProvider.notifier).nativeContextStartHandler(contextId);
        } else {
          // 每日情境开始闹钟响起：找到对应设置并启动情境，然后跳转执行界面
          final setting = ContextRepository().getSettingById(contextId);
          if (setting != null) {
            ref.read(runningContextProvider.notifier).startContext(setting).then((_) {
              ref.read(appRouterProvider).push('/context_execution/$contextId');
            });
          }
        }
      },
      onContextEnd: (_) {
        // 情境结束闹钟响起：结束情境，导航由 ContextExecutionScreen 的 ref.listen 处理
        ref.read(runningContextProvider.notifier).endContext();
      },
    );

    const surveyChannel = MethodChannel('lae_reminder/survey');
    surveyChannel.setMethodCallHandler((call) async {
      if (call.method == 'navigate') {
        final String route = call.arguments as String;
        ref.read(appRouterProvider).push(route);
      }
    });

    // Ensure survey alarms and fallback service are active on every app startup.
    // This covers the case where the service was killed or the device rebooted
    // and the Flutter app is now restarting.
    try {
      await surveyChannel.invokeMethod('refresh_notifications');
    } catch (e) {
      debugPrint('survey startup refresh failed: $e');
    }
  }

  void _initSchedule() {
    // Fetch today's & tomorrow's remind events from Supabase and schedule notifications on startup.
    ref.read(scheduleProvider.notifier).refresh();
    // Sync survey blueprints from Supabase in the background so settings
    // screen always reflects the latest questionnaire configuration.
    ref.read(surveyBlueprintsProvider.notifier).sync().catchError(
      (e) => debugPrint('survey blueprint sync failed: $e'),
    );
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

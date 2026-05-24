# 双层问卷提醒通知系统 — 实现方案总结

> 基于 WellNest (Smart Parenting Logger) 项目的通知系统提炼，供复用参考。
> 撰写日期：2026-05-12

---

## 一、系统架构概览

```
┌─────────────────────────────────────────────────────────┐
│                    Flutter (Dart 层)                     │
│                                                         │
│  SettingView ──保存时间──▶ SharedPreferences             │
│       │                        │                        │
│       │ (Android)              │ (iOS)                  │
│       ▼                        ▼                        │
│  AWAREStudyManager        LocalPushNotificationManager  │
│  .refreshNotifications()  .refreshAllSchedules()        │
│       │                                                 │
│  MethodChannel: ppd/method                              │
└───────────────────────┬─────────────────────────────────┘
                        │
┌───────────────────────▼─────────────────────────────────┐
│                   Android 原生层 (Kotlin)                │
│                                                         │
│   Layer 1 (OS 主层)          Layer 2 (前台服务后备层)    │
│  ┌──────────────────┐       ┌──────────────────────┐   │
│  │SurveyAlarmScheduler│     │SensorForegroundService│   │
│  │(AlarmManager)    │       │(Handler + Runnable)   │   │
│  └────────┬─────────┘       └──────────┬───────────┘   │
│           │                            │                │
│           ▼ (准时触发)                  ▼ (+10分钟后备)  │
│  ┌──────────────────┐       ┌──────────────────────┐   │
│  │SurveyAlarmReceiver│      │showSurveyReminder     │   │
│  │(BroadcastReceiver)│      │Notification(isAm)     │   │
│  └──────────────────┘       └──────────────────────┘   │
│                                                         │
│   通知频道 (survey_os_channel)  通知频道 (survey_reminder_channel)│
└─────────────────────────────────────────────────────────┘
```

**核心设计原则**：

| 层级 | 触发时机 | 目的 |
|------|---------|------|
| Layer 1 (OS AlarmManager) | 精确设定时间 | 准时提醒，依赖系统闹钟 |
| Layer 2 (前台服务 Handler) | 设定时间 +10 分钟 | 在 OEM 拦截 AlarmManager 时兜底 |

---

## 二、使用的库

### Android (Kotlin)
| 库 | 用途 |
|----|------|
| `android.app.AlarmManager` | 精确定时触发，`setExactAndAllowWhileIdle()` |
| `android.app.PendingIntent` | 包装闹钟广播意图 |
| `android.content.BroadcastReceiver` | 接收闹钟广播，触发通知 |
| `android.app.NotificationManager` | 创建通知频道，发送通知 |
| `android.app.Notification.Builder` | 构建通知内容 |
| `android.os.Handler` + `Runnable` | 前台服务内的定时轮询（后备层） |
| `android.content.SharedPreferences` | 读取 Flutter 保存的通知时间设置 |
| `android.app.Service` (前台服务) | 后台持久运行，支持后备通知 |

### Flutter (Dart)
| 包 | 用途 |
|----|------|
| `flutter_local_notifications` | iOS 通知调度（Android 弃用，保留 iOS 路径） |
| `shared_preferences` | 持久化用户自定义时间 (notification_am/pm_hour/minute) |
| `timezone` | iOS 通知的时区处理 |
| `flutter/services.dart` (MethodChannel) | Flutter → Android 的通知刷新触发 |

---

## 三、Android 层 — 关键类详解

### 3.1 `SurveyAlarmScheduler.kt` — OS 主层调度器

**角色**：单例 `object`，负责注册/取消 AlarmManager 定时任务。

```kotlin
// 核心方法签名
object SurveyAlarmScheduler {
    fun schedule(context: Context)          // 注册 AM + PM 两个 one-shot 闹钟
    fun cancel(context: Context)            // 取消两个闹钟（停止研究时调用）
    fun rescheduleIfStale(context: Context) // 若上次注册 >24h 前则重新注册（幂等）
}
```

**关键实现细节**：

```kotlin
// 权限降级：优先精确闹钟，无权限时退回非精确
if (alarmManager.canScheduleExactAlarms()) {
    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pendingIntent)
} else {
    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pendingIntent)
}

// PendingIntent 携带 isAm 区分 AM/PM
val intent = Intent(context, SurveyAlarmReceiver::class.java).apply {
    putExtra("is_am", true)  // or false for PM
}
```

**SharedPreferences 读取**（Flutter 侧使用 `flutter.` 前缀，Kotlin 侧用 `flutter_` 前缀的文件名）：
```kotlin
val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
val amHour = prefs.getLong("flutter.notification_am_hour", 8L).toInt()
val amMin  = prefs.getLong("flutter.notification_am_minute", 0L).toInt()
```
> **注意**：Flutter `shared_preferences` 将 `int` 存为 `Long`，Kotlin 必须用 `getLong().toInt()`，否则 `ClassCastException`。

**通知频道**：每次 `schedule()` 都删除再重建 `survey_os_channel`，确保 importance 不被旧安装的缓存值覆盖：
```kotlin
try {
    nm.deleteNotificationChannel("survey_os_channel")
} catch (e: SecurityException) { /* 前台服务运行中时无法删除，静默忽略 */ }
nm.createNotificationChannel(NotificationChannel(
    "survey_os_channel", "Survey Reminders", NotificationManager.IMPORTANCE_HIGH
).apply { enableVibration(true) })
```

**持久化状态**（单独的 `survey_alarm_prefs` 文件）：
- `alarm_last_scheduled_ms`：上次 `schedule()` 的 epoch ms，供 `rescheduleIfStale()` 判断
- `os_notif_am_sent_date` / `os_notif_pm_sent_date`：格式 `"yyyy-MM-dd"`，由 Receiver 写入，供后备层判断是否已发送

---

### 3.2 `SurveyAlarmReceiver.kt` — OS 主层接收器

**角色**：`BroadcastReceiver`，由 AlarmManager 触发，发送通知并重新注册次日闹钟。

```kotlin
class SurveyAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val isAm = intent.getBooleanExtra("is_am", true)

        // 1. 立即重新注册明日闹钟（one-shot 闹钟不自动重复）
        SurveyAlarmScheduler.schedule(context)

        // 2. 检查该时段问卷是否已完成，已完成则跳过通知
        if (isSurveyAlreadyCompleted(context, isAm)) return

        // 3. 发送通知
        showNotification(context, isAm)

        // 4. 记录"今日已发送"标志，防止后备层重复发送
        prefs.edit().putString(
            if (isAm) "os_notif_am_sent_date" else "os_notif_pm_sent_date",
            todayStr
        ).apply()
    }
}
```

**问卷完成状态检查**（从 Flutter SharedPreferences 读取）：
```kotlin
// key 格式：flutter.daily_am_survey_state_{passedDays}
val joinDate = flutterPrefs.getString("flutter.study_join_date", null) ?: return false
val passedDays = ChronoUnit.DAYS.between(joinDate解析为LocalDate, LocalDate.now())
val stateKey = "flutter.daily_${if (isAm) "am" else "pm"}_survey_state_$passedDays"
return flutterPrefs.getString(stateKey, "0") != "0"
```

**AndroidManifest.xml 注册**：
```xml
<receiver android:name=".SurveyAlarmReceiver" android:exported="false" />
```

---

### 3.3 `SensorForegroundService.kt` — 后备层（前台服务）

**角色**：前台 `Service`，除传感器采集外，提供 +10 分钟后备提醒。

**后备通知核心逻辑**：
```kotlin
// Handler 定时轮询
private val notifHandler = Handler(Looper.getMainLooper())
private val notifRunnable = object : Runnable {
    override fun run() {
        checkAndFireSurveyNotifications()
        val delayMs = computeNextNotifCheckDelayMs()
        notifHandler.postDelayed(this, delayMs)
    }
}

private fun checkAndFireSurveyNotifications() {
    val nowMinutes = hour * 60 + minute

    // AM 后备窗口：目标时间 +10 ~ +15 分钟
    val amTarget = amHour * 60 + amMin
    if (nowMinutes in (amTarget + 10)..(amTarget + 15)) {
        if (!isOsNotifSentToday(isAm = true) &&  // OS 主层未发送
            !isSurveyAlreadyCompleted(isAm = true)) {  // 问卷未完成
            showSurveyReminderNotification(isAm = true)
            lastAmNotifDate = todayStr
        }
    }
    // PM 同理...
}
```

**动态检查间隔**（减少 CPU 唤醒）：
```kotlin
private fun computeNextNotifCheckDelayMs(): Long {
    val minutesToNearest = minOf(minsToAm, minsToPm)
    return when {
        minutesToNearest > 10 -> (minutesToNearest - 5).coerceIn(1, 60) * 60_000L
        minutesToNearest in 0..10 -> 3 * 60_000L
        else -> 60 * 60_000L
    }
}
```

**通知频道** (`survey_reminder_channel`)：同样每次服务启动时删+建，保证 IMPORTANCE_HIGH：
```kotlin
try { nm.deleteNotificationChannel("survey_reminder_channel") }
catch (e: SecurityException) { Log.w(TAG, "Cannot delete channel: $e") }
nm.createNotificationChannel(NotificationChannel(
    "survey_reminder_channel", "Survey Reminders (Fallback)",
    NotificationManager.IMPORTANCE_HIGH
))
```

**闹钟过期检查**（START_STICKY 重启后重注册）：
```kotlin
private val alarmStaleHandler = Handler(Looper.getMainLooper())
private val alarmStaleRunnable = object : Runnable {
    override fun run() {
        SurveyAlarmScheduler.rescheduleIfStale(this@SensorForegroundService)
        alarmStaleHandler.postDelayed(this, 15 * 60_000L)  // 每 15 分钟检查一次
    }
}
```

**生命周期集成**：
```kotlin
// 在 startAllSensors() 中启动后备轮询
notifHandler.post(notifRunnable)
alarmStaleHandler.post(alarmStaleRunnable)

// 在 stopAllSensors() 中停止
notifHandler.removeCallbacks(notifRunnable)
alarmStaleHandler.removeCallbacks(alarmStaleRunnable)
```

---

## 四、Flutter 层 — 关键类详解

### 4.1 `LocalPushNotificationManager` — iOS 通知管理器

**路径**：`lib/manager/local_push_notification_manager.dart`

> Android 原计划也使用此类，但 Motorola 等 OEM 拦截了 `ScheduledNotificationReceiver`，因此 Android 已切换为原生方案。iOS 继续使用。

```dart
class LocalPushNotificationManager {
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin;

  // 核心方法
  Future<void> resetAMNotificationSchedule()  // 取消旧 AM 通知，重新注册
  Future<void> resetPMNotificationSchedule()  // 取消旧 PM 通知，重新注册
  Future<void> refreshAllSchedules()          // 同时刷新 AM + PM

  // 内部调用
  Future<void> setNotificationSchedule({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required bool continuous,  // true = DateTimeComponents.time (每日重复)
  })
}
```

**时区处理**：
```dart
tz.initializeTimeZones();
tz.setLocalLocation(tz.getLocation("Asia/Tokyo"));
// 注意：实际部署时应改为动态获取设备时区
```

**读取用户自定义时间**：
```dart
final prefs = await SharedPreferences.getInstance();
final hour   = prefs.getInt('notification_am_hour')   ?? 8;
final minute = prefs.getInt('notification_am_minute') ?? 0;
```

---

### 4.2 `AWAREStudyManager` — Android 通知刷新触发

**路径**：`lib/manager/aware_study_manager.dart`

```dart
class AWAREStudyManager {
  static const channel = MethodChannel('ppd/method');

  void refreshNotifications() async {
    await channel.invokeMethod('refresh_notifications', {});
  }
}
```

Android 原生侧对应处理（`MainActivity.kt`）：
```kotlin
"refresh_notifications" -> {
    SurveyAlarmScheduler.schedule(this)
    result.success(true)
}
```

---

### 4.3 `SettingView` — 用户自定义通知时间界面

**路径**：`lib/view/pages/setting_view.dart`

**时间范围限制**：
- AM 通知：06:00 ~ 10:00
- PM 通知：20:00 ~ 23:59

**选择后立即生效**：
```dart
Future<void> _saveNotificationTime(bool isAm, TimeOfDay time) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt('notification_am_hour', time.hour);
  await prefs.setInt('notification_am_minute', time.minute);

  if (Platform.isAndroid) {
    AWAREStudyManager.instance.refreshNotifications();  // 触发 AlarmManager 重注册
  } else {
    await LocalPushNotificationManager().refreshAllSchedules();  // iOS 重新调度
  }
}
```

---

## 五、SharedPreferences 键值约定

| 键名 | 存储方 | 读取方 | 说明 |
|------|--------|--------|------|
| `notification_am_hour` | Flutter | Flutter + Android (via `flutter.notification_am_hour`) | AM 提醒小时，默认 8 |
| `notification_am_minute` | Flutter | Flutter + Android | AM 提醒分钟，默认 0 |
| `notification_pm_hour` | Flutter | Flutter + Android | PM 提醒小时，默认 22 |
| `notification_pm_minute` | Flutter | Flutter + Android | PM 提醒分钟，默认 0 |
| `study_join_date` | Flutter | Android (via `flutter.study_join_date`) | 研究开始日期，用于判断 passedDays |
| `daily_am_survey_state_{days}` | Flutter | Android | AM 问卷完成状态（非"0"=已完成） |
| `daily_pm_survey_state_{days}` | Flutter | Android | PM 问卷完成状态 |

> Flutter `SharedPreferences` 在 Android 的实际 key 会加 `flutter.` 前缀，Kotlin 读取时需加此前缀。

---

## 六、AndroidManifest.xml 必要权限与声明

```xml
<!-- 精确闹钟 -->
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" />
<!-- 全屏意图（锁屏唤醒，Android 14+） -->
<uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT" />
<!-- 通知（Android 13+） -->
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<!-- 前台服务 -->
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_DATA_SYNC" />

<!-- BroadcastReceiver 注册 -->
<receiver android:name=".SurveyAlarmReceiver" android:exported="false" />

<!-- 前台服务声明 -->
<service
    android:name=".SensorForegroundService"
    android:foregroundServiceType="dataSync|location|health"
    android:exported="false" />
```

> `SCHEDULE_EXACT_ALARM`：Android 12+ 在某些设备上需用户手动在"特殊应用权限 → 闹钟和提醒"中授权。代码已实现自动降级为非精确闹钟。

---

## 七、通知频道汇总

| 频道 ID | Importance | 创建者 | 用途 |
|---------|-----------|--------|------|
| `survey_os_channel` | HIGH + 振动 | `SurveyAlarmScheduler` | OS 主层每日提醒 |
| `survey_reminder_channel` | HIGH + 振动 | `SensorForegroundService` | 后备层（+10 分钟） |
| `sensor_foreground_channel` | MIN（无声） | `SensorForegroundService` | 前台服务持久通知 |
| `sensor_warning_channel` | HIGH | `SensorForegroundService` | 用户关闭 App 时警告 |

> 所有 HIGH 频道均在每次服务启动时执行"删除→重建"，防止旧安装缓存的低 importance 值影响通知显示。删除时用 `try-catch SecurityException` 处理前台服务运行中无法删除的情况。


# LAE Reminder & Recorder (MVP)

本项目是一款极简的个人行为干预与记录 App (Flutter MVP版)。核心功能包括：可配置的弹窗提醒（支持息屏唤醒）、无格式日志记录及历史视图、富文本固定提醒区、以及支持自动记录的急救干预模块。

## 1. 程序架构 (App Architecture)

采用基于 Feature 的模块化架构（Feature-First Architecture），状态管理使用 Riverpod，本地存储使用 Hive，路由系统使用 go_router。

### 核心功能层 (`/lib/features/`)
- **`timeline` (强制时间线与提醒)**: 包含提醒配置的 UI 面板。管理后台的本地定时调度能力（原生 `AlarmManager.setAlarmClock`），用来实行每天的强时间线干预（息屏唤醒）。
- **`logger` (行为记录与标签)**: 提供一个带快捷自定义标签的极简横向输入区，以及支持按日期归档查看所有历史记录的界面。
- **`fixed_notes` (长期目标区)**: 基于 `flutter_quill` 封装的富文本记录模块，用于首页顶部醒目展示关键的长期目标或规则。
- **`schedule` (云端日程提醒)**: 从 Supabase 共享数据库读取今日/明日需要提醒的日程事件，在独立页面展示，并通过原生闹钟通道实现息屏唤醒弹窗。
- **`sos` (急救干预模块, 待开发)**: 设计用于抵抗拖延和冲动的特殊专注/倒计时界面，并实现与 `logger` 层的数据通讯，自动记录干预事件。
- **`home` (主页容器)**: App 最外层的 Shell，负责拼凑上方的目标笔记区、中部的输入区以及底部的日程概览。

### 基础设施层 (`/lib/core/`)
- `notifications/`: 封装本地的 Android 通知核心拦截器（重点围绕 Wake Lock 与 Precise Alarms）。原生 `AlarmManager` 负责精确唤醒，`flutter_local_notifications` 保留备用。
- `supabase/`: Supabase 连接配置（URL 与 anon key）。
- `storage/` & `theme/` & `router/`: 定义了持久化数据库 Hive Boxes、App统一配色和所有页面间的跳转逻辑。

---

## 2. 整体开发计划 (Overall Development Plan)

项目开发被细分为 7 个 Phase，逐步完成 MVP：
> *完整文档见内部的 `task.md` 以及 `implementation_plan.md`。*

1. **项目与架构设定 (Phase 1):** 初始化 Flutter 并建立 Riverpod/Hive 基础结构。
2. **本地存储层 (Phase 2):** 设定所有实体的本地增删改查机制。
3. **记录与历史 (Phase 3):** 构建无阻力文本输入与标签点击上屏的交互，展示历史时间流。
4. **定调提醒区 (Phase 4):** 实现富文本编辑并能持久化保存于 UI 顶层。
5. **时间线提醒 (Phase 5):** 加入 `flutter_local_notifications` 处理本地权限与强干扰弹窗逻辑，建立配置 UI。
6. **SOS 急救动作 (Phase 6):** 快速番茄钟/深呼吸模块，实现“干预->自动产生日志”闭环。
7. **综合打磨 (Phase 7):** 全局 UI 统一、不同机型系统级别的休眠唤醒测试。

---

## 3. 当前开发进度 (Current Progress)

**【已完成：Phase 1 至 Phase 5 全部，以及 Phase 6 的导航框架】**
- ✅ Flutter 项目基础环境与模块化目录搭建完成。
- ✅ 基于 Hive 构建的本地存储模型（LogEntry, Tag, ReminderConfig, FixedNote）运行稳定。
- ✅ **快捷日志系统**: 首页带有多行包裹 (Wrap) 展现的可编辑标签，且能一键插入文本。历史记录流显示正常。
- ✅ **富文本目标区**: 在主页上方成功添加了 Quill Editor 富文本阅览和独立页面编辑存储更新机制。
- ✅ **时间线提醒（本地）**: 完成 `RemindersConfigScreen`，通过原生 `AlarmManager.setAlarmClock` + `WakeLock` + `AlarmActivity` 实现每日定时息屏唤醒弹窗，测试通过。
- ✅ **底部导航栏**: `MainScreen` 已包含 4 个 Tab：Home / SOS / History / 日程。
- ✅ **云端日程提醒 (`schedule` 模块)**:
  - 通过 `supabase_flutter` 接入共享 Supabase 数据库（`scheduled_events` 表）。
  - 每次 App 启动时自动拉取今日与明日中 `time_attributes.remind == “true”` 的事件。
  - 在”日程”Tab 按今天/明天分组展示，点击条目可查看完整详情（含 `notes`）。
  - 有精确 `start_time` 的事件通过原生 `AlarmManager.scheduleAt`（一次性）调度息屏唤醒闹钟，与本地定时提醒共用同一套原生弹窗机制，测试通过。
  - 支持 `time_attributes.remind_early`（格式：`"XXmin"`）提前提醒：闹钟在 `start_time - remind_early` 时触发，弹窗消息附带"X分钟后开始"提示；日程列表和详情页同时显示真实开始时间与预定提醒时间。
- ✅ **情境系统升级（手机端 Phase 1 & 2）**:
  - **四类标签体系**（`ContextTag`，持久化于 Hive）：
    - `staticReminder`（静态提醒）：仅作为执行核对的勾选项，无闹钟。
    - `timedReminder`（定时提醒）：触发时刻 = **情境开始时刻** + N 分钟。用户在全屏弹窗点击”开始/确认”，代表该定时提醒对应的**活动**已开始，可作为下游 `relativeTimer` 的触发锚点。
    - `relativeTimer`（活动计时）：触发时刻 = **指定 `timedReminder` 活动开始后** + N 分钟（通过 `dependsOnTagId` 字段关联父标签，`HiveField(5)`）。适合”活动 B 的计时依赖活动 A 的实际开始”的场景（如”午睡起床提醒”在”设定午睡闹钟”活动开始后 20 分钟触发）。`dependsOnTagId == null` 时退化为旧行为（勾选时立即计时），向后兼容。
    - `monitor`（状态监控）：勾选后启动 `ScreenMonitorService`，检测手机亮屏时长超过阈值时触发全屏警告。
  - **活动关联计时机制**（`dependsOnTagId`）：`relativeTimer` 标签持久化依赖关系，执行页中父活动未开始时显示”等待「X」活动开始...”（灰色），父活动确认后自动调度闹钟并更新显示为”「X」活动开始后 N 分钟”。
  - **跟进闹钟机制**（`followUpMinutes`，旧行为兼容）：`relativeTimer`（无 `dependsOnTagId`）标签支持”确认后 N 分钟跟进”，`HiveField(4)`，执行界面可临时覆盖。
  - **执行界面重构**：
    - 进入情境时所有标签默认全部勾选；`timedReminder` 立即调度，`relativeTimer`（有依赖）等待父活动触发。
    - 四类标签按类型分组显示，颜色条与图标区分（灰=静态、蓝=定时、橙=监控、绿=活动计时）。
    - 定时/活动计时标签支持执行期间临时修改触发时间，修改后立即重新调度对应闹钟（活动计时在父未开始时不提前调度）。
    - 支持临时增加或删除任意类型标签，不写入 Hive，仅本次情境有效。
  - **`ScreenMonitorService` 重构**（参照 LAE-watcher 方案）：改用每秒 tick + 累积亮屏时长的方式，解决了服务启动时屏幕已亮不触发、单次亮屏不足阈值时不累积、以及同一亮屏周期重复触发的三个 Bug。亮屏阈值调整为 30 秒，触发后重置计时器，下次亮屏重新开始计数。
  - 完成了”午睡前后”（午饭 → 设定午睡闹钟 → 午睡起床提醒）完整工作流的新概念重构与调试。
- ✅ **情境系统升级（手机端 Phase 3）**：
  - **标签内闹钟与情境结束闹钟的竞态修复**：当用户对情境内的标签闹钟（如”午睡起床提醒”）进行 snooze 时，若 snooze 后的触发时刻超过了情境的预定结束时刻，Android 原生层（`ContextAlertActivity.snoozeAndFinish()`）会自动将情境结束闹钟延后至 snooze 触发时刻 + 3 分钟缓冲，确保情境结束弹窗始终在标签闹钟之后触发。延迟时自动展示提示”情境时长已自动延长”。实现上通过 `SharedPreferences` 持久化结束闹钟时刻（`”end_time_{contextId}”`），并在 `contextId` 字段沿 Dart→MethodChannel→AlarmScheduler→Intent→Receiver→Activity 全链路传递。
  - **执行中手动调整情境时长**：执行界面顶部的”预计 N 分钟”文字改为可点击的 `TextButton`，点击后弹出对话框，支持输入新的总时长（从情境开始时刻起算）。确认后立即取消旧的结束闹钟、重新调度新的结束闹钟，且修改不持久化至 Hive（仅本次执行有效）。
  - **统一的标签触发（Triggered）与勾选逻辑**：修改了原先定时类标签进场自动打勾的逻辑。现在所有闹钟标签初始为排期状态（不勾选），仅当原生弹窗确认或手动打勾时才算作“已触发（Triggered）”。统一的底层调度器会级联触发所有依赖于它的活动计时或监控。支持在倒计时结束前“手动打勾”来强制提前触发。
  - **动态取消与恢复闹钟排期**：执行界面为倒计时中的标签新增显式的 `取消排期` 按钮。点击后不仅立即清理系统原生闹钟，UI 还会呈现“闹钟已取消”的占位态。取消后可通过 `恢复` 按钮重新排期。
  - **全类型标签执行中临时修改与全局依赖**：不仅定时类标签支持运行时修改触发时间，静态提醒与监控标签也可在运行中随时调整名称或依赖条件（基于内存 override 机制，不影响原有存储 ID）。同时彻底解锁了依赖选择限制，任何标签之间均可建立级联触发关系。
  - **`monitor` 标签触发条件**（`triggerTagId`，`HiveField(6)`）：监控类标签新增可选的触发条件字段，支持配置”等某个其他标签被勾选后再自动激活监控”。`null` = 无触发条件（沿用立即开启的默认行为）；非空 = 等待指定标签被触发后自动启动 `ScreenMonitorService`。
- ✅ **情境系统升级（手机端 Phase 4）**：
  - **提取后台运行状态**：重构了 `ContextExecutionScreen` 的本地状态为全局 Riverpod Provider (`RunningContextNotifier`)，使得情境执行界面支持划掉退出而不丢失任何进度。
  - **主页状态恢复入口**：在情境主页面 (`ContextScreen`) 顶部新增了浅绿色的“恢复卡片”。当有后台执行中的情境时，卡片会醒目提示并支持一键无缝恢复至实时执行界面。
  - **防监控残留机制**：剥离了原先绑定在 UI `dispose` 周期的监控停止逻辑。确保无论通过弹窗确认结束、划掉卡片后台结束、还是强制开启新情境顶替，都会 100% 可靠地下发 `NativeAlarmManager.stopScreenMonitor()` 指令，避免亮屏计步服务在后台永久耗电。
  - **修复级联排期 Bug**：修复了在手动打勾（提前触发）活动计时父标签时，因为逻辑判断条件颠倒，导致已经被手动勾选或被手动取消排期的子标签再次被强制调度原生排期闹钟的 Bug。
- ✅ **情境系统升级（手机端 Phase 5 - 云端同步）**：
  - 为情境配置 (`ContextSetting`) 和情境标签 (`ContextTag`) 增加了基于 Supabase 的全自动云端同步方案。
  - **无缝备份与恢复**：启动 App 时自动从云端拉取 `context_settings` 和 `context_tags` 并覆盖本地 Hive 存储，实现卸载重装后数据完美恢复。
  - **修改即时推送**：本地对情境和标签进行的任何增删改查操作（增删标签、调整时间、改名、重新分配等），均会立刻通过 `upsert/delete` 实时推送到 Supabase 备份，保证云端与本地数据同步。
- ✅ **原生提醒可靠性与权限修复**：
  - 修复了 Android 12 (API 31+) 及以上系统中，由于缺乏显式引导开启”精确闹钟” (SCHEDULE_EXACT_ALARM) 权限，导致问卷等底层通知被迫降级为”非精确闹钟”从而被系统后台 Doze 休眠严重延迟的 Bug。
  - 在 Android 原生 `MainActivity` 初始化逻辑中加入了基于 SDK 版本的精确闹钟权限检查，并在缺失时自动跳转系统设置引导用户授权，确保所有业务层的通知能准确及时下发。
- ✅ **问卷通知可靠性修复（三处根因）**：
  - **修复设备重启后闹钟丢失**：`TimeReceiver` 在 Manifest 中已注册 `BOOT_COMPLETED`，但 `onReceive` 完全忽略该 action，导致重启后所有问卷 AlarmManager 闹钟永久丢失。现已补全处理分支：重启时自动调用 `SurveyAlarmScheduler.schedule()` 重新注册闹钟，并启动 `SurveyForegroundService` 后备轮询服务。
  - **修复 App 冷启动后服务不恢复**：`main.dart` 的 `_initNotifications()` 从未在启动时调用 `refresh_notifications`，导致 `SurveyForegroundService` 在被系统杀掉后不会随 App 重开而恢复。现已在每次 App 启动时主动调用原生 `refresh_notifications`，保证闹钟与后备服务始终处于激活状态。
  - **修复问卷模板不自动同步**：`main.dart` 启动时只读本地 Hive 缓存，从不调用 `syncSurveys()`，导致重装后问卷设置页显示”暂无定时问卷”。现已在 `_initSchedule()` 中后台异步调用 `sync()`，确保 Supabase 最新模板始终同步到本地。
  - **待跟进**：上述修复后仍需实机验证问卷通知能否准时触发，若仍有问题将进一步排查精确闹钟权限流程与通知渠道配置。

---

## 4. 下一步开发计划 (Next Steps)

1. **跨端情境系统：电脑端开发 (Phase 2):**
   - 基于 **Python** 开发 Windows 电脑端后台服务。
   - 调用 Windows Native API (`GetLastInputInfo`, `Core Audio` 等) 准确识别用户是否在真实操作电脑，排除“仅亮屏无输入”的误判。
   - 设定违规阈值（如娱乐窗口活跃、特定视频播放时长等）。
2. **跨端情境系统：多端同步联调 (Phase 3):**
   - 建立手机端与电脑端的状态通讯（初步考虑通过局域网广播或基于现有的 Supabase 进行云端握手）。
   - 实现双端违规报警和情境状态实时同步。
3. **SOS 干预页功能 (Phase 6):**
   - 完善 SOS 页面，开发 25分钟 / 5分钟计时器。
   - 实现计时结束时自动在 `logger` 生成相应 LogEntry 的闭环逻辑。
4. **主页完善与终版优化 (Phase 7):**
   - 完善主界面里”今日 Timeline 日程”的只读信息展示条。
   - 微调字体大小与配色的视觉层级，进行多机型系统休眠唤醒测试。

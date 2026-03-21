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

---

## 4. 下一步开发计划 (Next Steps)

1. **SOS 干预页功能 (Phase 6):**
   - 完善 SOS 页面，开发 25分钟 / 5分钟计时器。
   - 实现计时结束时自动在 `logger` 生成相应 LogEntry 的闭环逻辑。
2. **主页完善 (Phase 5 残留):**
   - 完善主界面 (Home Screen) 里”今日 Timeline 日程”的只读信息展示条。
3. **终版优化 (Phase 7):**
   - 微调字体大小与配色的视觉层级，保障整体极简感。
   - 多机型息屏唤醒兼容性测试（不同厂牌 Android 系统的后台管控差异）。


**【背景与开发目标】**
重构现有的 Flutter 安卓端“情境 ”模块。要求采用一套全新、独立的数据模型。核心目标是降低用户的元认知负担，实现灵活触发、快速选择、弱干扰提醒与自动记录。

**【一、 核心情境定义与设置】**
预设 4 个核心情境，需开发一个**独立的设置页面**供用户随时修改参数：

1. 早上起床后
2. 午睡前后
3. 晚饭后
4. 晚上睡前

* **设置项：** 支持用户自定义每个情境的“默认触发时间点”和“默认持续时长”（开发时先写入占位默认值即可）。

**【二、 触发与提醒机制（UI/UX 重点）】**
情境到达触发时间时，采用“弱干扰、强可见、高灵活”的全屏置顶提醒机制：

1. **弱干扰提示：** 触发时仅简单震动几次，禁止大音量铃声。
2. **锁屏/亮屏驻留：** 若触发时用户未操作手机（或静音/开会中），不需要保持屏幕常亮。但必须保证用户**下一次点亮屏幕时，首屏看到的绝对是该置顶提醒**。
3. **灵活延后 (Snooze)：** 全屏提醒必须提供“改为其他时间再弹出”的选项，用户可手动设定一个具体时间（如从 8:30 推迟到 10:00）重新触发。

**【三、 情境执行界面的标签化操作】**
情境启动后，为避免用户消耗前额叶去思考“要做什么”，采用“标签快速勾选”模式：

1. **标签库提取：** 界面展示预设的待选标签，用户只需快速点选当前情境需要的标签。标签库的内容需要在设置页面支持自定义编辑（增删改）。
2. **标签的三种类型逻辑：**
* **静态提醒 (Static Reminder)：** 仅在当前情境界面作为提示语展示（如“赶紧去洗澡”）。
* **定时提醒 (Timed Reminder)：** 支持设置具体的触发时间和条件。时间一到，设备自动亮屏并震动提醒。
* **状态监控 (Monitor)：** 标记需要注意的底线（如“不要玩手机”）。*注意：现阶段仅做 UI 分类展示，不包含实际的底层硬件/软件监控代码开发。*



**【四、 自动记录与结束机制】**

* **一键结束与日志生成：** 情境界面提供“结束情境”按钮。点击后，系统在后台自动生成并保存一条记录。
* **记录字段需包含：** 实际开始时间、实际结束时间、持续时长、本次勾选的所有标签数据（包含哪些提醒、监控了什么等）。

**【五、 进阶需求（低优先级 / Phase 2）】**

* **锁屏/通知栏常驻：** 在情境进行期间，参考音频播放器的设计，在 Android 通知栏和锁屏界面常驻显示当前情境的状态信息（视实现复杂度可延后开发）。

---


# 建议实现方案：
Android 手机端
用于判断：是否持续亮屏、是否解锁、当前前台 App、是否超过 1 分钟违规。
建议使用这些 Android 类/API：
BroadcastReceiver
监听 Intent.ACTION_SCREEN_ON
监听 Intent.ACTION_SCREEN_OFF
监听 Intent.ACTION_USER_PRESENT
用于判断亮屏、息屏、解锁状态。

ForegroundService
可扩展现有 ScreenMonitorService.kt
在情景进行中持续运行，记录亮屏持续时间。
当亮屏超过 60 秒，触发报警。

Handler / Coroutine / Timer
亮屏后开始计时。
每隔几秒检查一次是否仍亮屏。
超过阈值后触发 Flutter 或原生弹窗。

PowerManager
isInteractive
用于主动查询当前屏幕是否处于交互状态。

KeyguardManager
判断是否锁屏。
可辅助区分“只是亮屏但未解锁”和“真正开始使用”。

UsageStatsManager
用于识别当前/最近前台 App。
需要用户开启“使用情况访问权限”。
可识别微信、QQ、哔哩哔哩、浏览器等具体 App 包名。

AlarmManager
已在项目中使用。
用于半小时后午睡提醒、延后提醒、精确唤醒。

MethodChannel
Android 原生监控结果回传 Flutter。
例如发送：phone_screen_active_60s
foreground_app_detected
context_violation


手机端第一版建议只做：
text



Screen ON -> 开始计时
Screen OFF -> 清零
亮屏持续 >= 60 秒 -> 情景内违规报警
可选：UsageStatsManager 附带当前前台 App

Windows 电脑端
用于判断：是否正在使用电脑、是否有视频/音频播放、是否只是电脑亮着但人离开了。
建议使用 Windows 原生 API，Flutter 侧通过 Dart FFI、MethodChannel 风格插件，或独立本地 companion service 通信。
需要的 Windows API/类：
GetLastInputInfo
最重要。
获取系统最后一次鼠标/键盘输入时间。
用于判断是否连续 30 秒有操作，或是否已经空闲。
适合你的“电脑亮屏但无人使用不算违规”。

GetForegroundWindow
获取当前前台窗口句柄。

GetWindowText
读取当前前台窗口标题。
可识别 Edge 标签页标题、播放器标题、微信/QQ窗口标题等。

GetWindowThreadProcessId
从窗口句柄获取进程 ID。

OpenProcess + QueryFullProcessImageName
获取前台程序路径/进程名。
可判断当前是 msedge.exe、chrome.exe、WeChat.exe、QQ.exe、Code.exe 等。

Windows Core Audio API
IAudioSessionManager2
IAudioSessionEnumerator
IAudioSessionControl2
用于判断当前是否有应用正在播放音频。
可以允许“听音频”，但如果配合前台窗口标题/浏览器标题判断，也能识别视频播放风险。

可选：浏览器扩展
如果只靠窗口标题不够精确，可以为 Edge/Chrome 写扩展。
扩展读取当前 tab 的 title / url，再传给本地程序。
第一版不一定需要。

电脑端第一版建议逻辑：
text



每 3-5 秒采样一次：
- GetLastInputInfo 判断最近是否有键鼠输入
- GetForegroundWindow + GetWindowText 获取当前窗口
- 进程名判断当前软件
- Core Audio 判断是否有音频播放

如果 30 秒内持续有键鼠活动 -> 电脑使用中
如果有视频/目标娱乐窗口活跃 -> 电脑使用中或违规
如果只是亮屏但无输入、无视频播放 -> 不算使用
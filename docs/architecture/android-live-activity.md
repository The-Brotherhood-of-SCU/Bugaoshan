# Android 实时通知与原子岛适配

本文记录 Android 原生实时通知（Live Updates / Promoted Ongoing）、荣耀灵动胶囊与 vivo 原子岛的当前实现、与 iOS 实时活动的边界，以及已在真机上验证的范围。

## 呈现范围

| 平台 / 系统 | 当前实现 | 计时与结束方式 |
|---|---|---|
| Android 17+ | 优先使用 `Notification.MetricStyle`；不支持的设备回退到 `ProgressStyle` | `MetricStyle` 使用 `TimeDifference.forTimer` 计时；所有路径同时设置 `setTimeoutAfter` |
| Android 16 | 使用 `Notification.ProgressStyle` 展示课程进度与通知内容 | 每 30 秒刷新标题中的分钟倒计时与进度；不启用系统 `Chronometer`，避免双重倒计时；设 `setTimeoutAfter` |
| Android 旧版本 | 使用 `NotificationCompat.BigTextStyle` 的常驻通知 | 非 OriginOS 设备倒计时由系统 `Chronometer` 走秒，正文进度仍每 30 秒刷新；其余使用 30 秒刷新；均设 `setTimeoutAfter` |
| iOS 16.1+ | 使用 ActivityKit 与灵动岛 / 锁屏 Live Activity | `Text(timerInterval:countsDown:)` 限定起止区间；iOS 16.2+ 的 `ActivityContent` 将 `staleDate` 设为结束时刻（iOS 16.1 使用旧接口，无 `staleDate`） |
| 其他平台 / 不支持的系统 | 不启动实时活动，探针页展示对应平台文案或禁用提示 | — |

实时活动只在应用运行且具备通知权限、系统支持实时通知时启动；iOS 还要求应用处于前台。启动前通过 `canPostPromotedNotifications`（Android 16+）与通知权限检查可用性。

## 平台识别

[`LiveUpdatePlatform.kt`](../../android/app/src/main/kotlin/io/github/the_brotherhood_of_scu/bugaoshan/liveactivity/LiveUpdatePlatform.kt) 只负责识别与探针页文案，通知投递不依赖额外权限或第三方模块：

| 设备 | 识别条件 | 结果 |
|---|---|---|
| vivo / iQOO OriginOS | 厂商或品牌为 vivo / iQOO，且 `ro.vivo.os.build.display.id` 包含 `Origin`（缺失时回退检查 `ro.vivo.os.name`） | 探针文案为“原子岛” |
| 荣耀 MagicOS 8+ | `ro.build.version.magic` 主版本号 >= 8 | 探针文案为“灵动胶囊” |
| 荣耀 MagicOS 11+ | 同上，主版本号 >= 11 | 使用 Android 原生实时通知字段，不再附加 `notification.live.*` 厂商扩展 |
| 其他 Android | 以上条件均不满足 | 探针文案为“实时通知” |

MagicOS 8–10 仍保留 `notification.live.*` 厂商扩展以兼容旧版胶囊；OriginOS 与 OPPO 等设备继续使用厂商扩展加 Android 原生字段的组合。

## Android 通知排布

### 非 vivo Android 的 MetricStyle 双指标

API 37+ 的非 vivo 设备优先构造 `Notification.MetricStyle`，以系统指标承载布局，不添加操作按钮：

| 槽位 | 有下一节时 | 无下一节时 |
|---|---|---|
| 顶部小字 `subText` | `下一节课` | 当前课程名 |
| 左列标签 | 下一节开始时间 + 下一节课程名 | `上课地点` |
| 左列数值 | 当前课程名 | 课程地点（为空时显示“地点未填写”） |
| 右列标签 | 当前课程的下课时间 + 地点 | 当前阶段的里程碑时间（`HH:mm 上课` 或 `HH:mm 下课`） |
| 右列数值 | 系统倒计时（`TimeDifference` 关键指标，`semanticStyle=3`） | 系统倒计时 |

顶部与左右列内容均经过单行化和按字段截断。右列同时承担下课时间、地点与倒计时，是原生模板五个可见槽位内能容纳全部关键信息的布局。

### vivo OriginOS 的单指标

OriginOS 使用 `MetricStyle` 的单指标形式：标题为当前课程名，指标标签为 `HH:mm 下课 · 地点`（课前为 `HH:mm 上课 · 地点`），指标值为系统倒计时；有下一节时在通知操作行显示 `下节 HH:mm · 课程`。状态栏短文案使用当前阶段的里程碑时间。

### 回退路径

- API 37+ 若 `MetricStyle` 反射不可用或构造失败，回退到 `ProgressStyle`；
- API 36 使用 `ProgressStyle`，否则使用 `NotificationCompat.BigTextStyle`；
- `ProgressStyle` 回退路径通过 30 秒刷新更新标题分钟数与进度，不启用系统 `Chronometer`；API <36 的旧回退路径对非 OriginOS 启用系统 `Chronometer` 走秒，并同样每 30 秒刷新正文进度；OriginOS 旧回退路径每 30 秒刷新正文进度与阶段时间，不显示独立倒计时。

这些回退路径与 vivo 单指标、荣耀双指标共用 `LiveActivityChannel` 的 `start` / `update` / `end` 契约。

## 生命周期与计时

### 启动、更新与结束

- Dart 层通过 [`live_activity_service.dart`](../../lib/services/reminder/live_activity_service.dart) 调用 `bugaoshan/live_activity` 通道；Android 侧由 [`LiveActivityChannel.kt`](../../android/app/src/main/kotlin/io/github/the_brotherhood_of_scu/bugaoshan/liveactivity/LiveActivityChannel.kt) 接收，并交给 [`AndroidLiveUpdatesManager.kt`](../../android/app/src/main/kotlin/io/github/the_brotherhood_of_scu/bugaoshan/liveactivity/AndroidLiveUpdatesManager.kt) 投递。
- 通知使用固定 ID `0x4C495645` 与低重要性渠道 `bugaoshan_live_activity_v2`，同一时间只保留一条课程实时通知；更新会覆盖旧状态，避免多条胶囊并存。
- [`live_activity_coordinator.dart`](../../lib/services/reminder/live_activity_coordinator.dart) 默认每 60 秒评估一次课表，另外在课表数据变化、应用前台恢复时触发同步。Android 会在下一节课开始前最多 15 分钟进入课前倒计时窗口。

### 课前倒计时与到点切换

- 课前阶段以即将开始的课程作为活动课程，`startAt` 为上课时间、`endAt` 为课程结束时间；顶部和标签展示当前课前阶段，不添加“下节”操作行。
- 原生侧 `scheduleRefresh` 在到达上课时刻后重发一次通知，将“距上课”切换为课中卡片；`MetricStyle` 路径由系统计时，不再按 30 秒刷新；`ProgressStyle` 与 API <36 回退路径继续每 30 秒刷新标题/进度，旧版非 OriginOS 的倒计时由系统 `Chronometer` 走秒。
- 课程结束前由 `setTimeoutAfter` 设置系统级超时；到点后通知由系统取消，App 侧的 Handler 清理只作为兜底，避免设备休眠或进程挂起时通知残留并显示负数倒计时。
- 原生会话在到点自动结束后，若 Dart 侧已经进入下一节课前窗口，`LiveActivityNoActiveSessionException` 捕获分支会在同一轮询内以 `force` 方式重试一次 `start`，避免课前倒计时晚一个轮询周期出现。

### 用户划掉与权限

- 通知通过 `deleteIntent` 连接 [`LiveUpdateDismissReceiver.kt`](../../android/app/src/main/kotlin/io/github/the_brotherhood_of_scu/bugaoshan/liveactivity/LiveUpdateDismissReceiver.kt)。用户主动划掉后，原生层记住当前会话已被划掉，同一会话的后续 `update` 被忽略；若在课前阶段划掉，本门课进入课中时也不再自动重建，下一门课才会重新 `start`。
- 用户关闭通知权限后，`isSupported` 返回 false；通道的 `start` / `update` 会返回错误，协调器停止或按权限状态重试，不在前台时跳过本轮调度。

## 文本与适配边界

- 实时通知不使用自定义 `RemoteViews`：自定义视图会触发 `containsCustomViews()`，导致通知失去 promoted ongoing 能力与系统胶囊，因此排布只能使用系统原生模板的槽位。
- 由于原生模板不允许应用设置字号、内边距或滚动，Android 采用单行化、按 Unicode 码点截断与分槽位限长，而不是 marquee 或动态缩放。
- 已定义的截断上限位于 `AndroidLiveUpdatesManager.kt` 的 `MAX_*` 常量中：课程标题 40、地点 16、下节课程名 14、下节地点 12、指标标签 34、原生标题 14、右列时间地点标签 16、短关键文本课程名 7、厂商胶囊标题 16、胶囊正文 36、厂商位置 24、厂商下节预告 60（按 Unicode 码点计）。`ellipsize` 在截断时追加 `…`，`singleLine` 将换行和连续空白压为单个空格。
- Android 模板的字号、行高、圆角与摄像头避让由系统或厂商控制；当前排布是在这些限制下可保留胶囊与系统倒计时的折中方案，不是对所有设备的“全局最佳视觉效果”承诺。

## 与 iOS 实时活动的边界

- iOS 的 [`CourseLiveActivity.swift`](../../ios/CourseWidget/CourseLiveActivity.swift) 使用 `Text(timerInterval: safeTimerInterval(from:to:), countsDown: true)`，将倒计时限制在 `[startAt, endAt]` 内；`safeTimerInterval` 还会处理起止顺序反置与区间相等（扩展 1 秒）的退化情况。[`LiveActivityChannel.swift`](../../ios/Runner/LiveActivityChannel.swift) 在 iOS 16.2+ 的启动与更新中把 `ActivityContent` 的 `staleDate` 设为 `endAt`；iOS 16.1 走旧式启动/更新接口，不设置 `staleDate`。
- iOS 不会因为应用侧停止更新而把系统倒计时显示成负数；Android 的 `TimeDifference` 与系统 `Chronometer` 没有同样的区间上限，因此由 `setTimeoutAfter` 做系统级取消来保证到点释放。
- iOS 的终点由系统时间区间控制，Android 的终点由系统超时控制；两端都不依赖前台 Dart 定时器来停止计时。
- Android 专属行为（15 分钟课前窗口、`nextStartAtMillis` 下发、`NO_ACTIVE_ACTIVITY` 同 tick 重试）在 Dart 与通道层按平台守卫，iOS 不进入这些分支；iOS 原生实时活动代码未修改。

## 验证状态与已知限制

- Dart 侧测试：
  - [`live_activity_service_test.dart`](../../test/live_activity_service_test.dart) 覆盖方法通道、异常映射、仅 Android 下发的 `nextStartAt` 参数与 `platformFlavor`；
  - [`live_activity_coordinator_test.dart`](../../test/live_activity_coordinator_test.dart) 覆盖 `LiveCourseResolver` 的当前课程、下一节与时间边界解析，coordinator 的课前窗口、`pre|` 会话切换、结束与 `NO_ACTIVE_ACTIVITY` 重试，以及 iOS 不进入 Android 专属分支的隔离用例；
  - [`live_activity_probe_view_test.dart`](../../test/live_activity_probe_view_test.dart) 覆盖探针页在不同平台文案、按钮启用条件、通道参数与异常提示。
- Android 原生管理器当前没有 JVM/仪器测试，其行为通过 Android 构建、静态检查和真机手动验收确认。
- 真机已验证设备：vivo X Fold 5（OriginOS 7，Android 17）与荣耀 GT Pro（MagicOS 11，Android 17）上的卡片展示、倒计时与到期释放；vivo X Fold 5 的展开态与折叠态卡片显示已在真机确认。其他同品牌或不同品牌设备的实际效果尚未验证，这是当前样本的已知限制。
- vivo 原厂对第三方原生实时通知存在系统白名单限制；本仓库只负责按原生规范投递通知与厂商扩展字段，不包含设备侧白名单注入代码。当前真机上的原子岛显示依赖测试环境的系统权限/白名单配置，不能视为所有 OriginOS 7 用户开箱即得的直接效果。
- 原生层的课前重发、`setTimeoutAfter` 系统取消与 `deleteIntent` 处理仍没有 JVM/仪器测试；这些行为依赖原生回调顺序与真机验证，后续改动应优先补充 Android 测试覆盖。

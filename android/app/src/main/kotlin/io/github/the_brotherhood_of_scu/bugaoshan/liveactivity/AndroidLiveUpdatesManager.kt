package io.github.the_brotherhood_of_scu.bugaoshan.liveactivity

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Annotation as SemanticAnnotation
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StyleSpan
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.github.the_brotherhood_of_scu.bugaoshan.MainActivity
import io.github.the_brotherhood_of_scu.bugaoshan.R
import java.text.SimpleDateFormat
import java.time.Instant
import java.util.Date
import java.util.Locale

/**
 * Android 平台实时活动 / 状态栏胶囊（Live Updates）统一管理器。
 *
 * 遵循多层级标准与多厂商双兼容架构：
 * 1. Android 16 (API 36) 原生 Live Updates 规范：
 *    - `Notification.ProgressStyle` 作为通知样式，让 OriginOS 7 选择
 *      ProgressStyleHandler 并进入原厂原子岛「点击展开大卡」链路；
 *    - `setRequestPromotedOngoing(true)` 请求提升为状态栏胶囊；
 *    - `setShortCriticalText(...)` 状态栏紧凑胶囊文案（严格控制在 96dp 容纳范围内）；
 *    - 遵循官方 Dismissal 规范：绑定 `setDeleteIntent`，用户主动划掉后不再重新发送；
 *    - 探测 `canPostPromotedNotifications()` 胶囊开关状态；
 * 2. 荣耀 MagicOS 灵动胶囊 与 OPPO ColorOS 流体云 双兼容映射协议：
 *    - 注入 `notification.live.*` 胶囊与展开卡片配置 Bundle；
 * 3. 传统 Android 系统（API < 36）平滑降级：
 *    - 保持低优先级静默常驻卡片（`Ongoing` + `BigTextStyle`），下课自动销毁。
 */
object AndroidLiveUpdatesManager {

    private const val TAG = "AndroidLiveUpdates"

    /**
     * 实时活动专用通知渠道 ID（升级至 v2，重置历史构建的 IMPORTANCE_HIGH 缓存）。
     */
    const val CHANNEL_ID = "bugaoshan_live_activity_v2"
    private const val LEGACY_CHANNEL_ID = "bugaoshan_live_activity"

    /**
     * 实时活动固定通知 ID（"LIVE" in ASCII = 0x4C495645 = 1279874629）。
     * 保持单一会话覆盖更新，避免多条胶囊冲突。
     */
    const val LIVE_UPDATE_NOTIFICATION_ID = 0x4C495645

    // Google Android 16 (API 36) 原生 Live Updates / Promoted Ongoing 标准规范键名
    private const val EXTRA_REQUEST_PROMOTED_ONGOING = "android.requestPromotedOngoing"
    private const val EXTRA_SHORT_CRITICAL_TEXT = "android.shortCriticalText"

    // 国内主流系统（荣耀 MagicOS 8/9+ 灵动胶囊、OPPO ColorOS 15/16 流体云）协议常量
    private const val EXTRA_LIVE_OPERATION = "notification.live.operation"
    private const val EXTRA_LIVE_EVENT = "notification.live.event"
    private const val EXTRA_LIVE_TYPE = "notification.live.type"
    private const val EXTRA_LIVE_TITLE_OVERLAY = "notification.live.titleOverlay"
    private const val EXTRA_LIVE_CAPSULE = "notification.live.capsule"
    private const val EXTRA_LIVE_FEATURE = "notification.live.feature"

    private const val EXTRA_CAPSULE_STATUS = "notification.live.capsuleStatus"
    private const val EXTRA_CAPSULE_TYPE = "notification.live.capsuleType"
    private const val EXTRA_CAPSULE_TITLE = "notification.live.capsuleTitle"
    private const val EXTRA_CAPSULE_CONTENT = "notification.live.capsuleContent"
    private const val EXTRA_CAPSULE_BG_COLOR = "notification.live.capsuleBgColor"
    private const val EXTRA_CAPSULE_ICON = "notification.live.capsuleIcon"

    // 协议魔数定义
    private const val OPERATION_START = 0 // 创建/开始
    private const val OPERATION_UPDATE = 1 // 更新状态
    private const val EVENT_ORDER = "ORDER" // 行程/事件类
    private const val TYPE_ORDER_PROGRESS = 3 // 履约中状态
    private const val CAPSULE_STATUS_SHOW = 1 // 胶囊显示态
    private const val CAPSULE_TYPE_NORMAL = 1 // 常规药丸胶囊
    private const val COLOR_SCU_RED = "#C62828" // 四川大学校色主题红
    private const val COLOR_SCU_RED_INT = 0xFFC62828.toInt()
    private const val PROGRESS_SEGMENT_MAX = 100
    private const val COLOR_PROGRESS_REMAINING = 0x55888888
    private const val SEMANTIC_STYLE_CAUTION = 3
    private const val REFRESH_INTERVAL_MS = 30_000L
    private const val METRIC_TIME_DIFFERENCE_CHRONOMETER = 2
    private const val METRIC_SEMANTIC_CAUTION = 3

    // 长文本安全上限（按 Unicode 码点计），避免胶囊、卡片与操作按钮被超长的
    // 课程名、地点或下节预告撑破；正常长度的文案不受影响。
    private const val MAX_TITLE_CHARS = 40
    private const val MAX_LOCATION_CHARS = 16
    private const val MAX_SUBTEXT_CHARS = 30
    private const val MAX_NEXT_COURSE_CHARS = 14
    private const val MAX_NEXT_LOCATION_CHARS = 12
    private const val MAX_METRIC_LABEL_CHARS = 34
    private const val MAX_NATIVE_HEADER_CHARS = 14
    private const val MAX_END_TIME_LABEL_CHARS = 16
    private const val MAX_SHORT_CRITICAL_NAME_CHARS = 7
    private const val MAX_CAPSULE_TITLE_CHARS = 16
    private const val MAX_CAPSULE_CONTENT_CHARS = 36
    private const val MAX_VENDOR_LOCATION_CHARS = 24
    private const val MAX_VENDOR_NEXT_LINE_CHARS = 60
    private val WHITESPACE_REGEX = Regex("\\s+")

    private var activeSessionId: String? = null
    private val refreshHandler = Handler(Looper.getMainLooper())
    private var refreshRunnable: Runnable? = null
    private var appContext: Context? = null
    private var usesNativeMetricStyle = false

    /**
     * 记录当前会话是否已被用户在系统通知栏主动划掉。
     *
     * 遵循 Google Android 16 官方 Dismissal 规范：
     * "Don't repost Live Updates that the user dismissed. Use setDeleteIntent to detect dismissed updates."
     * 一旦用户主动划掉，后续的后台 update 均静默忽略，避免骚扰用户导致权限被系统收回；
     * 下一节新课程开始（startLiveUpdate）时重置该标志。
     */
    @Volatile
    private var dismissedByUser: Boolean = false

    // 会话状态缓存，供 update 时执行字段增量合并
    private var lastCourseName: String? = null
    private var lastLocation: String? = null
    private var lastStartAtMillis: Long? = null
    private var lastEndAtMillis: Long? = null
    private var lastNextCourseName: String? = null
    private var lastNextLocation: String? = null
    private var lastNextStartAtMillis: Long? = null

    /**
     * 检查当前设备是否支持并允许展示实时活动 / 胶囊。
     *
     * 1. 基础检查：应用通知权限是否开启；
     * 2. Android 16+ (API 36+) 专属检查：用户是否开启了 Promoted Notifications 开关。
     */
    fun isSupported(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return false
        }

        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return false

        // 探测 Android 16 (API 36) 用户级 Promoted Notifications 开关
        try {
            val method = notificationManager.javaClass.getMethod("canPostPromotedNotifications")
            val canPromote = method.invoke(notificationManager) as? Boolean
            if (canPromote != null) return canPromote
        } catch (_: Throwable) {
            // API < 36 或平台未提供该方法，依循基础通知权限
        }

        return true
    }

    /**
     * 创建实时活动专用的静默通知渠道（API 26+）。
     *
     * 采用 [NotificationManager.IMPORTANCE_LOW]，无声无横幅常驻于状态栏与通知中心，
     * 避免上课开始时弹出强打扰横幅或触发震动。若存在旧版本的 HIGH 渠道则执行清理升级。
     */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                    ?: return

            // 清理旧版可能残留的 HIGH 渠道，确保 IMPORTANCE_LOW 生效
            try {
                if (notificationManager.getNotificationChannel(LEGACY_CHANNEL_ID) != null) {
                    notificationManager.deleteNotificationChannel(LEGACY_CHANNEL_ID)
                }
            } catch (_: Throwable) {}

            val existing = notificationManager.getNotificationChannel(CHANNEL_ID)
            if (existing != null) return

            val channelName = try {
                context.getString(R.string.live_activity_channel_name)
            } catch (e: Exception) {
                "课程实时动态"
            }
            val channelDesc = try {
                context.getString(R.string.live_activity_channel_desc)
            } catch (e: Exception) {
                "上课期间状态栏胶囊与锁屏实时卡片"
            }

            val channel = NotificationChannel(
                CHANNEL_ID,
                channelName,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = channelDesc
                enableLights(false)
                enableVibration(false)
                setShowBadge(true)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }

            notificationManager.createNotificationChannel(channel)
            Log.d(TAG, "Live update channel created: $CHANNEL_ID")
        }
    }

    /**
     * 启动实时活动会话。
     *
     * @return 返回原生生成的唯一会话标识。
     */
    fun startLiveUpdate(
        context: Context,
        courseName: String,
        location: String,
        startAtMillis: Long?,
        endAtMillis: Long,
        nextCourseName: String?,
        nextLocation: String?,
        nextStartAtMillis: Long? = null,
    ): String {
        ensureChannel(context)

        // 新课程会话启动，重置用户划掉状态
        dismissedByUser = false

        val sessionId = "android_live_${System.currentTimeMillis()}"
        cacheSessionState(
            courseName = courseName,
            location = location,
            startAtMillis = startAtMillis,
            endAtMillis = endAtMillis,
            nextCourseName = nextCourseName,
            nextLocation = nextLocation,
            nextStartAtMillis = nextStartAtMillis,
        )

        postLiveNotification(
            context = context,
            operation = OPERATION_START,
            courseName = courseName,
            location = location,
            startAtMillis = startAtMillis,
            endAtMillis = endAtMillis,
            nextCourseName = nextCourseName,
            nextLocation = nextLocation,
            nextStartAtMillis = nextStartAtMillis,
        )
        activeSessionId = sessionId
        scheduleRefresh(context)
        Log.i(TAG, "Live update started: $sessionId ($courseName @ $location)")
        return sessionId
    }

    /**
     * 更新进行中的实时活动状态。
     *
     * 采用增量合并语义：传入 null 的字段继承上一次会话缓存。
     * 若用户此前已主动划掉通知，则静默忽略更新（符合 Google Android 16 规范）。
     */
    fun updateLiveUpdate(
        context: Context,
        courseName: String?,
        location: String?,
        startAtMillis: Long?,
        endAtMillis: Long?,
        nextCourseName: String?,
        nextLocation: String?,
        nextStartAtMillis: Long? = null,
    ) {
        if (dismissedByUser) {
            Log.d(TAG, "Live update was dismissed by user, skipping repost")
            return
        }

        ensureChannel(context)

        val effectiveCourseName = courseName ?: lastCourseName
            ?: context.getString(R.string.live_activity_current_course)
        val effectiveLocation = location ?: lastLocation ?: ""
        val effectiveStartAtMillis = startAtMillis ?: lastStartAtMillis
        val effectiveEndAtMillis: Long =
            endAtMillis ?: lastEndAtMillis ?: System.currentTimeMillis()
        val effectiveNextCourseName = nextCourseName ?: lastNextCourseName
        val effectiveNextLocation = nextLocation ?: lastNextLocation
        val effectiveNextStartAtMillis = nextStartAtMillis ?: lastNextStartAtMillis

        cacheSessionState(
            courseName = effectiveCourseName,
            location = effectiveLocation,
            startAtMillis = effectiveStartAtMillis,
            endAtMillis = effectiveEndAtMillis,
            nextCourseName = effectiveNextCourseName,
            nextLocation = effectiveNextLocation,
            nextStartAtMillis = effectiveNextStartAtMillis,
        )

        postLiveNotification(
            context = context,
            operation = OPERATION_UPDATE,
            courseName = effectiveCourseName,
            location = effectiveLocation,
            startAtMillis = effectiveStartAtMillis,
            endAtMillis = effectiveEndAtMillis,
            nextCourseName = effectiveNextCourseName,
            nextLocation = effectiveNextLocation,
            nextStartAtMillis = effectiveNextStartAtMillis,
        )
        scheduleRefresh(context)
        Log.d(TAG, "Live update updated ($effectiveCourseName)")
    }

    /**
     * 结束并清除实时活动。
     *
     * 直接调用 [NotificationManager.cancel]，避免与异步 notify 发生 IPC 竞态，
     * 同时规避空文本投递导致的脏文本展示。
     */
    fun endLiveUpdate(context: Context) {
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

        notificationManager.cancel(LIVE_UPDATE_NOTIFICATION_ID)
        activeSessionId = null
        dismissedByUser = false
        cancelRefresh()
        clearSessionState()
        Log.i(TAG, "Live update ended and cancelled")
    }

    /**
     * 用户主动从通知中心划掉通知的回调入口（由 [LiveUpdateDismissReceiver] 触发）。
     */
    fun onUserDismissed() {
        Log.i(TAG, "User dismissed live update notification, marking session as dismissed")
        activeSessionId = null
        dismissedByUser = true
        cancelRefresh()
        clearSessionState()
    }

    /**
     * 查询是否存在活跃会话。
     *
     * 结合内存标识与系统真实存活通知：即使应用进程在后台被回收重启，
     * 只要通知栏/状态栏胶囊依然存在且未被划掉，即视为处于活跃状态并支持隐式恢复会话，
     * 避免向 Dart 误报 NO_ACTIVE_ACTIVITY。
     */
    fun hasActiveSession(context: Context? = null): Boolean {
        if (dismissedByUser) return false
        if (activeSessionId != null) return true
        if (context == null) return false

        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return false

        val hasActiveNotification = notificationManager.activeNotifications.any {
            it.id == LIVE_UPDATE_NOTIFICATION_ID
        }
        if (hasActiveNotification) {
            activeSessionId = "android_live_restored"
            return true
        }
        return false
    }

    private fun cacheSessionState(
        courseName: String,
        location: String,
        startAtMillis: Long?,
        endAtMillis: Long?,
        nextCourseName: String?,
        nextLocation: String?,
        nextStartAtMillis: Long?,
    ) {
        lastCourseName = courseName
        lastLocation = location
        lastStartAtMillis = startAtMillis
        lastEndAtMillis = endAtMillis
        lastNextCourseName = nextCourseName
        lastNextLocation = nextLocation
        lastNextStartAtMillis = nextStartAtMillis
    }

    private fun clearSessionState() {
        lastCourseName = null
        lastLocation = null
        lastStartAtMillis = null
        lastEndAtMillis = null
        lastNextCourseName = null
        lastNextLocation = null
        lastNextStartAtMillis = null
    }

    private fun postLiveNotification(
        context: Context,
        operation: Int,
        courseName: String,
        location: String,
        startAtMillis: Long?,
        endAtMillis: Long,
        nextCourseName: String?,
        nextLocation: String?,
        nextStartAtMillis: Long?,
    ) {
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

        val contentIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            LIVE_UPDATE_NOTIFICATION_ID,
            contentIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        // 绑定 deleteIntent 监听用户主动划掉通知
        val deleteIntent = Intent(context, LiveUpdateDismissReceiver::class.java).apply {
            action = LiveUpdateDismissReceiver.ACTION_DISMISS
        }
        val deletePendingIntent = PendingIntent.getBroadcast(
            context,
            LIVE_UPDATE_NOTIFICATION_ID,
            deleteIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val now = System.currentTimeMillis()
        val effectiveStartAtMillis = startAtMillis ?: now
        val isPreClass = effectiveStartAtMillis > now
        // 原厂 getRightIslandContent()：showWhen=true 且 when - now >= 120s 时，
        // 胶囊右翼自动使用系统倒计时；临近/超过目标时刻回退为 shortCriticalText。
        val countdownTargetMillis = if (isPreClass) effectiveStartAtMillis else endAtMillis
        // 系统级超时取消：避免设备休眠/进程挂起时 App 主线程清理延迟，
        // 导致系统倒计时越过终点后继续显示负数。
        val timeoutAfterMillis = (endAtMillis - now).coerceAtLeast(1L)

        val safeCourseName = singleLine(courseName).ifEmpty {
            context.getString(R.string.live_activity_current_course)
        }
        val safeLocation = singleLine(location)
        val safeNextCourseName = singleLine(nextCourseName)
        val safeNextLocation = singleLine(nextLocation)
        val shortLocation = ellipsize(safeLocation, MAX_LOCATION_CHARS)

        val startTimeText = formatTime(effectiveStartAtMillis)
        val endTimeText = formatTime(endAtMillis)
        val startsAtText = if (startTimeText.isNotEmpty()) {
            context.getString(R.string.live_activity_starts_at, startTimeText)
        } else {
            ""
        }
        val endsAtText = if (endTimeText.isNotEmpty()) {
            context.getString(R.string.live_activity_ends_at, endTimeText)
        } else {
            ""
        }
        val shortCriticalText = when {
            isPreClass && startsAtText.isNotEmpty() -> startsAtText
            endsAtText.isNotEmpty() -> endsAtText
            // 极端情况下没有可用时间：退回短课程名，控制在胶囊可容纳的宽度内。
            else -> ellipsize(safeCourseName, MAX_SHORT_CRITICAL_NAME_CHARS)
        }

        val nextStartTimeText = formatTime(nextStartAtMillis)
        val shortNextCourseName = ellipsize(safeNextCourseName, MAX_NEXT_COURSE_CHARS)
        val nextLine = buildString {
            if (shortNextCourseName.isNotEmpty()) {
                append(
                    context.getString(
                        R.string.live_activity_next_course,
                        shortNextCourseName,
                    ),
                )
                if (nextStartTimeText.isNotEmpty()) {
                    append(" ").append(nextStartTimeText)
                }
                if (safeNextLocation.isNotEmpty()) {
                    append(" · ").append(
                        ellipsize(safeNextLocation, MAX_NEXT_LOCATION_CHARS),
                    )
                }
            }
        }
        val nextLineCompact = ellipsize(nextLine, MAX_SUBTEXT_CHARS)
        val nextActionTitle = if (shortNextCourseName.isEmpty()) {
            ""
        } else {
            buildString {
                append(
                    context.getString(
                        R.string.live_activity_next_action,
                        shortNextCourseName,
                    ),
                )
                if (nextStartTimeText.isNotEmpty()) {
                    append(" ").append(nextStartTimeText)
                }
            }
        }
        val metricNextActionTitle = if (shortNextCourseName.isEmpty()) {
            ""
        } else if (nextStartTimeText.isNotEmpty()) {
            context.getString(
                R.string.live_activity_next_action_time,
                nextStartTimeText,
                shortNextCourseName,
            )
        } else {
            context.getString(R.string.live_activity_next_action, shortNextCourseName)
        }

        val totalMillis = (endAtMillis - effectiveStartAtMillis).coerceAtLeast(1L)
        val elapsedMillis = (now - effectiveStartAtMillis).coerceIn(0L, totalMillis)
        val progressPercent = ((elapsedMillis * PROGRESS_SEGMENT_MAX) / totalMillis)
            .toInt()
            .coerceIn(0, PROGRESS_SEGMENT_MAX)
        val totalMinutes = ((totalMillis + 59_999L) / 60_000L).coerceAtLeast(1L)

        // 原厂 ProgressStyle 大卡不渲染 subText，但正文区域是两行多行 TextView。
        // ProgressStyle 降级路径的正文信息；MetricStyle 路径下正文不显示，
        // 关键信息由独立指标承载。
        val remainingMinutes = ((endAtMillis - now + 59_999L) / 60_000L).coerceAtLeast(0L)
        val startsInMinutes = ((effectiveStartAtMillis - now + 59_999L) / 60_000L)
            .coerceAtLeast(1L)
        val countdownText = if (isPreClass) {
            context.getString(R.string.live_activity_starts_in_compact, startsInMinutes)
        } else {
            context.getString(R.string.live_activity_remaining_compact, remainingMinutes)
        }
        val firstLine = if (isPreClass) {
            buildString {
                if (shortLocation.isNotEmpty()) append(shortLocation).append(" · ")
                if (startsAtText.isNotEmpty()) {
                    append(startsAtText)
                } else {
                    append(context.getString(R.string.live_activity_upcoming))
                }
            }
        } else {
            buildString {
                if (shortLocation.isNotEmpty()) append(shortLocation).append(" · ")
                if (endsAtText.isNotEmpty()) {
                    append(endsAtText)
                } else {
                    append(context.getString(R.string.live_activity_in_progress))
                }
            }
        }
        val detailsLine = if (isPreClass) {
            context.getString(R.string.live_activity_total_minutes, totalMinutes)
        } else {
            context.getString(
                R.string.live_activity_progress_detail,
                progressPercent,
                totalMinutes,
            )
        }
        val contentText = listOf(firstLine, detailsLine)
            .filter { it.isNotEmpty() }
            .joinToString("\n")

        val liveExtras = buildVendorLiveExtras(
            context = context,
            operation = operation,
            courseName = ellipsize(safeCourseName, MAX_TITLE_CHARS),
            location = ellipsize(safeLocation, MAX_VENDOR_LOCATION_CHARS),
            shortCriticalText = shortCriticalText,
            contentText = ellipsize(contentText, MAX_CAPSULE_CONTENT_CHARS),
            nextLine = ellipsize(nextLine, MAX_VENDOR_NEXT_LINE_CHARS),
            isPreClass = isPreClass,
            startAtMillis = effectiveStartAtMillis,
            endAtMillis = endAtMillis,
        )

        usesNativeMetricStyle = false
        // Android 17+：MetricStyle 提供系统驱动的 TimeDifference 倒计时。
        // 单指标布局：课程名放在标题，标题下方小字为「时间 · 地点」，
        // 右侧是原厂倒计时；下节信息作为底部操作行。
        if (Build.VERSION.SDK_INT >= 37) {
            val isVivo = LiveUpdatePlatform.isVivoOriginOs()
            val metricStyle = buildMetricStyle(
                context = context,
                isPreClass = isPreClass,
                courseName = safeCourseName,
                location = safeLocation,
                nextCourseName = shortNextCourseName,
                nextStartTimeText = nextStartTimeText,
                startTimeText = startTimeText,
                endTimeText = endTimeText,
                countdownTargetMillis = countdownTargetMillis,
            )
            if (metricStyle != null) {
                val builder = Notification.Builder(context, CHANNEL_ID)
                    .setSmallIcon(R.drawable.ic_notification)
                    .setContentTitle(styledTitle(ellipsize(safeCourseName, MAX_TITLE_CHARS), ""))
                    .setContentText(
                        nextLineCompact.ifEmpty { ellipsize(contentText, MAX_SUBTEXT_CHARS) },
                    )
                    .setStyle(metricStyle)
                    .setContentIntent(pendingIntent)
                    .setDeleteIntent(deletePendingIntent)
                    .setOngoing(true)
                    .setAutoCancel(false)
                    .setOnlyAlertOnce(true)
                    .setPriority(Notification.PRIORITY_LOW)
                    .setVisibility(Notification.VISIBILITY_PUBLIC)
                    .setCategory(Notification.CATEGORY_EVENT)
                    .setColor(COLOR_SCU_RED_INT)
                    .setWhen(countdownTargetMillis)
                    .setShowWhen(true)
                    .setTimeoutAfter(timeoutAfterMillis)
                if (isVivo) {
                    builder.setShortCriticalText(shortCriticalText)
                }
                // 原生 Android 的 MetricStyle 展开卡用 subText 占据顶部标题位；
                // vivo OriginOS 使用自己的模板（contentTitle 为标题），作为例外单独处理。
                if (LiveUpdatePlatform.isVivoOriginOs()) {
                    if (shortLocation.isNotEmpty()) builder.setSubText(shortLocation)
                } else {
                    val nativeHeader = if (shortNextCourseName.isNotEmpty()) {
                        context.getString(R.string.live_activity_next_class)
                    } else {
                        safeCourseName
                    }
                    builder.setSubText(ellipsize(nativeHeader, MAX_NATIVE_HEADER_CHARS))
                }
                if (isVivo && metricNextActionTitle.isNotEmpty()) {
                    builder.addAction(
                        Notification.Action.Builder(
                            Icon.createWithResource(context, R.drawable.ic_live_next),
                            metricNextActionTitle,
                            pendingIntent,
                        ).build(),
                    )
                }
                val metricExtras = Bundle(liveExtras)
                if (!isVivo) {
                    // 去掉短文本后，原生 Android 胶囊会优先使用 critical metric 的系统倒计时。
                    metricExtras.remove(EXTRA_SHORT_CRITICAL_TEXT)
                }
                builder.addExtras(metricExtras)
                notificationManager.notify(LIVE_UPDATE_NOTIFICATION_ID, builder.build())
                usesNativeMetricStyle = true
                cancelRefresh()
                Log.d(
                    TAG,
                    "Live update posted (MetricStyle): pkg=${context.packageName} " +
                        "preClass=$isPreClass target=$countdownTargetMillis " +
                        "shortCritical=$shortCriticalText",
                )
                return
            }
        }

        // Android 16+：使用平台 Notification.ProgressStyle，OriginOS 7 的
        // ProgressStyleHandler 会把点击胶囊的行为交给原厂「展开大卡」链路。
        val useSystemChronometer =
            !LiveUpdatePlatform.isVivoOriginOs() && countdownTargetMillis > now
        if (Build.VERSION.SDK_INT >= 36) {
            val progressStyle = Notification.ProgressStyle()
            val elapsedLength = progressPercent.coerceIn(0, PROGRESS_SEGMENT_MAX)
            val remainingLength = PROGRESS_SEGMENT_MAX - elapsedLength
            if (elapsedLength > 0) {
                progressStyle.addProgressSegment(
                    Notification.ProgressStyle.Segment(elapsedLength)
                        .setColor(COLOR_SCU_RED_INT),
                )
            }
            if (remainingLength > 0) {
                progressStyle.addProgressSegment(
                    Notification.ProgressStyle.Segment(remainingLength)
                        .setColor(COLOR_PROGRESS_REMAINING),
                )
            }
            progressStyle
                .setProgress(progressPercent)
                .setProgressIndeterminate(false)
                .setStyledByProgress(true)

            val builder = Notification.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(
                    styledTitle(ellipsize(safeCourseName, MAX_TITLE_CHARS), countdownText),
                )
                .setContentText(styledContentText(contentText))
                .setStyle(progressStyle)
                .setContentIntent(pendingIntent)
                .setDeleteIntent(deletePendingIntent)
                .setOngoing(true)
                .setAutoCancel(false)
                .setOnlyAlertOnce(true)
                .setPriority(Notification.PRIORITY_LOW)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setCategory(Notification.CATEGORY_EVENT)
                .setColor(COLOR_SCU_RED_INT)
                .setWhen(countdownTargetMillis)
                .setShowWhen(true)
                .setShortCriticalText(shortCriticalText)
                .setTimeoutAfter(timeoutAfterMillis)
            // 非 OriginOS 设备叠加系统原生 chronometer 倒计时；OriginOS 保持原行为不变。
            if (useSystemChronometer) {
                builder.setUsesChronometer(true)
                builder.setChronometerCountDown(true)
            }
            if (nextLineCompact.isNotEmpty()) {
                builder.setSubText(nextLineCompact)
            }
            if (nextActionTitle.isNotEmpty()) {
                builder.addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(context, R.drawable.ic_live_next),
                        nextActionTitle,
                        pendingIntent,
                    ).build(),
                )
            }
            builder.addExtras(liveExtras)
            notificationManager.notify(LIVE_UPDATE_NOTIFICATION_ID, builder.build())
            Log.d(
                TAG,
                "Live update posted (ProgressStyle): pkg=${context.packageName} " +
                    "preClass=$isPreClass progress=$progressPercent target=$countdownTargetMillis " +
                    "shortCritical=$shortCriticalText",
            )
            return
        }

        // API < 36 或非 Android 16 平台：保持原有低优先级常驻卡片降级。
        val milestoneText = if (isPreClass) startsAtText else endsAtText
        val summaryText = buildString {
            if (shortLocation.isNotEmpty()) append(shortLocation)
            if (milestoneText.isNotEmpty()) {
                if (isNotEmpty()) append("  |  ")
                append(milestoneText)
            }
            if (nextLine.isNotEmpty()) {
                append("\n").append(nextLine)
            }
        }

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(ellipsize(safeCourseName, MAX_TITLE_CHARS))
            .setContentText(contentText)
            .setStyle(NotificationCompat.BigTextStyle().bigText(summaryText))
            .setContentIntent(pendingIntent)
            .setDeleteIntent(deletePendingIntent)
            .setOngoing(true) // Promoted Ongoing 必须满足 ongoing 约束
            .setAutoCancel(false)
            .setPriority(NotificationCompat.PRIORITY_LOW) // 静默无感常驻
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_EVENT)
            .setWhen(countdownTargetMillis)
            .setShowWhen(false) // 旧平台不显示时间，避免与短文案冲突
            .setTimeoutAfter(timeoutAfterMillis)
            .addExtras(liveExtras)
        if (useSystemChronometer) {
            // 非 OriginOS 的旧系统：显示系统原生倒计时，而不是 30 秒刷新一次的静态分钟。
            builder.setShowWhen(true)
            builder.setUsesChronometer(true)
            builder.setChronometerCountDown(true)
        }
        if (nextLineCompact.isNotEmpty()) {
            builder.setSubText(nextLineCompact)
        }
        notificationManager.notify(LIVE_UPDATE_NOTIFICATION_ID, builder.build())
        // 系统 Chronometer 已接管非 OriginOS 的倒计时，不再需要 App 的 30 秒重发。
        if (useSystemChronometer) {
            usesNativeMetricStyle = true
            cancelRefresh()
        }
    }

    /**
     * 原生侧刷新调度：
     * - 课前：到上课时刻重发一次，把「距上课」切换为课中卡片；
     * - 系统计时器接管倒计时后：不再 30 秒重发，由系统 timeoutAfter 自动取消，
     *   Handler 仅作兜底的状态清理；
     * - 其余情况（如 OriginOS、旧系统未启用系统计时）：每 30 秒刷新进度与剩余时间。
     */
    private fun scheduleRefresh(context: Context) {
        appContext = context.applicationContext
        cancelRefresh()
        val now = System.currentTimeMillis()
        val endAt = lastEndAtMillis ?: return
        if (now >= endAt) {
            if (activeSessionId != null) endLiveUpdate(context)
            return
        }
        val startAt = lastStartAtMillis
        val pendingClassStart = startAt != null && startAt > now
        val delayMs = when {
            pendingClassStart -> (startAt!! - now + 500L).coerceAtLeast(500L)
            usesNativeMetricStyle -> (endAt - now).coerceAtLeast(500L)
            else -> minOf(
                REFRESH_INTERVAL_MS,
                (endAt - now).coerceAtLeast(500L),
            )
        }
        val runnable = object : Runnable {
            override fun run() {
                if (dismissedByUser || activeSessionId == null) return
                val ctx = appContext ?: return
                val endAt = lastEndAtMillis ?: return
                if (System.currentTimeMillis() >= endAt) {
                    endLiveUpdate(ctx)
                    return
                }
                // 到上课时刻重发一次，或按周期刷新非系统计时路径的进度信息。
                if (pendingClassStart || !usesNativeMetricStyle) {
                    postLiveNotification(
                        context = ctx,
                        operation = OPERATION_UPDATE,
                        courseName = lastCourseName
                            ?: ctx.getString(R.string.live_activity_current_course),
                        location = lastLocation ?: "",
                        startAtMillis = lastStartAtMillis,
                        endAtMillis = endAt,
                        nextCourseName = lastNextCourseName,
                        nextLocation = lastNextLocation,
                        nextStartAtMillis = lastNextStartAtMillis,
                    )
                }
                scheduleRefresh(ctx)
            }
        }
        refreshRunnable = runnable
        refreshHandler.postDelayed(runnable, delayMs)
    }

    private fun cancelRefresh() {
        refreshRunnable?.let { refreshHandler.removeCallbacks(it) }
        refreshRunnable = null
    }

    private fun buildVendorLiveExtras(
        context: Context,
        operation: Int,
        courseName: String,
        location: String,
        shortCriticalText: String,
        contentText: String,
        nextLine: String,
        isPreClass: Boolean,
        startAtMillis: Long?,
        endAtMillis: Long?,
    ): Bundle {
        val startTimeText = formatTime(startAtMillis)
        val endTimeText = formatTime(endAtMillis)
        val capsuleTitle = ellipsize(courseName, MAX_CAPSULE_TITLE_CHARS)
        val capsuleContent = ellipsize(
            if (location.isNotEmpty()) location else contentText,
            MAX_CAPSULE_CONTENT_CHARS,
        )
        val feature = Bundle().apply {
            putString("courseName", courseName)
            putString("location", location)
            putString("milestone", if (isPreClass) "start" else "end")
            if (nextLine.isNotEmpty()) putString("nextLine", nextLine)
            putString("endTime", endTimeText)
            putString("startTime", startTimeText)
        }
        return Bundle().apply {
            // Google Android 16 (API 36) 原生 Live Updates 标准规范
            putBoolean(EXTRA_REQUEST_PROMOTED_ONGOING, true)
            putCharSequence(EXTRA_SHORT_CRITICAL_TEXT, shortCriticalText)
            // 荣耀 MagicOS 11+ 经设备侧核实消费的是 Android 原生实时通知字段，
            // 不再塞 notification.live.* 厂商协议；MagicOS 8~10 仍保留厂商字段兼容。
            if (LiveUpdatePlatform.isHonorMagicOsNativeLive()) return@apply
            // 荣耀 MagicOS 灵动胶囊 & OPPO ColorOS 流体云双兼容协议字段
            putInt(EXTRA_LIVE_OPERATION, operation)
            putString(EXTRA_LIVE_EVENT, EVENT_ORDER)
            putInt(EXTRA_LIVE_TYPE, TYPE_ORDER_PROGRESS)
            putCharSequence(EXTRA_LIVE_TITLE_OVERLAY, ellipsize(courseName, MAX_TITLE_CHARS))
            putBundle(
                EXTRA_LIVE_CAPSULE,
                Bundle().apply {
                    putInt(EXTRA_CAPSULE_STATUS, CAPSULE_STATUS_SHOW)
                    putInt(EXTRA_CAPSULE_TYPE, CAPSULE_TYPE_NORMAL)
                    putString(EXTRA_CAPSULE_TITLE, capsuleTitle)
                    putString(EXTRA_CAPSULE_CONTENT, capsuleContent)
                    putString(EXTRA_CAPSULE_BG_COLOR, COLOR_SCU_RED)
                    putString("capsuleTitle", capsuleTitle)
                    putString("capsuleContent", contentText)
                    putString("capsuleBgColor", COLOR_SCU_RED)
                    try {
                        putParcelable(
                            EXTRA_CAPSULE_ICON,
                            Icon.createWithResource(context, R.drawable.ic_notification),
                        )
                    } catch (_: Throwable) {
                    }
                },
            )
            putBundle(EXTRA_LIVE_FEATURE, feature)
        }
    }

    private fun formatTime(millis: Long?): String {
        if (millis == null || millis <= 0) return ""
        return try {
            val sdf = SimpleDateFormat("HH:mm", Locale.getDefault())
            sdf.format(Date(millis))
        } catch (e: Exception) {
            ""
        }
    }

    private fun styledTitle(text: String, countdownText: String): CharSequence {
        val fullText = if (countdownText.isEmpty()) text else "$text  ·  $countdownText"
        val span = SpannableString(fullText)
        span.setSpan(
            StyleSpan(Typeface.BOLD),
            0,
            span.length,
            Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
        )
        if (countdownText.isNotEmpty()) {
            val countdownStart = span.length - countdownText.length
            // 平台会剥离 promoted ongoing 通知里的 ForegroundColorSpan，
            // 但会保留 semantic style 注解并映射为系统语义色。
            span.setSpan(
                SemanticAnnotation(
                    "android.app.notification.semanticStyle",
                    SEMANTIC_STYLE_CAUTION.toString(),
                ),
                countdownStart,
                span.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
        return span
    }

    private fun styledContentText(text: String): CharSequence {
        val span = SpannableString(text)
        val firstLine = text.substringBefore("\n")
        if (firstLine.isNotEmpty()) {
            span.setSpan(
                StyleSpan(Typeface.BOLD),
                0,
                firstLine.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
        return span
    }

    /**
     * 通过反射使用 Android 17 新增的 Notification.MetricStyle。
     *
     * 项目 compileSdk 36 还没有 MetricStyle 的编译期符号，因此这里仅在 API 37+
     * 运行时按需构造；任何反射失败都会返回 null，由 ProgressStyle 降级路径接管。
     */
    private fun buildMetricStyle(
        context: Context,
        isPreClass: Boolean,
        courseName: String,
        location: String,
        nextCourseName: String,
        nextStartTimeText: String,
        startTimeText: String,
        endTimeText: String,
        countdownTargetMillis: Long,
    ): Notification.Style? {
        return try {
            val metricStyleClass = Class.forName("android.app.Notification\$MetricStyle")
            val metricClass = Class.forName("android.app.Notification\$Metric")
            val metricValueClass = Class.forName("android.app.Notification\$Metric\$MetricValue")
            val timeDifferenceClass =
                Class.forName("android.app.Notification\$Metric\$TimeDifference")

            val style = metricStyleClass.getDeclaredConstructor().newInstance()
            val metricConstructor = metricClass.getConstructor(
                metricValueClass,
                CharSequence::class.java,
                Integer.TYPE,
            )
            val addMetric = metricStyleClass.getMethod("addMetric", metricClass)

            val milestoneLabel = context.getString(
                if (isPreClass) {
                    R.string.live_activity_starts_at
                } else {
                    R.string.live_activity_ends_at
                },
                if (isPreClass) startTimeText else endTimeText,
            )
            val forTimer = timeDifferenceClass.getMethod(
                "forTimer",
                Instant::class.java,
                Integer.TYPE,
            )
            val timerValue = forTimer.invoke(
                null,
                Instant.ofEpochMilli(countdownTargetMillis),
                METRIC_TIME_DIFFERENCE_CHRONOMETER,
            )
            if (!LiveUpdatePlatform.isVivoOriginOs()) {
                // 原生 Android：双指标，无操作行。有下节时：
                // 顶部 = 「下一节课」；左列 = 下节开始时间 + 下节课程 / 当前课程；
                // 右列 = 当前课程下课时间 + 地点 / 系统倒计时。无下节时不显示下节信息。
                val fixedTextClass =
                    Class.forName("android.app.Notification\$Metric\$FixedText")
                val hasNextClass = nextCourseName.isNotEmpty()
                val locationText = ellipsize(location, MAX_LOCATION_CHARS)
                val leftLabel: String
                val leftValue: String
                val rightLabel: String
                if (hasNextClass) {
                    val nextClassLine = buildString {
                        if (nextStartTimeText.isNotEmpty()) {
                            append(nextStartTimeText).append(" ")
                        }
                        append(nextCourseName)
                    }
                    leftLabel = ellipsize(nextClassLine, MAX_NEXT_COURSE_CHARS)
                    leftValue = ellipsize(courseName, MAX_NEXT_COURSE_CHARS)
                        .ifEmpty { context.getString(R.string.live_activity_current_course) }
                    rightLabel = if (locationText.isNotEmpty()) {
                        ellipsize(
                            "$milestoneLabel $locationText",
                            MAX_END_TIME_LABEL_CHARS,
                        )
                    } else {
                        milestoneLabel
                    }
                } else {
                    leftLabel = context.getString(R.string.live_activity_class_location)
                    leftValue = locationText.ifEmpty {
                        context.getString(R.string.live_activity_no_location)
                    }
                    rightLabel = milestoneLabel
                }
                val fixedTextValue = fixedTextClass
                    .getConstructor(CharSequence::class.java)
                    .newInstance(leftValue)
                addMetric.invoke(
                    style,
                    metricConstructor.newInstance(fixedTextValue, leftLabel, 0),
                )
                addMetric.invoke(
                    style,
                    metricConstructor.newInstance(timerValue, rightLabel, METRIC_SEMANTIC_CAUTION),
                )
                metricStyleClass.getMethod("setCriticalMetric", Integer.TYPE).invoke(style, 1)
            } else {
                // vivo OriginOS：保留原来的单指标 + 时间地点合并标签。
                val metricLabel = buildString {
                    if (milestoneLabel.isNotEmpty()) append(milestoneLabel)
                    val loc = ellipsize(location, MAX_LOCATION_CHARS)
                    if (loc.isNotEmpty()) {
                        if (isNotEmpty()) append(" · ")
                        append(loc)
                    }
                    if (isEmpty()) append(context.getString(R.string.live_activity_in_progress))
                }
                val safeMetricLabel = ellipsize(metricLabel, MAX_METRIC_LABEL_CHARS)
                    .ifEmpty { context.getString(R.string.live_activity_in_progress) }
                addMetric.invoke(
                    style,
                    metricConstructor.newInstance(
                        timerValue,
                        safeMetricLabel,
                        METRIC_SEMANTIC_CAUTION,
                    ),
                )
            }
            style as Notification.Style
        } catch (t: Throwable) {
            Log.w(
                TAG,
                "MetricStyle unavailable, falling back to ProgressStyle: " +
                    "${t.javaClass.simpleName}: ${t.message}",
            )
            null
        }
    }

    /** 折叠所有换行与连续空白为单个空格；通知的单行槽位（标题、胶囊、指标标签）禁止换行。 */
    private fun singleLine(text: String?): String =
        text.orEmpty().replace(WHITESPACE_REGEX, " ").trim()

    /** 按 Unicode 码点截断并追加省略号，避免代理对（emoji 等）被截成半个字符。 */
    private fun ellipsize(text: String?, maxCodePoints: Int): String {
        val normalized = singleLine(text)
        if (normalized.isEmpty() || maxCodePoints <= 0) return ""
        if (normalized.codePointCount(0, normalized.length) <= maxCodePoints) {
            return normalized
        }
        val endIndex = normalized.offsetByCodePoints(0, maxCodePoints - 1)
        return "${normalized.substring(0, endIndex).trimEnd()}…"
    }
}

package io.github.the_brotherhood_of_scu.bugaoshan

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.lazy.items
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.glance.currentState
import io.github.the_brotherhood_of_scu.bugaoshan.R
import io.github.the_brotherhood_of_scu.bugaoshan.widget.WidgetAlarmManager
import io.github.the_brotherhood_of_scu.bugaoshan.widget.WidgetUpdater
import io.github.the_brotherhood_of_scu.bugaoshan.widget.loadCoursesForSelectedSchedule
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import java.util.LinkedHashMap
import kotlin.math.roundToInt
import java.text.SimpleDateFormat
import java.util.Locale

// Layout thresholds (units: dp for comparisons using integer dp values)
private const val TOTAL_HORIZONTAL_PADDING_DP = 24 // 12dp each side
// 应用内每次刷新写入的 Glance 状态令牌；变化会触发小组件内容重组并重新读库。
internal val WIDGET_REFRESH_KEY = stringPreferencesKey("widget_refresh_token")
private const val TITLE_ONE_LINE_WIDTH_DP = 180
private const val TITLE_BAR_HEIGHT_DP = 80
private const val VERTICAL_PADDING_DP = 24
private const val CARD_MODE_HEIGHT_THRESHOLD_DP = 100
private const val SHORT_TIME_WIDTH_THRESHOLD_DP = 200

// Visual sizes and spacing (Dp/Sp)
private val WIDGET_CORNER_RADIUS_DP = 16.dp
private val CARD_CORNER_RADIUS_DP = 12.dp
private val CARD_INDICATOR_WIDTH_DP = 4.dp
private val CARD_INDICATOR_HEIGHT_DP = 36.dp
private val CONTENT_PADDING_DP = 12.dp
private val CARD_PADDING_DP = 8.dp
private val CONTENT_SPACER_HEIGHT_DP = 10.dp
private val ITEM_SPACER_HEIGHT_DP = 0.dp
private val ITEM_VERTICAL_PADDING_DP = 2.dp

private val HEADER_FONT_SIZE_SP = 15.sp
private val TITLE_FONT_SIZE_SP = 14.sp
private val META_FONT_SIZE_SP = 13.sp
private val META_SMALL_FONT_SIZE_SP = 11.sp
private val EMPTY_FONT_SIZE_SP = 13.sp

// Cached layout parameters per widget instance
data class CachedLayout(
    val width: Int,
    val height: Int,
    val oneLineTitle: Boolean,
    val cardMode: Int // 2 = two-line (time+section on first line, location on second), 1 = single-line (time+location same line)
)

object WidgetLayoutCache {
    private const val MAX_ENTRIES = 64

    // accessOrder = true for LRU behavior
    private val map: LinkedHashMap<Int, CachedLayout> = object : LinkedHashMap<Int, CachedLayout>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<Int, CachedLayout>?): Boolean {
            return this.size > MAX_ENTRIES
        }
    }

    @Synchronized
    fun getIfSameSize(appWidgetId: Int?, w: Int, h: Int): CachedLayout? {
        if (appWidgetId == null) return null
        val c = map[appWidgetId] ?: return null
        return if (c.width == w && c.height == h) c else null
    }

    @Synchronized
    fun put(appWidgetId: Int?, layout: CachedLayout) {
        if (appWidgetId == null) return
        map[appWidgetId] = layout
    }

    @Synchronized
    fun remove(appWidgetId: Int) {
        map.remove(appWidgetId)
    }

    @Synchronized
    fun clear() {
        map.clear()
    }
}

// Data loaded from SQLite for the widget
data class WidgetCourseData(
    val courses: JSONArray,
    val dateText: String,
    val weekText: String,
    val headerTitle: String,
    val emptyText: String,
    val isTomorrow: Boolean = false,
    // 今天课程最近的下一个开始/结束时刻(毫秒),无则 null
    val nextTransitionMillis: Long? = null,
)

// SQLite data loader
object WidgetDataLoader {
    private const val TAG = "CourseWidget"

    fun load(context: Context): WidgetCourseData? {
        val dbFile = findDatabase(context)
        if (dbFile == null) {
            Log.e(TAG, "Database not found!")
            return null
        }
        var db: SQLiteDatabase? = null
        try {
            db = openDatabaseWithFallback(dbFile.path)
            val currentScheduleId = queryMetadata(db, "currentScheduleId") ?: "default"
            val configJson = queryScheduleConfig(db, currentScheduleId)
            if (configJson == null) {
                Log.e(TAG, "No schedule config found for id=$currentScheduleId")
                return null
            }
            val config = JSONObject(configJson)
            val semesterStartDate = config.optString("semesterStartDate", "")
            val totalWeeks = config.optInt("totalWeeks", 20)
            val timeSlots = config.optJSONArray("timeSlots")
            val semesterEndDate = computeSemesterEndDate(semesterStartDate, totalWeeks)
            val onVacation = semesterEndDate != null && isOnVacation(
                db, currentScheduleId, semesterEndDate,
            )
            val currentWeek = computeCurrentWeek(semesterStartDate, totalWeeks)
            val cal = Calendar.getInstance()
            val dayOfWeek = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            var courses = if (onVacation) {
                JSONArray()
            } else {
                loadCoursesForSelectedSchedule(currentScheduleId) { scheduleId ->
                    queryCourses(db, scheduleId, dayOfWeek, currentWeek)
                }
            }
            val now = Calendar.getInstance()
            val currentHour = now.get(Calendar.HOUR_OF_DAY)
            val currentMinute = now.get(Calendar.MINUTE)
            val currentTimeMinutes = currentHour * 60 + currentMinute
            val hadCoursesToday = courses.length() > 0
            courses = attachTimesAndStatuses(courses, timeSlots, currentTimeMinutes, false)
            var allClassesFinished = hadCoursesToday && courses.length() == 0
            var showingTomorrow = false
            var tomorrowCal: Calendar? = null
            var weekForTomorrow = currentWeek
            if (courses.length() == 0 && !onVacation) {
                try {
                    val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    val rawKey = "widget_show_tomorrow"
                    val flutterKey = "flutter.$rawKey"
                    var showTomorrow = prefs?.getBoolean(flutterKey, false) ?: false
                    if (!showTomorrow) {
                        showTomorrow = prefs?.getBoolean(rawKey, false) ?: false
                    }
                    if (showTomorrow) {
                        tomorrowCal = Calendar.getInstance().apply { add(Calendar.DATE, 1) }
                        val nextDayOfWeek = (tomorrowCal!!.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
                        weekForTomorrow = computeWeekForDate(semesterStartDate, totalWeeks, tomorrowCal!!)
                        val tomorrowCourses =
                            loadCoursesForSelectedSchedule(currentScheduleId) { scheduleId ->
                                queryCourses(db, scheduleId, nextDayOfWeek, weekForTomorrow)
                            }
                        showingTomorrow = true
                        allClassesFinished = false
                        if (tomorrowCourses.length() > 0) {
                            courses = attachTimesAndStatuses(tomorrowCourses, timeSlots, null, true)
                        } else {
                            courses = JSONArray()
                        }
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to read widget setting", e)
                }
            }
            var month = now.get(Calendar.MONTH) + 1
            var day = now.get(Calendar.DAY_OF_MONTH)
            val locale = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.N) {
                context.resources.configuration.locales.get(0)
            } else {
                context.resources.configuration.locale
            }
            val dayFormat = SimpleDateFormat("EEE", locale)
            var dateText = "$month/$day ${dayFormat.format(now.time)}"
            if (showingTomorrow && tomorrowCal != null) {
                month = tomorrowCal.get(Calendar.MONTH) + 1
                day = tomorrowCal.get(Calendar.DAY_OF_MONTH)
                val dayName = dayFormat.format(tomorrowCal.time)
                val tomorrowLabel = context.getString(R.string.tomorrow)
                dateText = "$month/$day $dayName $tomorrowLabel"
            }
            val weekNumber = if (showingTomorrow) weekForTomorrow else currentWeek
            val weekText = if (onVacation) {
                context.getString(R.string.widget_vacation)
            } else {
                context.getString(R.string.widget_week_format, weekNumber)
            }
            // 展示明天课程时今天已无变化点,边界闹钟交由午夜闹钟接力;
            // 放假中同样没有课程边界变化点。
            val nextTransitionMillis = if (!showingTomorrow && !onVacation) {
                computeNextTransitionMillis(courses, timeSlots, currentTimeMinutes)
            } else {
                null
            }
            return WidgetCourseData(
                courses = courses,
                dateText = dateText,
                weekText = weekText,
                headerTitle = context.getString(R.string.widget_header_title),
                emptyText = if (onVacation) {
                    context.getString(R.string.widget_vacation_hint)
                } else if (showingTomorrow) {
                    context.getString(R.string.widget_empty_tomorrow)
                } else if (allClassesFinished) {
                    context.getString(R.string.widget_all_finished)
                } else {
                    context.getString(R.string.widget_empty_today)
                },
                isTomorrow = showingTomorrow,
                nextTransitionMillis = nextTransitionMillis,
            )
        } catch (e: Exception) {
            Log.e(TAG, "WidgetDataLoader.load failed", e)
            return null
        } finally {
            db?.close()
        }
    }

    /**
     * 优先只读打开数据库;若数据库残留热 journal(App 在写事务中崩溃)
     * 导致只读打开失败,则回退到读写模式,让 SQLite 完成回滚恢复,
     * 避免小组件因打开失败而持续显示空数据。
     */
    private fun openDatabaseWithFallback(path: String): SQLiteDatabase {
        return try {
            SQLiteDatabase.openDatabase(path, null, SQLiteDatabase.OPEN_READONLY)
        } catch (e: Exception) {
            Log.w(TAG, "Read-only open failed, retrying read-write", e)
            SQLiteDatabase.openDatabase(path, null, SQLiteDatabase.OPEN_READWRITE)
        }
    }

    private fun findDatabase(context: Context): File? {
        val candidates = listOf(
            File(context.filesDir, "bugaoshan.db"),
            File(context.dataDir, "databases/bugaoshan.db"),
            File(context.dataDir, "files/bugaoshan.db"),
            File("/data/data/${context.packageName}/files/bugaoshan.db"),
            File("/data/data/${context.packageName}/databases/bugaoshan.db"),
        )
        for (f in candidates) {
            if (f.exists()) return f
        }
        return null
    }

    private fun queryMetadata(db: SQLiteDatabase, key: String): String? {
        db.rawQuery("SELECT value FROM metadata WHERE key = ?", arrayOf(key)).use { cursor ->
            return if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }

    private fun queryScheduleConfig(db: SQLiteDatabase, scheduleId: String): String? {
        db.rawQuery(
            "SELECT config_json FROM schedules WHERE id = ?",
            arrayOf(scheduleId),
        ).use { cursor ->
            if (cursor.moveToFirst()) return cursor.getString(0)
        }
        if (scheduleId != "default") {
            db.rawQuery(
                "SELECT config_json FROM schedules WHERE id = 'default'",
                null,
            ).use { cursor ->
                if (cursor.moveToFirst()) return cursor.getString(0)
            }
        }
        db.rawQuery("SELECT config_json FROM schedules LIMIT 1", null).use { cursor ->
            if (cursor.moveToFirst()) return cursor.getString(0)
        }
        return null
    }

    private fun queryCourses(
        db: SQLiteDatabase,
        scheduleId: String,
        dayOfWeek: Int,
        currentWeek: Int,
    ): JSONArray {
        val result = JSONArray()

        val hasCustomWeeksCol = try {
            db.rawQuery("PRAGMA table_info(courses)", null).use { pragma ->
                var found = false
                while (pragma.moveToNext()) {
                    if (pragma.getString(1) == "custom_weeks") {
                        found = true
                        break
                    }
                }
                found
            }
        } catch (_: Exception) { false }

        val sql = if (hasCustomWeeksCol) {
            """SELECT name, teacher, location, start_week, end_week,
                      start_section, end_section, color_value, week_type, custom_weeks
               FROM courses
               WHERE schedule_id = ? AND day_of_week = ?"""
        } else {
            """SELECT name, teacher, location, start_week, end_week,
                      start_section, end_section, color_value, week_type
               FROM courses
               WHERE schedule_id = ? AND day_of_week = ?"""
        }

        db.rawQuery(
            sql,
            arrayOf(scheduleId, dayOfWeek.toString()),
        ).use { cursor ->
            while (cursor.moveToNext()) {
                val name = cursor.getString(0) ?: ""
                val startWeek = cursor.getInt(3)
                val endWeek = cursor.getInt(4)
                val weekType = cursor.getInt(8)
                val customWeeks = if (hasCustomWeeksCol) cursor.getString(9) else null
                if (!isCourseActive(currentWeek, startWeek, endWeek, weekType, customWeeks)) continue
                val obj = JSONObject()
                obj.put("name", name)
                obj.put("teacher", cursor.getString(1) ?: "")
                obj.put("location", cursor.getString(2) ?: "")
                obj.put("startSection", cursor.getInt(5))
                obj.put("endSection", cursor.getInt(6))
                obj.put("colorValue", cursor.getInt(7))
                result.put(obj)
            }
        }
        val sorted = (0 until result.length())
            .map { result.getJSONObject(it) }
            .sortedBy { it.optInt("startSection", 0) }
        return JSONArray().apply { sorted.forEach { put(it) } }
    }

    private fun attachTimesAndStatuses(
        courses: JSONArray,
        timeSlots: JSONArray?,
        currentTimeMinutes: Int?,
        forceUpcoming: Boolean = false,
    ): JSONArray {
        val updated = JSONArray()
        for (i in 0 until courses.length()) {
            val c = courses.getJSONObject(i)
            val ss = c.optInt("startSection", 0)
            val es = c.optInt("endSection", 0)
            c.put("startTime", formatTime(timeSlots, ss))
            c.put("endTime", formatTime(timeSlots, es, isEnd = true))
            if (!forceUpcoming && currentTimeMinutes != null) {
                val endSlot = getSlotEndTime(timeSlots, es)
                if (endSlot != null) {
                    val endMinutes = endSlot.first * 60 + endSlot.second
                    if (currentTimeMinutes >= endMinutes) continue
                }
                val startSlot = getSlotStartTime(timeSlots, ss)
                if (startSlot != null && endSlot != null) {
                    val startMinutes = startSlot.first * 60 + startSlot.second
                    val endMinutes = endSlot.first * 60 + endSlot.second
                    c.put("status", if (currentTimeMinutes in startMinutes until endMinutes) "inProgress" else "upcoming")
                } else {
                    c.put("status", "upcoming")
                }
            } else {
                c.put("status", "upcoming")
            }
            updated.put(c)
        }
        return updated
    }

    /**
     * 计算今天课程最近的下一个状态变化时刻(某节课开始或结束),
     * 返回当天对应的时间戳(毫秒)。今天没有更多变化点时返回 null。
     *
     * 传入的 courses 已经过滤掉已结束的课程,因此每门课的结束时刻
     * 都是有效的变化点;未开始的课程其开始时刻也是变化点。
     */
    private fun computeNextTransitionMillis(
        courses: JSONArray,
        timeSlots: JSONArray?,
        currentTimeMinutes: Int,
    ): Long? {
        var next: Int? = null
        fun consider(minutes: Int?) {
            if (minutes != null && minutes > currentTimeMinutes &&
                (next == null || minutes < next!!)
            ) {
                next = minutes
            }
        }
        for (i in 0 until courses.length()) {
            val c = courses.getJSONObject(i)
            val ss = c.optInt("startSection", 0)
            val es = c.optInt("endSection", 0)
            consider(getSlotStartTime(timeSlots, ss)?.let { it.first * 60 + it.second })
            consider(getSlotEndTime(timeSlots, es)?.let { it.first * 60 + it.second })
        }
        val minutes = next ?: return null
        return Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun isCourseActive(week: Int, startWeek: Int, endWeek: Int, weekType: Int, customWeeks: String? = null): Boolean {
        if (!customWeeks.isNullOrEmpty()) {
            val activeWeeks = customWeeks.split(",").mapNotNull { it.trim().toIntOrNull() }
            if (activeWeeks.isNotEmpty()) {
                return week in activeWeeks
            }
        }
        if (week < startWeek || week > endWeek) return false
        if (weekType == 1 && week % 2 == 0) return false
        if (weekType == 2 && week % 2 == 1) return false
        return true
    }

    /**
     * 教学周块的首日，即第 1 周的周日 = 学期起点所在周的周日。
     *
     * 校历的教学周按「周日~周六」成行，第 1 周是包含学期起点的那一行：起点为周日时
     * 块首日即起点；为周一时是起点前一天（2026-08-31 → 8/30，故 9/20(日) 属第 4 周）。
     * 与 App 侧 `lib/utils/semester_week.dart` 的 `courseWeekAnchor` 逐字对应，
     * 两边不得各自演化。
     */
    private fun weekAnchor(startCal: Calendar): Calendar = Calendar.getInstance().apply {
        timeInMillis = startCal.timeInMillis
        // Calendar 里 SUNDAY=1 … SATURDAY=7，先换算成 ISO/Dart 口径 1=Mon … 7=Sun，
        // 再回退 `weekday % 7` 天（周日回退 0、周一回退 1、周六回退 6）。
        val isoWeekday = (startCal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        add(Calendar.DAY_OF_MONTH, -(isoWeekday % 7))
    }

    /**
     * 目标日相对教学周块首日的周次（1-based），clamp 到 [1, totalWeeks]。
     * 调用方已保证 target 不早于学期起点，而块首日不晚于起点，故 days >= 0。
     */
    private fun weekOf(anchor: Calendar, target: Calendar, totalWeeks: Int): Int {
        val days =
            ((target.timeInMillis - anchor.timeInMillis) / (1000 * 60 * 60 * 24)).toInt()
        val week = days / 7 + 1
        val maxWeek = if (totalWeeks >= 1) totalWeeks else week
        return week.coerceIn(1, maxWeek)
    }

    private fun computeCurrentWeek(semesterStartDate: String, totalWeeks: Int): Int {
        val startCal = parseCalendarDate(semesterStartDate) ?: return 1
        if (totalWeeks <= 0) return 1
        val now = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (now.before(startCal)) return 1
        return weekOf(weekAnchor(startCal), now, totalWeeks)
    }

    private fun computeWeekForDate(semesterStartDate: String, totalWeeks: Int, cal: Calendar): Int {
        val startCal = parseCalendarDate(semesterStartDate) ?: return 1
        if (totalWeeks <= 0) return 1
        val target = Calendar.getInstance().apply {
            timeInMillis = cal.timeInMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (target.before(startCal)) return 1
        return weekOf(weekAnchor(startCal), target, totalWeeks)
    }

    /**
     * 计算学期结束日（最后一周的周六，即放假前一天）。
     *
     * 与周次同一口径：教学周以周日成行，故末周最后一天 = 块首日 + totalWeeks*7 - 1。
     * 周一起点的学期（2026-08-31 起 20 周）→ 2027-01-16(六)，校历寒假自 1/17 起。
     */
    private fun computeSemesterEndDate(semesterStartDate: String, totalWeeks: Int): Calendar? {
        if (semesterStartDate.isEmpty() || totalWeeks <= 0) return null
        val start = parseCalendarDate(semesterStartDate) ?: return null
        return Calendar.getInstance().apply {
            timeInMillis = weekAnchor(start).timeInMillis
            add(Calendar.DAY_OF_MONTH, totalWeeks * 7 - 1)
        }
    }

    /**
     * 安全解析 `yyyy-MM-dd` 日期字符串为当日零点日历。
     * 格式非法(如含非数字)时返回 null,避免抛异常导致整个小组件加载失败。
     */
    private fun parseCalendarDate(dateStr: String): Calendar? {
        val parts = dateStr.split("-")
        if (parts.size != 3) return null
        return try {
            Calendar.getInstance().apply {
                set(parts[0].toInt(), parts[1].toInt() - 1, parts[2].toInt(), 0, 0, 0)
                set(Calendar.MILLISECOND, 0)
            }
        } catch (e: NumberFormatException) {
            Log.w(TAG, "Invalid date string: $dateStr", e)
            null
        }
    }

    /**
     * 判断当前是否处于「学期之间」的假期:当前学期已结束且下学期尚未开始。
     * 与 App 端 CoursePageController._computeShowVacationPage 保持一致。
     */
    private fun isOnVacation(
        db: SQLiteDatabase,
        currentScheduleId: String,
        semesterEndDate: Calendar,
    ): Boolean {
        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        // 学期未结束 → 不放假
        if (!today.after(semesterEndDate)) return false
        // 找下学期(当前学期结束后最早开始的课表)
        val next = findNextSemesterStart(db, currentScheduleId, semesterEndDate)
            ?: return false
        // 今天在下学期开始前 → 放假中
        return today.before(next)
    }

    /** 在全部课表中查找在当前学期结束后最早开始的课表,返回其学期开始日。 */
    private fun findNextSemesterStart(
        db: SQLiteDatabase,
        currentScheduleId: String,
        currentEnd: Calendar,
    ): Calendar? {
        var next: Calendar? = null
        db.rawQuery("SELECT id, config_json FROM schedules", null).use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0)
                if (id == currentScheduleId) continue
                val configJson = cursor.getString(1) ?: continue
                val start = try {
                    JSONObject(configJson).optString("semesterStartDate", "")
                } catch (e: Exception) {
                    Log.w(TAG, "Invalid schedule config for id=$id", e)
                    continue
                }
                val startCal = parseCalendarDate(start) ?: continue
                if (startCal.after(currentEnd) && (next == null || startCal.before(next))) {
                    next = startCal
                }
            }
        }
        return next
    }

    private fun formatTime(timeSlots: JSONArray?, section: Int, isEnd: Boolean = false): String {
        if (timeSlots == null || section < 1 || section > timeSlots.length()) return "--:--"
        val slot = timeSlots.getJSONObject(section - 1)
        val key = if (isEnd) "endTime" else "startTime"
        val time = slot.optJSONObject(key) ?: return "--:--"
        val h = time.optInt("hour", 0).toString().padStart(2, '0')
        val m = time.optInt("minute", 0).toString().padStart(2, '0')
        return "$h:$m"
    }

    private fun getSlotStartTime(timeSlots: JSONArray?, section: Int): Pair<Int, Int>? {
        if (timeSlots == null || section < 1 || section > timeSlots.length()) return null
        val slot = timeSlots.getJSONObject(section - 1)
        val start = slot.optJSONObject("startTime") ?: return null
        return Pair(start.optInt("hour", 0), start.optInt("minute", 0))
    }

    private fun getSlotEndTime(timeSlots: JSONArray?, section: Int): Pair<Int, Int>? {
        if (timeSlots == null || section < 1 || section > timeSlots.length()) return null
        val slot = timeSlots.getJSONObject(section - 1)
        val end = slot.optJSONObject("endTime") ?: return null
        return Pair(end.optInt("hour", 0), end.optInt("minute", 0))
    }
}

// Glance Widget
class CourseGlanceWidget : GlanceAppWidget() {

    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        // Use getLaunchIntentForPackage so Android resolves to the currently
        // enabled activity / activity-alias (fixes widget click after icon switch).
        // If it returns null (PackageManager async propagation delay), fall back
        // to an explicit MainActivity intent — even if MainActivity is temporarily
        // disabled, the explicit PendingIntent will still resolve correctly.
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent.makeMainActivity(ComponentName(context, MainActivity::class.java))
        launchIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP

        // prepare localized format strings from Android resources
        val headerDefault = context.getString(R.string.widget_header_title)

        provideContent {
            // Glance 在同一 session 内收到 update 只会更新 glance state，
            // 不会重新执行 provideGlance。读取 state 后，每次刷新写入的新令牌
            // 会触发重组，并在重组时重新读库，避免停留在 session 首次加载的那一帧。
            val prefs = currentState<Preferences>()
            val refreshToken = prefs[WIDGET_REFRESH_KEY]
            // 只有刷新令牌变化（或进入新 session）时才重新读库并重排边界闹钟；
            // 尺寸、字体等普通重组直接复用上次数据，避免每次都开库。
            val data = remember(refreshToken) {
                WidgetDataLoader.load(context).also { loaded ->
                    // 渲染前用最新数据链式调度课程边界闹钟(无变化点时取消),
                    // 保证上下课时刻小组件立即刷新
                    WidgetAlarmManager.scheduleCourseBoundaryAlarm(
                        context,
                        loaded?.nextTransitionMillis,
                    )
                }
            }
            GlanceTheme {
                val size = LocalSize.current
                val widthDp = size.width.value.roundToInt()
                val heightDp = size.height.value.roundToInt()

                val parsedId = try {
                    GlanceAppWidgetManager(context).getAppWidgetId(id)
                } catch (e: Exception) { null }

                val cached = WidgetLayoutCache.getIfSameSize(parsedId, widthDp, heightDp)

                val layoutParams = if (cached != null) {
                    cached
                } else {
                    val availableWidth = widthDp - TOTAL_HORIZONTAL_PADDING_DP
                    val oneLineTitle = availableWidth >= TITLE_ONE_LINE_WIDTH_DP

                    // Fixed title bar height estimation (avoids dynamic calculation)
                    val titleBarHeight = TITLE_BAR_HEIGHT_DP
                    val verticalPadding = VERTICAL_PADDING_DP
                    val availableForCards = heightDp - titleBarHeight - verticalPadding
                    val cardMode = if (availableForCards > CARD_MODE_HEIGHT_THRESHOLD_DP) 2 else 1

                    val computed = CachedLayout(widthDp, heightDp, oneLineTitle, cardMode)
                    WidgetLayoutCache.put(parsedId, computed)
                    computed
                }

                // pass Android context and resource ids to allow resource-based formatting inside composables
                UnifiedWidget(
                    context,
                    data,
                    launchIntent,
                    layoutParams,
                    headerDefault,
                    R.string.widget_section_single,
                    R.string.widget_section_range,
                    R.string.widget_empty_today,
                )
            }
        }
    }

    @Composable
    private fun UnifiedWidget(
        ctx: Context,
        data: WidgetCourseData?,
        launchIntent: Intent,
        layout: CachedLayout,
        headerDefault: String,
        sectionSingleRes: Int,
        sectionRangeRes: Int,
        emptyRes: Int,
    ) {
        val courses = data?.courses ?: JSONArray()
        val title = if (!data?.headerTitle.isNullOrEmpty()) data!!.headerTitle else headerDefault
        val date = data?.dateText ?: ""
        val week = data?.weekText ?: ""
        // data 为 null 表示数据库缺失或读取失败(如课表未同步),
        // 与「今日无课」的正常空态区分开,给出引导文案
        val emptyText = when {
            data == null -> ctx.getString(R.string.widget_sync_hint)
            data.emptyText.isNotEmpty() -> data.emptyText
            else -> ctx.getString(emptyRes)
        }
        val isTomorrow = data?.isTomorrow ?: false

        val fullDate = if (week.isNotEmpty()) "$date  $week" else date

        Column(
            modifier = GlanceModifier
                .fillMaxSize()
                .cornerRadius(WIDGET_CORNER_RADIUS_DP)
                .background(ColorProvider(R.color.widget_background))
                .clickable(actionStartActivity(launchIntent))
                .padding(CONTENT_PADDING_DP),
        ) {
            if (layout.oneLineTitle) {
                Row(
                    modifier = GlanceModifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = title,
                        style = TextStyle(
                            color = ColorProvider(R.color.widget_header_default),
                            fontWeight = FontWeight.Bold,
                            fontSize = HEADER_FONT_SIZE_SP,
                        ),
                        maxLines = 1,
                        modifier = GlanceModifier.defaultWeight(),
                    )
                    Text(
                        text = fullDate,
                        style = TextStyle(
                            color = ColorProvider(R.color.widget_text_secondary),
                            fontSize = META_SMALL_FONT_SIZE_SP,
                        ),
                        maxLines = 1,
                    )
                }
            } else {
                Text(
                    text = title,
                    style = TextStyle(
                        color = ColorProvider(R.color.widget_header_default),
                        fontWeight = FontWeight.Bold,
                        fontSize = HEADER_FONT_SIZE_SP,
                    ),
                    maxLines = 1,
                )
                Text(
                    text = fullDate,
                    style = TextStyle(
                        color = ColorProvider(R.color.widget_text_secondary),
                        fontSize = META_SMALL_FONT_SIZE_SP,
                    ),
                    maxLines = 1,
                )
            }

            Spacer(modifier = GlanceModifier.height(CONTENT_SPACER_HEIGHT_DP))

            if (courses.length() == 0) {
                Box(
                    modifier = GlanceModifier.fillMaxSize(),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = emptyText,
                        style = TextStyle(
                            color = ColorProvider(R.color.widget_text_secondary),
                            fontSize = EMPTY_FONT_SIZE_SP,
                        ),
                    )
                }
            } else {
                LazyColumn(modifier = GlanceModifier.fillMaxSize()) {
                    items(courses.length()) { index ->
                        val course = courses.getJSONObject(index)
                        Box(modifier = GlanceModifier.padding(vertical = ITEM_VERTICAL_PADDING_DP)) {
                            CourseCard(
                                ctx,
                                course,
                                isTomorrow,
                                layout.cardMode,
                                layout.width,
                                layout.oneLineTitle,
                                sectionSingleRes,
                                sectionRangeRes,
                            )
                        }
                    }
                }
            }
        }
    }

    @Composable
    private fun CourseCard(
        ctx: Context,
        course: JSONObject,
        isTomorrow: Boolean,
        cardMode: Int,
        parentWidthDp: Int,
        oneLineTitle: Boolean,
        sectionSingleRes: Int,
        sectionRangeRes: Int,
    ) {
        val name = course.optString("name", "")
        val startTime = course.optString("startTime", "")
        val endTime = course.optString("endTime", "")
        val location = course.optString("location", "")
        val ss = course.optInt("startSection", 0)
        val es = course.optInt("endSection", 0)
        val section = if (ss > 0) {
            if (ss == es) ctx.getString(sectionSingleRes, ss)
            else ctx.getString(sectionRangeRes, ss, es)
        } else ""

        // 左侧指示条使用课程自定义颜色(Flutter ARGB);明天课程或颜色
        // 无效(缺失/全透明)时回退默认色
        val rawColor = course.optInt("colorValue", 0)
        val indicatorColor = when {
            isTomorrow -> ColorProvider(R.color.widget_tomorrow_accent)
            // rawColor 是课程自定义 ARGB 颜色值（如 0xff9c27b0），需转为 Compose Color。
            // 直接传 Int 会被 Glance 当作 color resource ID，渲染时 Resources 找不到
            // → RemoteViews$ActionException → 系统提示「无法添加微件」。
            (rawColor ushr 24) != 0 -> ColorProvider(Color(rawColor))
            else -> ColorProvider(R.color.widget_header_default)
        }
        val nameColor = if (isTomorrow) R.color.widget_tomorrow_text_primary else R.color.widget_text_primary
        val metaColor = if (isTomorrow) R.color.widget_tomorrow_text_secondary else R.color.widget_text_secondary
        // 进行中的课程:名称加粗、时间用课程色强调
        val inProgress = !isTomorrow && course.optString("status") == "inProgress"
        val metaTextColor = if (inProgress) indicatorColor else ColorProvider(metaColor)

        Row(
            modifier = GlanceModifier
                .fillMaxWidth()
                .cornerRadius(CARD_CORNER_RADIUS_DP)
                .background(ColorProvider(R.color.widget_card_background))
                .padding(CARD_PADDING_DP),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = GlanceModifier
                    .width(CARD_INDICATOR_WIDTH_DP)
                    .height(CARD_INDICATOR_HEIGHT_DP)
                    .cornerRadius(2.dp)
                    .background(indicatorColor),
            ) {}
            Spacer(modifier = GlanceModifier.width(10.dp))

            Column(modifier = GlanceModifier.defaultWeight()) {
                Text(
                    text = name,
                    style = TextStyle(
                        color = ColorProvider(nameColor),
                        fontWeight = if (inProgress) FontWeight.Bold else FontWeight.Medium,
                        fontSize = TITLE_FONT_SIZE_SP,
                    ),
                    maxLines = 1,
                )

                if (cardMode == 2) {
                    // Two-line mode
                    Row(
                        modifier = GlanceModifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        val timeRange = if (endTime.isNotEmpty()) "$startTime - $endTime" else startTime
                        Text(
                            text = timeRange,
                            style = TextStyle(color = metaTextColor, fontSize = META_FONT_SIZE_SP),
                            maxLines = 1,
                            modifier = GlanceModifier.defaultWeight(),
                        )
                        // Section appears only when title is one-line and card mode is two-line
                        if (oneLineTitle && section.isNotEmpty()) {
                            Spacer(modifier = GlanceModifier.defaultWeight())
                            Text(
                                text = section,
                                style = TextStyle(color = ColorProvider(metaColor), fontSize = META_SMALL_FONT_SIZE_SP),
                                maxLines = 1,
                            )
                        }
                    }
                    Text(
                        text = location,
                        style = TextStyle(color = ColorProvider(metaColor), fontSize = META_FONT_SIZE_SP),
                        maxLines = 2,
                    )
                } else {
                    // Single-line mode: decide based on parent width
                    val useShortTime = parentWidthDp < SHORT_TIME_WIDTH_THRESHOLD_DP
                    val timeText = if (useShortTime) startTime else if (endTime.isNotEmpty()) "$startTime - $endTime" else startTime
                    val fontSize = if (useShortTime) META_SMALL_FONT_SIZE_SP else META_FONT_SIZE_SP
                    Text(
                        text = "$timeText  $location",
                        style = TextStyle(color = metaTextColor, fontSize = fontSize),
                        maxLines = 2,
                        modifier = GlanceModifier.fillMaxWidth(),
                    )
                }
            }
        }
    }
}

// Widget Receivers
abstract class BaseCourseWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget = CourseGlanceWidget()

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        for (id in appWidgetIds) WidgetLayoutCache.remove(id)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        WidgetLayoutCache.clear()
    }
}

// LOCALE_CHANGED 只在 Small 上注册,避免三种尺寸各自重复全量更新
class CourseWidgetReceiverSmall : BaseCourseWidgetReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == Intent.ACTION_LOCALE_CHANGED) {
            val appContext = context.applicationContext
            val pendingResult = goAsync()
            CoroutineScope(Dispatchers.Default).launch {
                try {
                    WidgetUpdater.onLocaleChanged(appContext)
                } finally {
                    pendingResult.finish()
                }
            }
        }
    }
}

class CourseWidgetReceiverMedium : BaseCourseWidgetReceiver()

class CourseWidgetReceiverLarge : BaseCourseWidgetReceiver()

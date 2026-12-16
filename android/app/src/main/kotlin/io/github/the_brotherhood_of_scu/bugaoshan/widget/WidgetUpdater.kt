package io.github.the_brotherhood_of_scu.bugaoshan.widget

import android.content.Context
import android.util.Log
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.state.updateAppWidgetState
import io.github.the_brotherhood_of_scu.bugaoshan.CourseGlanceWidget
import io.github.the_brotherhood_of_scu.bugaoshan.WIDGET_REFRESH_KEY
import io.github.the_brotherhood_of_scu.bugaoshan.WidgetLayoutCache
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * 小组件更新的公共入口。
 *
 * 不能只发 ACTION_APPWIDGET_UPDATE：Glance 在同一 session 内收到 update 时
 * 只会更新 state 并重组，不会重跑 provideGlance，直接读库的 provideGlance
 * 会保留旧数据。因此每次刷新先写入一个变化的刷新令牌，让内容重组后重新读库。
 */
object WidgetUpdater {
    private const val TAG = "WidgetUpdater"
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    /** 立即刷新所有课表小组件。 */
    suspend fun updateAllWidgets(context: Context) {
        val appContext = context.applicationContext
        try {
            val manager = GlanceAppWidgetManager(appContext)
            val ids = manager.getGlanceIds(CourseGlanceWidget::class.java)
            if (ids.isEmpty()) return
            val token = System.nanoTime().toString()
            val widget = CourseGlanceWidget()
            for (id in ids) {
                updateAppWidgetState(appContext, id) { prefs ->
                    prefs[WIDGET_REFRESH_KEY] = token
                }
                widget.update(appContext, id)
            }
        } catch (e: Exception) {
            Log.e(TAG, "updateAllWidgets failed", e)
        }
    }

    /** 供非挂起调用方（MethodChannel 回调等）使用的异步入口。 */
    fun updateAllWidgetsAsync(context: Context) {
        scope.launch {
            updateAllWidgets(context)
        }
    }

    /**
     * 语言环境变化后清布局缓存并刷新全部小组件。
     * 只在一个 Receiver 上注册 LOCALE_CHANGED，避免三种尺寸各自重复全量更新。
     */
    suspend fun onLocaleChanged(context: Context) {
        WidgetLayoutCache.clear()
        updateAllWidgets(context)
    }
}

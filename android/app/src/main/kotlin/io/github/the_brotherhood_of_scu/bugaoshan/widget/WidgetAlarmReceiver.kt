package io.github.the_brotherhood_of_scu.bugaoshan.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class WidgetAlarmReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "WidgetAlarmReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Widget alarm fired: ${intent.action}")
        val appContext = context.applicationContext
        val pendingResult = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                WidgetUpdater.updateAllWidgets(appContext)
            } finally {
                pendingResult.finish()
            }
        }
        // Re-register for the next midnight
        WidgetAlarmManager.registerMidnightAlarm(context)
    }
}

package com.ixxj.cabbbage

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * 每天 0 点 / 日期或时区变化 / 开机后触发：
 * - 0 点后读取一次计步传感器，保存当天起点，保证第二天能读到全天步数；
 * - 开机后重新预约下一次 0 点快照。
 */
class StepMidnightReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val appContext = context.applicationContext
        val action = intent?.action
        if (action == Intent.ACTION_BOOT_COMPLETED) {
            StepCounterHelper.scheduleMidnightSnapshot(appContext)
            return
        }
        val pendingResult = goAsync()
        try {
            val helper = StepCounterHelper(appContext)
            helper.snapshotNow { _, _ ->
                StepCounterHelper.scheduleMidnightSnapshot(appContext)
                pendingResult.finish()
            }
        } catch (_: Exception) {
            StepCounterHelper.scheduleMidnightSnapshot(appContext)
            pendingResult.finish()
        }
    }
}
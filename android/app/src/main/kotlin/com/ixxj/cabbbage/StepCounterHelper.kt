package com.ixxj.cabbbage

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 通过手机计步传感器（TYPE_STEP_COUNTER）计算「今天」的步数。
 *
 * TYPE_STEP_COUNTER 返回的是设备开机以来的累计步数，因此需要在本地保存：
 * - 当天起点 base：当天 0 点附近（或昨晚最后一次读取）的传感器原始值；
 * - carry：当天重启前已经累计的步数（开机后传感器会清零）；
 * - 上一次读取的原始值与时间：用于跨天时尽量平滑地衔接起点；
 * - 开机标识：使用系统 BOOT_COUNT（而不是 now - elapsedRealtime，后者每次调用会有毫秒级抖动，
 *   会被误判成「今天重启过」，导致刷新步数一直不增长）。
 *
 * 另外会预约每天 0 点后的快照：到点后台读取一次原始值并保存为当天起点，
 * 这样第二天不用打开 App 也能从 0 点开始准确累计。
 */
class StepCounterHelper(context: Context) {
    private val appContext = context.applicationContext
    private val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val sensorManager =
        appContext.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val stepSensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)

    fun hasSensor(): Boolean = stepSensor != null

    /** 读取今天步数。回调在主线程执行；失败时 steps 为 null 并返回错误码。 */
    fun readTodaySteps(callback: (Long?, String?) -> Unit) {
        scheduleMidnightSnapshot(appContext)
        readRawOnce { raw, error ->
            if (raw == null) {
                callback(null, error)
            } else {
                callback(computeToday(raw), null)
            }
        }
    }

    /** 后台快照：只更新本地状态（每天 0 点 / 日期时区变化 / 开机后调用）。 */
    fun snapshotNow(callback: (Long?, String?) -> Unit) {
        readTodaySteps(callback)
    }

    /**
     * 校准今日步数：把当前显示值设为 [targetSteps]，之后继续在此基础上累加传感器增量。
     * 用于当天已经走了很多步才第一次打开 App、传感器无法回溯当天起点的情况。
     */
    fun calibrateTodaySteps(targetSteps: Long, callback: (Long?, String?) -> Unit) {
        val target = targetSteps.coerceAtLeast(0L)
        readRawOnce { raw, error ->
            if (raw == null) {
                callback(null, error)
            } else {
                val now = System.currentTimeMillis()
                prefs.edit()
                    .putString(KEY_DATE, dayString(now))
                    .putLong(KEY_BOOT, bootMarker(now))
                    .putLong(KEY_BASE, raw)
                    .putLong(KEY_CARRY, target)
                    .putLong(KEY_LAST_RAW, raw)
                    .putLong(KEY_LAST_TS, now)
                    .commit()
                scheduleMidnightSnapshot(appContext)
                callback(target, null)
            }
        }
    }

    private fun readRawOnce(callback: (Long?, String?) -> Unit) {
        val manager = sensorManager
        val sensor = stepSensor
        if (manager == null || sensor == null) {
            callback(null, "NO_SENSOR")
            return
        }
        val mainHandler = Handler(Looper.getMainLooper())
        var finished = false
        lateinit var listener: SensorEventListener

        val timeout = Runnable {
            if (!finished) {
                finished = true
                manager.unregisterListener(listener)
                callback(null, "TIMEOUT")
            }
        }

        listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                if (finished) return
                val values = event?.values
                if (values == null || values.isEmpty()) return
                finished = true
                manager.unregisterListener(this)
                mainHandler.removeCallbacks(timeout)
                callback(values[0].toLong().coerceAtLeast(0L), null)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        mainHandler.postDelayed(timeout, 5000L)
        val registered = manager.registerListener(
            listener,
            sensor,
            SensorManager.SENSOR_DELAY_NORMAL,
            mainHandler
        )
        if (!registered) {
            finished = true
            mainHandler.removeCallbacks(timeout)
            callback(null, "NO_SENSOR")
        }
    }

    /**
     * 开机标识：优先使用系统 BOOT_COUNT（稳定、重启才会变化）；
     * 极少数读不到 BOOT_COUNT 的设备退化为「开机时刻按 10 分钟取整」。
     */
    private fun bootMarker(now: Long): Long {
        val bootCount = try {
            Settings.Global.getInt(
                appContext.contentResolver,
                Settings.Global.BOOT_COUNT,
                -1
            )
        } catch (_: Exception) {
            -1
        }
        if (bootCount > 0) return bootCount.toLong()
        val bootEpoch = now - SystemClock.elapsedRealtime()
        return Math.round(bootEpoch / 600000.0)
    }

    @Synchronized
    private fun computeToday(raw: Long): Long {
        val now = System.currentTimeMillis()
        val today = dayString(now)
        val bootEpoch = now - SystemClock.elapsedRealtime()
        val bootToday = dayString(bootEpoch) == today
        val marker = bootMarker(now)

        val savedDate = prefs.getString(KEY_DATE, "") ?: ""
        val savedBoot = prefs.getLong(KEY_BOOT, -1L)
        val savedBase = prefs.getLong(KEY_BASE, -1L)
        val savedCarry = prefs.getLong(KEY_CARRY, 0L).coerceAtLeast(0L)
        val savedRaw = prefs.getLong(KEY_LAST_RAW, -1L)
        val savedTs = prefs.getLong(KEY_LAST_TS, 0L)
        val sameBoot = savedBoot == marker

        var carry = 0L
        var base: Long
        when {
            // 1) 同一天、同一次开机：沿用当天起点；若传感器原始值回退（异常重置）则以当前值为新起点并保留已计步数
            savedDate == today && savedBase >= 0 && sameBoot -> {
                carry = savedCarry
                base = if (raw >= savedBase) savedBase else raw
            }
            // 2) 同一天、重启过：保留重启前累计，再叠加重启后的原始值
            savedDate == today && savedBase >= 0 && !sameBoot -> {
                val before = if (savedRaw >= savedBase) savedRaw - savedBase else 0L
                carry = (savedCarry + before).coerceAtLeast(0L)
                base = if (bootToday) 0L else raw
            }
            // 3) 跨天且同一次开机：昨晚 20 点后读过就用昨晚最后一次原始值作为今天起点；
            //    若原始值反而变小，按部分机型 0 点自动清零处理，raw 即今天已走步数
            savedDate == previousDayString(now) && savedBase >= 0 && sameBoot && savedRaw >= 0 -> {
                if (raw >= savedRaw) {
                    val hour = hourOf(savedTs)
                    base = if (hour >= 20) savedRaw else raw
                    carry = 0L
                } else {
                    base = 0L
                    carry = 0L
                }
            }
            // 4) 没有基线 / 跨天且重启过 / 跨了多天：
            //    如果手机是今天开机的，raw 就是今天开机以来的步数，直接作为今日步数
            else -> {
                carry = 0L
                base = if (bootToday) 0L else raw
            }
        }

        val steps = (carry + (raw - base).coerceAtLeast(0L)).coerceAtLeast(0L)
        prefs.edit()
            .putString(KEY_DATE, today)
            .putLong(KEY_BOOT, marker)
            .putLong(KEY_BASE, base)
            .putLong(KEY_CARRY, carry)
            .putLong(KEY_LAST_RAW, raw)
            .putLong(KEY_LAST_TS, now)
            .commit()
        return steps
    }

    private fun dayString(ts: Long): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(ts))

    private fun previousDayString(now: Long): String {
        val cal = Calendar.getInstance()
        cal.timeInMillis = now
        cal.add(Calendar.DAY_OF_YEAR, -1)
        return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)
    }

    private fun hourOf(ts: Long): Int =
        Calendar.getInstance().apply { timeInMillis = ts }.get(Calendar.HOUR_OF_DAY)

    companion object {
        const val ACTION_MIDNIGHT_SNAPSHOT = "com.ixxj.cabbbage.action.STEP_MIDNIGHT_SNAPSHOT"
        private const val PREFS_NAME = "cabbbage_steps"
        private const val KEY_DATE = "step_date"
        private const val KEY_BOOT = "step_boot"
        private const val KEY_BASE = "step_base_raw"
        private const val KEY_CARRY = "step_carry"
        private const val KEY_LAST_RAW = "step_last_raw"
        private const val KEY_LAST_TS = "step_last_ts"
        private const val ALARM_REQUEST_CODE = 4102

        /** 预约下一个 0 点后 5 秒的后台快照（允许 Doze 下触发，无需精确闹钟权限）。 */
        fun scheduleMidnightSnapshot(context: Context) {
            try {
                val appContext = context.applicationContext
                val alarmManager =
                    appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                        ?: return
                val triggerAt = Calendar.getInstance().apply {
                    add(Calendar.DAY_OF_YEAR, 1)
                    set(Calendar.HOUR_OF_DAY, 0)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 5)
                    set(Calendar.MILLISECOND, 0)
                }.timeInMillis
                val intent = Intent(appContext, StepMidnightReceiver::class.java).apply {
                    action = ACTION_MIDNIGHT_SNAPSHOT
                }
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        PendingIntent.FLAG_IMMUTABLE
                    } else {
                        0
                    })
                val pendingIntent =
                    PendingIntent.getBroadcast(appContext, ALARM_REQUEST_CODE, intent, flags)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent
                    )
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
                }
            } catch (_: Exception) {
                // 系统限制后台闹钟时忽略，打开 App 时仍会读取并重设基线
            }
        }
    }
}
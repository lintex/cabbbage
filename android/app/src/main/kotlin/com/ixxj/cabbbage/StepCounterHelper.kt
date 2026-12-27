package com.ixxj.cabbbage

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 通过手机计步传感器（TYPE_STEP_COUNTER）计算「今天」的步数。
 *
 * TYPE_STEP_COUNTER 返回的是设备开机以来的累计步数，因此需要在本地保存：
 * - 当天起点 base：当天第一次读取时的传感器原始值（或昨晚最后一次读取值）
 * - carry：当天重启前已经累计的步数（开机后传感器会清零）
 * - 上一次读取的原始值与时间：用于跨天时尽量平滑地衔接起点
 */
class StepCounterHelper(context: Context) {
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val sensorManager =
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val stepSensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)

    fun hasSensor(): Boolean = stepSensor != null

    /**
     * 读取今天步数。回调在主线程执行；失败时 steps 为 null 并返回错误码。
     */
    fun readTodaySteps(callback: (Long?, String?) -> Unit) {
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
                val raw = values[0].toLong().coerceAtLeast(0L)
                val steps = computeToday(raw)
                callback(steps, null)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        mainHandler.postDelayed(timeout, 3000L)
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

    @Synchronized
    private fun computeToday(raw: Long): Long {
        val now = System.currentTimeMillis()
        val today = dayString(now)
        val bootId = now - SystemClock.elapsedRealtime()
        val savedDate = prefs.getString(KEY_DATE, "") ?: ""
        val savedBoot = prefs.getLong(KEY_BOOT, -1L)
        val savedBase = prefs.getLong(KEY_BASE, -1L)
        val savedCarry = prefs.getLong(KEY_CARRY, 0L).coerceAtLeast(0L)
        val savedRaw = prefs.getLong(KEY_LAST_RAW, -1L)
        val savedTs = prefs.getLong(KEY_LAST_TS, 0L)

        var carry = 0L
        var base: Long
        when {
            // 同一天、同一次开机：沿用当天起点
            savedDate == today && savedBoot == bootId && savedBase >= 0 && raw >= savedBase -> {
                carry = savedCarry
                base = savedBase
            }
            // 当天重启过：保留重启前已累计的步数，开机后从 0 重新累加
            savedDate == today && savedBoot != bootId && savedBase >= 0 -> {
                carry = (savedCarry + (savedRaw - savedBase).coerceAtLeast(0L))
                    .coerceAtLeast(0L)
                base = raw
            }
            // 新的一天：如果昨晚最后一次读取在 20 点以后，用那次原始值作为今天起点；
            // 否则以本次首次读取作为起点，避免把前几天的大量步数算进今天。
            savedDate == previousDayString(now) && savedBoot == bootId &&
                savedRaw >= 0 && raw >= savedRaw && savedTs > 0 -> {
                val hour = Calendar.getInstance().apply { timeInMillis = savedTs }
                    .get(Calendar.HOUR_OF_DAY)
                base = if (hour >= 20) savedRaw else raw
                carry = 0L
            }
            else -> {
                base = raw
                carry = 0L
            }
        }

        val steps = (carry + (raw - base).coerceAtLeast(0L)).coerceAtLeast(0L)
        prefs.edit()
            .putString(KEY_DATE, today)
            .putLong(KEY_BOOT, bootId)
            .putLong(KEY_BASE, base)
            .putLong(KEY_CARRY, carry)
            .putLong(KEY_LAST_RAW, raw)
            .putLong(KEY_LAST_TS, now)
            .apply()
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

    companion object {
        private const val PREFS_NAME = "cabbbage_steps"
        private const val KEY_DATE = "step_date"
        private const val KEY_BOOT = "step_boot"
        private const val KEY_BASE = "step_base_raw"
        private const val KEY_CARRY = "step_carry"
        private const val KEY_LAST_RAW = "step_last_raw"
        private const val KEY_LAST_TS = "step_last_ts"
    }
}
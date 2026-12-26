package com.ixxj.cabbbage.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.text.Layout
import android.text.SpannableString
import android.text.Spanned
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.text.style.ForegroundColorSpan
import android.text.style.StrikethroughSpan
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import com.ixxj.cabbbage.MainActivity
import com.ixxj.cabbbage.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

/**
 * 三个桌面小组件的 RemoteViews 渲染器。
 * 视觉按仪表盘对应卡片（MyDashboardTile）还原：
 * 卡片底色 #E9E9E9 / 夜间 #323232、16dp 圆角、15dp 内边距、15sp 加粗标题、
 * 右侧次要说明 12sp，正文 15sp。
 */
object WidgetRenderer {
    private const val RC_MARATHON = 100
    private const val RC_TODO = 101
    private const val RC_TODO_ADD = 102
    private const val RC_NOTE = 103

    private val MARATHON_ROWS = intArrayOf(
        R.id.widget_marathon_row_1,
        R.id.widget_marathon_row_2,
        R.id.widget_marathon_row_3,
    )
    private val MARATHON_NAMES = intArrayOf(
        R.id.widget_marathon_name_1,
        R.id.widget_marathon_name_2,
        R.id.widget_marathon_name_3,
    )
    private val MARATHON_DAYS = intArrayOf(
        R.id.widget_marathon_days_1,
        R.id.widget_marathon_days_2,
        R.id.widget_marathon_days_3,
    )

    private val TODO_ROWS = intArrayOf(
        R.id.widget_todo_row_1,
        R.id.widget_todo_row_2,
        R.id.widget_todo_row_3,
    )
    private val TODO_CHECKS = intArrayOf(
        R.id.widget_todo_check_1,
        R.id.widget_todo_check_2,
        R.id.widget_todo_check_3,
    )
    private val TODO_TEXTS = intArrayOf(
        R.id.widget_todo_text_1,
        R.id.widget_todo_text_2,
        R.id.widget_todo_text_3,
    )

    private val NOTE_ROWS = intArrayOf(
        R.id.widget_note_row_1,
        R.id.widget_note_row_2,
        R.id.widget_note_row_3,
        R.id.widget_note_row_4,
    )
    private val NOTE_TEXTS = intArrayOf(
        R.id.widget_note_text_1,
        R.id.widget_note_text_2,
        R.id.widget_note_text_3,
        R.id.widget_note_text_4,
    )

    /** 随机笔记固定展示的条数（与仪表盘一致）。 */
    private const val NOTE_BASE_COUNT = 3

    /** 空间有富余时最多追加到 4 条（只多补 1 条）。 */
    private const val NOTE_MAX_COUNT = 4

    /** 数据更新 / App 启动时刷新全部三个组件（没有添加到桌面的组件会被跳过）。 */
    fun updateAll(context: Context) {
        updateMarathonWidgets(context)
        updateTodoWidgets(context)
        updateNoteWidgets(context)
    }

    fun updateMarathonWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val ids = mgr.getAppWidgetIds(ComponentName(context, MarathonWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val views = buildMarathonViews(context, WidgetStore.load(context))
        for (id in ids) mgr.updateAppWidget(id, views)
    }

    fun updateTodoWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val ids = mgr.getAppWidgetIds(ComponentName(context, TodoWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val views = buildTodoViews(context, WidgetStore.load(context))
        for (id in ids) mgr.updateAppWidget(id, views)
    }

    fun updateNoteWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val ids = mgr.getAppWidgetIds(ComponentName(context, NoteWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val payload = WidgetStore.load(context)
        // 每个组件实例可以单独缩放，按各自的 options 决定是否追加第 4 条
        for (id in ids) {
            mgr.updateAppWidget(id, buildNoteViews(context, payload, mgr.getAppWidgetOptions(id)))
        }
    }

    /** 单个随机笔记组件尺寸变化（缩放）时只重建这一个组件。 */
    fun updateNoteWidget(context: Context, appWidgetId: Int) {
        val mgr = AppWidgetManager.getInstance(context)
        mgr.updateAppWidget(
            appWidgetId,
            buildNoteViews(context, WidgetStore.load(context), mgr.getAppWidgetOptions(appWidgetId))
        )
    }

    // ------------------------------------------------------------------
    // 马拉松比赛助手
    // ------------------------------------------------------------------
    private fun buildMarathonViews(context: Context, payload: WidgetPayload?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_marathon)
        views.setOnClickPendingIntent(
            R.id.widget_marathon_root,
            routeIntent(context, "/marathon", RC_MARATHON)
        )

        val now = System.currentTimeMillis()
        val dateFormat = SimpleDateFormat("yyyy.MM.dd", Locale.getDefault())
        // 与仪表盘一致：取最近 3 场未开始的赛事；比赛过期后在下次刷新时自动剔除
        val list = payload?.marathons.orEmpty().filter { it.time > now }.take(3)

        MARATHON_ROWS.indices.forEach { i ->
            if (i < list.size) {
                val m = list[i]
                views.setViewVisibility(MARATHON_ROWS[i], View.VISIBLE)
                views.setTextViewText(MARATHON_NAMES[i], m.name)
                views.setTextViewText(MARATHON_DAYS[i], diffDays(m.time, now))
                // 首场为「最近一场」高亮块，附带比赛日期
                if (i == 0) {
                    views.setTextViewText(
                        R.id.widget_marathon_date_1,
                        dateFormat.format(Date(m.time))
                    )
                }
            } else {
                views.setViewVisibility(MARATHON_ROWS[i], View.GONE)
            }
        }

        if (list.isEmpty()) {
            views.setViewVisibility(R.id.widget_marathon_empty, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_marathon_empty,
                context.getString(
                    if (payload == null) R.string.widget_waiting_sync
                    else R.string.widget_marathon_empty
                )
            )
        } else {
            views.setViewVisibility(R.id.widget_marathon_empty, View.GONE)
        }
        return views
    }

    /** 与 Dart 侧 Tools.diffDays 一致：(目标日期 - 现在).inDays + 1，当天开赛显示 1 天。 */
    private fun diffDays(targetMillis: Long, nowMillis: Long): String {
        val diff = targetMillis - nowMillis
        if (diff <= 0L) return "1"
        return (TimeUnit.MILLISECONDS.toDays(diff) + 1).toString()
    }

    // ------------------------------------------------------------------
    // 待办事项
    // ------------------------------------------------------------------
    private fun buildTodoViews(context: Context, payload: WidgetPayload?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_todo)
        views.setOnClickPendingIntent(R.id.widget_todo_root, routeIntent(context, "/todo", RC_TODO))
        views.setOnClickPendingIntent(
            R.id.widget_todo_add,
            routeIntent(context, "/todo?add=1", RC_TODO_ADD)
        )

        val todos = payload?.todos.orEmpty().take(3)
        val doneColor = ContextCompat.getColor(context, R.color.widget_secondary)

        TODO_ROWS.indices.forEach { i ->
            if (i < todos.size) {
                val t = todos[i]
                views.setViewVisibility(TODO_ROWS[i], View.VISIBLE)
                views.setImageViewResource(
                    TODO_CHECKS[i],
                    if (t.done) R.drawable.ic_widget_checkbox_on else R.drawable.ic_widget_checkbox_off
                )
                if (t.done) {
                    // 已完成：与 App 内 MyCheckbox 一致显示删除线 + 次要色
                    val sp = SpannableString(t.text)
                    sp.setSpan(StrikethroughSpan(), 0, sp.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    sp.setSpan(ForegroundColorSpan(doneColor), 0, sp.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    views.setTextViewText(TODO_TEXTS[i], sp)
                } else {
                    views.setTextViewText(TODO_TEXTS[i], t.text)
                }
            } else {
                views.setViewVisibility(TODO_ROWS[i], View.GONE)
            }
        }

        if (todos.isEmpty()) {
            views.setViewVisibility(R.id.widget_todo_empty, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_todo_empty,
                context.getString(
                    if (payload == null) R.string.widget_waiting_sync
                    else R.string.widget_todo_empty
                )
            )
        } else {
            views.setViewVisibility(R.id.widget_todo_empty, View.GONE)
        }
        return views
    }

    // ------------------------------------------------------------------
    // 随机笔记
    // ------------------------------------------------------------------
    private fun buildNoteViews(
        context: Context,
        payload: WidgetPayload?,
        options: Bundle?
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_note)
        views.setOnClickPendingIntent(R.id.widget_note_root, routeIntent(context, "/note", RC_NOTE))

        val all = payload?.notes.orEmpty()
        // 前 3 条固定展示；第 4 条只在小组件高度确实有富余（至少能露出第一行文字）时追加，超出部分由系统裁切
        val showCount = if (all.size > NOTE_BASE_COUNT &&
            hasRoomForFourthNote(context, all, options)
        ) {
            NOTE_MAX_COUNT
        } else {
            minOf(all.size, NOTE_BASE_COUNT)
        }
        NOTE_ROWS.indices.forEach { i ->
            if (i < showCount) {
                views.setViewVisibility(NOTE_ROWS[i], View.VISIBLE)
                views.setTextViewText(NOTE_TEXTS[i], all[i])
            } else {
                views.setViewVisibility(NOTE_ROWS[i], View.GONE)
            }
        }

        if (all.isEmpty()) {
            views.setViewVisibility(R.id.widget_note_empty, View.VISIBLE)
            views.setTextViewText(
                R.id.widget_note_empty,
                context.getString(
                    if (payload == null) R.string.widget_waiting_sync
                    else R.string.widget_note_empty
                )
            )
        } else {
            views.setViewVisibility(R.id.widget_note_empty, View.GONE)
        }
        return views
    }

    /**
     * 判断前 3 条笔记显示完后，小组件剩余高度是否还够追加第 4 条：
     * 至少容得下 9dp 行间距 + 10dp 上内边距 + 第 4 条第一行完整文字；第 4 条第二行和底部内边距允许被裁切。
     * 行高用与 widget_note.xml 相同的 TextView 参数（14sp、行距 1.3、最多 2 行、无字体额外留白）实测。
     */
    private fun hasRoomForFourthNote(
        context: Context,
        notes: List<String>,
        options: Bundle?
    ): Boolean {
        // StaticLayout.Builder 需要 API 23；更老的系统保持原来的 3 条，不冒险
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val sizeDp = readWidgetSizeDp(context, options) ?: return false
        val dm = context.resources.displayMetrics
        val widthPx = (sizeDp.first * dm.density).roundToInt()
        val heightPx = (sizeDp.second * dm.density).roundToInt()
        // 文字可用宽度 = 组件宽 - 根左右内边距 16dp*2 - 行左右内边距 10dp*2 - 圆点 6dp - 圆点右边距 8dp
        val textWidthPx = widthPx - dpToPx(context, 16 * 2 + 10 * 2 + 6 + 8)
        if (textWidthPx <= 0) return false

        // 前 3 条已占用：根上内边距 16dp + 标题行（30dp 图标高）+ 每条 9dp 间距、20dp 上下内边距与文字高度
        var usedPx = dpToPx(context, 16 + 30)
        for (i in 0 until NOTE_BASE_COUNT) {
            val metrics = measureNoteText(context, notes[i], textWidthPx)
            usedPx += dpToPx(context, 9 + 20) + metrics.heightPx
        }
        val fourth = measureNoteText(context, notes[NOTE_BASE_COUNT], textWidthPx)
        val needPx = dpToPx(context, 9 + 10) + fourth.firstLineHeightPx
        return heightPx - usedPx >= needPx
    }

    /**
     * 读取组件当前宽高（dp）。
     * 同一组件在竖屏下更窄更高、横屏下更宽更矮（横屏单元格高度只有竖屏的一半左右），
     * 所以竖屏取「较窄的宽 + 较高的高」、横屏取「较宽的宽 + 较矮的高」；
     * 这样不管启动器把哪组值叫 MIN/MAX，都能落到当前方向的尺寸上。
     */
    private fun readWidgetSizeDp(context: Context, options: Bundle?): Pair<Float, Float>? {
        if (options == null) return null
        val widths = listOf(
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0)
        ).filter { it > 0 }
        val heights = listOf(
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        ).filter { it > 0 }
        if (widths.isEmpty() || heights.isEmpty()) return null
        val portrait = context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
        val w = if (portrait) widths.minOrNull()!! else widths.maxOrNull()!!
        val h = if (portrait) heights.maxOrNull()!! else heights.minOrNull()!!
        return w.toFloat() to h.toFloat()
    }

    private fun dpToPx(context: Context, dp: Int): Int =
        (dp * context.resources.displayMetrics.density).roundToInt()

    private data class NoteTextMetrics(val heightPx: Int, val firstLineHeightPx: Int)

    /** 按 widget_note.xml 中 TextView 的排版参数实测一段笔记文字占多高。 */
    @android.annotation.TargetApi(Build.VERSION_CODES.M)
    private fun measureNoteText(context: Context, text: String, widthPx: Int): NoteTextMetrics {
        val dm = context.resources.displayMetrics
        val paint = TextPaint(android.graphics.Paint.ANTI_ALIAS_FLAG)
        paint.textSize = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, 14f, dm)
        val layout: StaticLayout = StaticLayout.Builder
            .obtain(text, 0, text.length, paint, widthPx)
            .setIncludePad(false)
            .setLineSpacing(0f, 1.3f)
            .setMaxLines(2)
            .setEllipsize(TextUtils.TruncateAt.END)
            .setBreakStrategy(Layout.BREAK_STRATEGY_HIGH_QUALITY)
            .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NORMAL)
            .build()
        if (layout.lineCount <= 0) return NoteTextMetrics(0, 0)
        // 第一行文字本身的高度（不含行间倍率），用来判断第 4 条至少能露出多少
        val firstLineHeight = layout.getLineDescent(0) - layout.getLineAscent(0)
        return NoteTextMetrics(layout.height, firstLineHeight)
    }

    // ------------------------------------------------------------------
    // 点击跳转：打开 MainActivity 并携带目标路由，由 Flutter 侧 WidgetBridge 处理
    // ------------------------------------------------------------------
    private fun routeIntent(context: Context, route: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            putExtra(WidgetStore.EXTRA_ROUTE, route)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
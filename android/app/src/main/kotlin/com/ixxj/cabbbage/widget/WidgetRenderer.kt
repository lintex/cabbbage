package com.ixxj.cabbbage.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.text.SpannableString
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StrikethroughSpan
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import com.ixxj.cabbbage.MainActivity
import com.ixxj.cabbbage.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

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
    )
    private val NOTE_TEXTS = intArrayOf(
        R.id.widget_note_text_1,
        R.id.widget_note_text_2,
        R.id.widget_note_text_3,
    )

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
        val views = buildNoteViews(context, WidgetStore.load(context))
        for (id in ids) mgr.updateAppWidget(id, views)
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
    private fun buildNoteViews(context: Context, payload: WidgetPayload?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_note)
        views.setOnClickPendingIntent(R.id.widget_note_root, routeIntent(context, "/note", RC_NOTE))

        val notes = payload?.notes.orEmpty().take(3)
        NOTE_ROWS.indices.forEach { i ->
            if (i < notes.size) {
                views.setViewVisibility(NOTE_ROWS[i], View.VISIBLE)
                views.setTextViewText(NOTE_TEXTS[i], notes[i])
            } else {
                views.setViewVisibility(NOTE_ROWS[i], View.GONE)
            }
        }

        if (notes.isEmpty()) {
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
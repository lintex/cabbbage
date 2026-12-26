package com.ixxj.cabbbage.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

/**
 * 三个桌面小组件的公共基类：
 * 除了系统定时的 APPWIDGET_UPDATE（updatePeriodMillis = 30 分钟），
 * 跨天 / 改时间 / 改时区 / 换语言时也重绘一次，保证赛事倒计时数字及时变化。
 */
abstract class BaseWidgetProvider : AppWidgetProvider() {
    protected abstract fun render(context: Context)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        render(context)
    }

    override fun onEnabled(context: Context) {
        render(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_LOCALE_CHANGED,
            Intent.ACTION_CONFIGURATION_CHANGED -> render(context)
        }
    }
}

/** 桌面小组件：马拉松比赛助手（与仪表盘第一张卡片一致）。 */
class MarathonWidgetProvider : BaseWidgetProvider() {
    override fun render(context: Context) {
        WidgetRenderer.updateMarathonWidgets(context)
    }
}

/** 桌面小组件：待办事项（与仪表盘待办方块一致，支持右上角「＋」直接新增）。 */
class TodoWidgetProvider : BaseWidgetProvider() {
    override fun render(context: Context) {
        WidgetRenderer.updateTodoWidgets(context)
    }
}

/** 桌面小组件：随机笔记（与仪表盘随机笔记方块一致）。 */
class NoteWidgetProvider : BaseWidgetProvider() {
    override fun render(context: Context) {
        WidgetRenderer.updateNoteWidgets(context)
    }

    /** 用户缩放组件后高度变了，按新的可用高度重新决定是否追加第 4 条笔记。 */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        WidgetRenderer.updateNoteWidget(context, appWidgetId)
    }
}
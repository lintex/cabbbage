package com.ixxj.cabbbage.widget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** 桌面小组件展示用的单场比赛（与 Dart 侧 stillMarathons 对应）。 */
data class WidgetMarathon(val name: String, val time: Long)

/** 单条待办（与 Dart 侧 lastTodos 对应）。 */
data class WidgetTodo(val text: String, val done: Boolean)

/** 由 Flutter 侧推送、保存在原生 SharedPreferences 里的完整快照。 */
data class WidgetPayload(
    val marathons: List<WidgetMarathon>,
    val todos: List<WidgetTodo>,
    val notes: List<String>,
)

/**
 * 小组件数据仓库：
 * Flutter 侧 WidgetBridge 通过 MethodChannel 把仪表盘三项数据的 JSON 快照传过来，
 * 这里落到 SharedPreferences（不依赖 Flutter 进程存活），AppWidgetProvider 渲染时读取。
 */
object WidgetStore {
    const val CHANNEL = "cabbbage/widget"
    const val EXTRA_ROUTE = "cabbbage_widget_route"

    private const val PREFS = "cabbbage_widgets"
    private const val KEY_PAYLOAD = "payload"

    fun savePayload(context: Context, json: String) {
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PAYLOAD, json)
            .apply()
    }

    /** 尚未同步过（或解析失败）时返回 null，组件会提示打开 App 同步。 */
    fun load(context: Context): WidgetPayload? {
        val raw = context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD, null) ?: return null
        return try {
            val root = JSONObject(raw)
            WidgetPayload(
                marathons = parseMarathons(root.optJSONArray("marathons")),
                todos = parseTodos(root.optJSONArray("todos")),
                notes = parseNotes(root.optJSONArray("notes")),
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun parseMarathons(arr: JSONArray?): List<WidgetMarathon> {
        if (arr == null) return emptyList()
        val list = mutableListOf<WidgetMarathon>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val name = o.optString("name", "").trim()
            val time = o.optLong("time", 0L)
            if (name.isNotEmpty() && time > 0L) list.add(WidgetMarathon(name, time))
        }
        return list
    }

    private fun parseTodos(arr: JSONArray?): List<WidgetTodo> {
        if (arr == null) return emptyList()
        val list = mutableListOf<WidgetTodo>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val text = o.optString("text", "").trim()
            if (text.isNotEmpty()) list.add(WidgetTodo(text, o.optBoolean("done", false)))
        }
        return list
    }

    private fun parseNotes(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        val list = mutableListOf<String>()
        for (i in 0 until arr.length()) {
            val text = arr.optString(i, "").trim()
            if (text.isNotEmpty()) list.add(text)
        }
        return list
    }
}
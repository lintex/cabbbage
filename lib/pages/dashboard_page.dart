import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_circle_tool_button.dart';
import 'package:cabbbage/components/my_dashboard_tile.dart';
import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/weather_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final Database db;

  @override
  void initState() {
    super.initState();
    db = Get.isRegistered<Database>()
        ? Get.find<Database>()
        : Get.put(Database());
    db.fetchMarathons();
    db.fetchNotes();
  }

  void _snack(String title, String msg, {bool error = false}) {
    Get.snackbar(title, msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _showAddTodoDialog() async {
    final ctl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加待办'),
        content: MyInputField(
          controller: ctl,
          hint: '要完成什么事情？',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final text = ctl.text.trim();
              if (text.isEmpty) {
                _snack('提示', '待办内容不能为空');
                return;
              }
              db.addNote(text, cabId: 0);
              Navigator.pop(ctx);
              _snack('成功', '待办添加成功！');
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
    ctl.dispose();
  }

  void _pasteQuickNote() {
    FlutterClipboard.paste().then((value) {
      final text = value.trim();
      if (text.isEmpty) {
        _snack('提示', '剪贴板内容为空！');
      } else {
        db.addNote(text);
        _snack('成功', '笔记快捷添加成功！');
      }
    });
  }

  Future<void> _pickImage() async {
    try {
      final pickedImage =
          await ImagePicker().pickImage(source: ImageSource.gallery);
      if (pickedImage != null) {
        final savedPath = await Tools.savePickedImageToAppDir(pickedImage.path);
        await db.addNote(savedPath, cabId: 8);
        _snack('成功', '图片已存入笔记');
      }
    } catch (e) {
      _snack('失败', '图片添加失败：$e');
    }
  }

  String _exerciseSummary(ExerciseRecord? rec) {
    if (rec == null) return '未记录';
    final parts = <String>[];
    if (rec.run > 0) parts.add('跑${rec.run}km');
    if (rec.ride > 0) parts.add('骑${rec.ride}km');
    if (parts.isEmpty) {
      final strength = rec.pushups + rec.situps + rec.squats + rec.curl;
      if (strength > 0) parts.add('力量$strength次');
    }
    return parts.isEmpty ? '已记录' : parts.join(' ');
  }

  Widget _metric(String label, String value, String sub) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: scheme.tertiary)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: scheme.inversePrimary,
          ),
        ),
        if (sub.isNotEmpty)
          Text(sub, style: TextStyle(fontSize: 10, color: scheme.tertiary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final health = Get.find<HealthController>();
    final weather = Get.find<WeatherController>();
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: scheme.surface,
        title: GestureDetector(
          onTap: () => Get.toNamed('/timeline'),
          onLongPress: () => weather.refreshWeather(force: true),
          child: Obx(() => Text(
                Tools.getTitle(icon: weather.icon.value),
                style: const TextStyle(fontSize: 18),
                strutStyle: const StrutStyle(fontWeight: FontWeight.normal),
              )),
        ),
      ),
      drawer: const MyDrawer(),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 赛事倒计时
            Obx(() {
              final list = db.stillMarathons;
              return GestureDetector(
                onTap: () => Get.toNamed('/marathon'),
                child: MyDashboardTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('马拉松比赛助手',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: scheme.inversePrimary)),
                          const Spacer(),
                          Text('查看全部 ›',
                              style: TextStyle(
                                  fontSize: 12, color: scheme.tertiary)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            '暂无即将开始的赛事，点这里添加 →',
                            style:
                                TextStyle(fontSize: 12, color: scheme.tertiary),
                          ),
                        )
                      else
                        ...list.take(3).map((m) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      m.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontFamily: '霞鹜文楷',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (m.time != null) ...[
                                    Text(
                                      Tools.diffDays(m.time!),
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontFamily: 'DigitalNumbers',
                                        fontWeight: FontWeight.bold,
                                        color: scheme.inversePrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Text('天',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: scheme.tertiary)),
                                  ],
                                ],
                              ),
                            )),
                    ],
                  ),
                ),
              );
            }),

            // 健康记录概览
            Obx(() {
              final latestWeight = health.latestWeight;
              final today = Tools.dateStr(0);
              final todayExercise = health.exerciseOf(today);
              final todayDiet = health.dietOf(today);
              final weightText = latestWeight == null
                  ? '未记录'
                  : '${latestWeight.value.toStringAsFixed(2)} 斤';
              final weightSub = latestWeight == null
                  ? ''
                  : Tools.fmtMD(latestWeight.date);
              final dietText = todayDiet == null
                  ? '未记录'
                  : '早${todayDiet.breakfast} 午${todayDiet.lunch} 晚${todayDiet.dinner}';
              return GestureDetector(
                onTap: () => Get.toNamed('/health'),
                child: MyDashboardTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('健康记录',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: scheme.inversePrimary)),
                          const Spacer(),
                          Text('体重 · 锻炼 · 饮食 ›',
                              style: TextStyle(
                                  fontSize: 12, color: scheme.tertiary)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _metric('最新体重', weightText, weightSub),
                          ),
                          Expanded(
                            child: _metric('今日锻炼',
                                _exerciseSummary(todayExercise), ''),
                          ),
                          Expanded(
                            child: _metric('今日饮食', dietText, ''),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

            // 快捷输入（放在待办事项上方）
            MyDashboardTile(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: Center(
                      child: MyCircleToolButton(
                        icon: Icons.image_outlined,
                        onPressed: _pickImage,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: MyCircleToolButton(
                        icon: Icons.check_box_outlined,
                        onPressed: _showAddTodoDialog,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: MyCircleToolButton(
                        icon: Icons.paste_rounded,
                        onPressed: _pasteQuickNote,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: MyCircleToolButton(
                        icon: CupertinoIcons.add,
                        onPressed: () => Get.toNamed('/newNote'),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 待办事项（最近 3 条）
            Obx(() {
              final todos = db.lastTodos;
              return MyDashboardTile(
                child: Stack(
                  children: [
                    if (todos.isEmpty)
                      const SizedBox(
                        height: 50,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text("没有需要完成的待办事项！"),
                        ),
                      )
                    else
                      GestureDetector(
                        onTap: () => Get.toNamed('/todo'),
                        child: Column(
                          children: todos
                              .map((todo) => MyCardContent(note: todo))
                              .toList(),
                        ),
                      ),
                    Align(
                      alignment: Alignment.topRight,
                      child: MyCircleToolButton(
                        icon: CupertinoIcons.plus_app,
                        onPressed: _showAddTodoDialog,
                      ),
                    ),
                    if (todos.length > 1)
                      const Positioned(
                        right: 10,
                        bottom: 0,
                        child: Text(
                          "待办事项",
                          style: TextStyle(fontFamily: '方正大标宋'),
                        ),
                      ),
                  ],
                ),
              );
            }),

            // 随机笔记：单个方块、不滚动，随机展示 3 条，点击进入笔记页
            Obx(() {
              final notes = db.randomNotes;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  await Get.toNamed('/note');
                  // 看完笔记返回后重新随机三条
                  db.fetchRandomNotes();
                },
                child: MyDashboardTile(
                  child: notes.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '还没有笔记，点击记一条 ›',
                            style: TextStyle(
                                fontSize: 12, color: scheme.tertiary),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('随机笔记',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: scheme.inversePrimary)),
                                const Spacer(),
                                Text('查看全部 ›',
                                    style: TextStyle(
                                        fontSize: 12, color: scheme.tertiary)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (int i = 0; i < notes.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        top: 7, right: 8),
                                    child: Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: Colors.lightGreen.shade400,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      notes[i]
                                          .text
                                          .replaceAll(RegExp(r'\s+'), ' ')
                                          .trim(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.35,
                                        fontFamily: '霞鹜文楷',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                ),
              );
            }),

            // 随机语录：作为滚动内容的最后一项，随页面一起滚走
            const MyQuoteFooter(),
          ],
        ),
      ),
    );
  }
}

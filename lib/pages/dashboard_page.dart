import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_dashboard_tile.dart';
import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/weather_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/services/widget_bridge.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

// 仪表盘四个模块的主题色（与桌面小组件的强调色保持一致）
const Color _accentRace = Color(0xFFE07A3F); // 马拉松：暖橙
const Color _accentHealth = Color(0xFF3CB371); // 健康：绿
const Color _accentTodo = Color(0xFF4A90E2); // 待办：蓝
const Color _accentNote = Color(0xFF8E7CF0); // 笔记：紫
const Color _accentQuick = Color(0xFFF0A93B); // 快捷记录：琥珀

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
    // 首帧后处理桌面小组件点击带来的跳转路由（冷启动 / 从欢迎页进入）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetBridge.onDashboardReady();
    });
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

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Color get _ink => Theme.of(context).colorScheme.inversePrimary;

  // ---------------------------------------------------------------- 通用小件

  /// 卡片标题行：圆角图标 + 标题 + 右侧动作
  Widget _tileHeader({
    required String title,
    required IconData icon,
    required Color accent,
    String? action,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: accent.withOpacity(_isDark ? 0.20 : 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: accent),
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: _ink,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          trailing
        else if (action != null)
          Text(action,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.tertiary)),
      ],
    );
  }

  /// 圆形小图标按钮（新增待办等）
  Widget _roundIconButton({
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
    double size = 30,
  }) {
    return Material(
      color: accent.withOpacity(_isDark ? 0.22 : 0.13),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.55, color: accent),
        ),
      ),
    );
  }

  Widget _emptyHint(String text, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 15, color: Theme.of(context).colorScheme.tertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  fontSize: 12.5, color: Theme.of(context).colorScheme.tertiary),
            ),
          ),
        ],
      ),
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
            const SizedBox(height: 4),

            // ① 赛事倒计时
            Obx(() {
              final list = db.stillMarathons;
              return GestureDetector(
                onTap: () => Get.toNamed('/marathon'),
                child: MyDashboardTile(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _tileHeader(
                        title: '马拉松比赛助手',
                        icon: Icons.emoji_events_outlined,
                        accent: _accentRace,
                        action: '全部 ›',
                      ),
                      if (list.isEmpty)
                        _emptyHint('暂无即将开始的赛事，点这里添加 →',
                            Icons.event_available_outlined)
                      else
                        ...List.generate(list.length, (i) {
                          final m = list[i];
                          final days =
                              m.time == null ? '' : Tools.diffDays(m.time!);
                          // 最近一场：高亮卡片
                          if (i == 0) {
                            return Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
                              decoration: BoxDecoration(
                                color: _accentRace.withOpacity(
                                    _isDark ? 0.18 : 0.10),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '最近一场',
                                          style: TextStyle(
                                            fontSize: 10,
                                            height: 1.2,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.6,
                                            color: _accentRace,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          m.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            height: 1.2,
                                            color: _ink,
                                          ),
                                        ),
                                        if (m.time != null) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            '${m.time!.year}.${Tools.pad2(m.time!.month)}.${Tools.pad2(m.time!.day)}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: scheme.tertiary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (m.time != null)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          days,
                                          style: const TextStyle(
                                            fontSize: 30,
                                            height: 1.0,
                                            fontWeight: FontWeight.w800,
                                            color: _accentRace,
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        const Text(
                                          '天',
                                          style: TextStyle(
                                            fontSize: 11,
                                            height: 1.4,
                                            color: _accentRace,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            );
                          }
                          // 后续赛事：紧凑行
                          return Column(
                            children: [
                              const SizedBox(height: 2),
                              Divider(
                                height: 1,
                                thickness: 0.6,
                                color: _isDark
                                    ? Colors.white.withOpacity(0.07)
                                    : const Color(0xFFF0F1F3),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: _accentRace.withOpacity(0.55),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        m.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 14, color: _ink),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (m.time != null) ...[
                                      Text(
                                        days,
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: _ink,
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
                              ),
                            ],
                          );
                        }),
                    ],
                  ),
                ),
              );
            }),

            // ② 健康记录概览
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
                      _tileHeader(
                        title: '健康记录',
                        icon: Icons.favorite_border,
                        accent: _accentHealth,
                        action: '体重 · 锻炼 · 饮食 ›',
                      ),
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _statBlock(
                                label: '最新体重',
                                value: weightText,
                                sub: weightSub,
                                accent: _accentHealth,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statBlock(
                                label: '今日锻炼',
                                value: _exerciseSummary(todayExercise),
                                sub: '',
                                accent: _accentTodo,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _statBlock(
                                label: '今日饮食',
                                value: dietText,
                                sub: '',
                                accent: _accentRace,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),

            // ③ 快捷记录
            MyDashboardTile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tileHeader(
                    title: '快捷记录',
                    icon: Icons.bolt_outlined,
                    accent: _accentQuick,
                    action: '一步落笔 ›',
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _quickAction(
                        icon: Icons.image_outlined,
                        label: '存图片',
                        accent: const Color(0xFFE86A8A),
                        onTap: _pickImage,
                      ),
                      _quickAction(
                        icon: Icons.check_box_outlined,
                        label: '加待办',
                        accent: _accentTodo,
                        onTap: _showAddTodoDialog,
                      ),
                      _quickAction(
                        icon: Icons.paste_rounded,
                        label: '粘贴',
                        accent: _accentNote,
                        onTap: _pasteQuickNote,
                      ),
                      _quickAction(
                        icon: CupertinoIcons.add,
                        label: '新建',
                        accent: _accentHealth,
                        onTap: () => Get.toNamed('/newNote'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ④ 待办事项（最近 3 条）
            Obx(() {
              final todos = db.lastTodos;
              return MyDashboardTile(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _tileHeader(
                      title: '待办事项',
                      icon: Icons.checklist_rounded,
                      accent: _accentTodo,
                      trailing: Row(
                        children: [
                          if (todos.isNotEmpty) ...[
                            Text(
                              '${todos.length}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _accentTodo,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _roundIconButton(
                            icon: CupertinoIcons.plus_app,
                            accent: _accentTodo,
                            onTap: _showAddTodoDialog,
                          ),
                        ],
                      ),
                    ),
                    if (todos.isEmpty)
                      _emptyHint('没有需要完成的待办事项！',
                          Icons.task_alt_rounded)
                    else
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Get.toNamed('/todo'),
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            children: todos
                                .map((todo) => MyCardContent(note: todo))
                                .toList(),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),

            // ⑤ 随机笔记：单个方块、不滚动，随机展示 3 条，点击进入笔记页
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _tileHeader(
                        title: '随机笔记',
                        icon: Icons.auto_stories_outlined,
                        accent: _accentNote,
                        action: '全部 ›',
                      ),
                      if (notes.isEmpty)
                        _emptyHint('还没有笔记，点击记一条 ›',
                            Icons.edit_note_outlined)
                      else
                        ...List.generate(notes.length, (i) {
                          final text = notes[i]
                              .text
                              .replaceAll(RegExp(r'\s+'), ' ')
                              .trim();
                          return Container(
                            margin: const EdgeInsets.only(top: 9),
                            padding:
                                const EdgeInsets.fromLTRB(10, 9, 10, 9),
                            decoration: BoxDecoration(
                              color: _isDark
                                  ? Colors.white.withOpacity(0.05)
                                  : const Color(0xFFF7F8FA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: _accentNote.withOpacity(0.7),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    text,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.45,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 12),

            // 随机语录：作为滚动内容的最后一项，随页面一起滚走
            const MyQuoteFooter(),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// 健康记录里的数据块
  Widget _statBlock({
    required String label,
    required String value,
    required String sub,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: accent.withOpacity(_isDark ? 0.16 : 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.2,
              color: Theme.of(context).colorScheme.tertiary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          if (sub.isNotEmpty)
            Text(
              sub,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.tertiary,
              ),
            ),
        ],
      ),
    );
  }

  /// 快捷记录按钮
  Widget _quickAction({
    required IconData icon,
    required String label,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withOpacity(_isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, size: 22, color: accent),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.tertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

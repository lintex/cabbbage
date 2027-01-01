import 'dart:async';

import 'package:cabbbage/components/app_search_field.dart';
import 'package:cabbbage/components/app_search_result_tile.dart';
import 'package:cabbbage/components/my_card_content.dart';
import 'package:cabbbage/components/my_dashboard_tile.dart';
import 'package:cabbbage/components/my_markdown_text.dart';
import 'package:cabbbage/components/my_drawer.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/diary_editor_dialog.dart';
import 'package:cabbbage/components/todo_editor_dialog.dart';
import 'package:cabbbage/controllers/health_controller.dart';
import 'package:cabbbage/controllers/weather_controller.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/models/health_models.dart';
import 'package:cabbbage/services/app_search_service.dart';
import 'package:cabbbage/services/widget_bridge.dart';
import 'package:cabbbage/tools/diary_input_parser.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:clipboard/clipboard.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';

// 仪表盘模块的主题色：统一取色调色板（见 theme/app_colors.dart）
const AppAccent _accentRace = kAccentOrange; // 马拉松：橙
const AppAccent _accentHealth = kAccentGreen; // 健康：绿
const AppAccent _accentTodo = kAccentBlue; // 待办：蓝
const AppAccent _accentNote = kAccentPurple; // 笔记：紫
const AppAccent _accentQuick = kAccentAmber; // 快捷记录：琥珀

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, this.embedded = false, this.onMenu});

  /// 是否嵌在主页容器内：嵌入时不挂自己的抽屉，菜单键交给容器
  final bool embedded;

  /// 嵌入时的菜单键回调（打开容器抽屉）
  final VoidCallback? onMenu;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final Database db;

  // 全局搜索状态
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _searchDebounce;
  String _query = '';
  bool _searching = false;
  List<AppSearchResult> _searchResults = const [];
  int _searchSeq = 0;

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

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    final query = value.trim();
    _searchDebounce?.cancel();
    _searchSeq++;
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _searching = false;
        _searchResults = const [];
      });
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
      _searchResults = const [];
    });
    _searchDebounce = Timer(const Duration(milliseconds: 180), _runSearch);
  }

  Future<void> _runSearch() async {
    final query = _query;
    if (query.isEmpty) return;
    final seq = ++_searchSeq;
    List<AppSearchResult> results;
    try {
      results = await searchAllData(query);
    } catch (e) {
      debugPrint('[搜索] 全局搜索失败：$e');
      results = const [];
    }
    if (!mounted || seq != _searchSeq || _query != query) return;
    setState(() {
      _searchResults = results;
      _searching = false;
    });
  }

  void _openSearchResult(AppSearchResult result) {
    _searchFocus.unfocus();
    Get.toNamed(result.route, arguments: result.arguments);
  }

  void _snack(String title, String msg) {
    Get.snackbar(title, msg,
        duration: const Duration(seconds: 1),
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _showAddTodoDialog() async {
    final text = await showTodoEditorDialog(context);
    if (text == null) return;
    db.addNote(text, cabId: 0);
    _snack('成功', '待办添加成功！');
  }

  /// 快捷记录「新建」：弹出新建日记弹窗，保存为日记（cabId = 10）
  Future<void> _showAddDiaryDialog() async {
    final result = await showDiaryEditorDialog(context);
    if (result == null) return;
    final drafts = parseDiaryDrafts(result.text, result.time);
    if (drafts.isEmpty) return;
    for (final draft in drafts) {
      await db.addNote(draft.text, cabId: 10, createdTime: draft.time);
    }
    _snack(
      '成功',
      drafts.length > 1 ? '已添加 ${drafts.length} 条日记' : '日记添加成功！',
    );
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
        await db.addNote('', images: [savedPath]);
        _snack('成功', '图片已作为笔记附件保存');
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

  Color get _ink => Theme.of(context).colorScheme.inversePrimary;

  // ---------------------------------------------------------------- 通用小件

  /// 卡片标题行：圆角图标 + 标题 + 右侧动作
  /// [onTitleTap] 不为空时，左侧「图标 + 标题」整块可点击跳转对应页面。
  Widget _tileHeader({
    required String title,
    required IconData icon,
    required AppAccent accent,
    String? action,
    Widget? trailing,
    VoidCallback? onTitleTap,
  }) {
    final leading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: accent.ink(context)),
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
      ],
    );
    return Row(
      children: [
        if (onTitleTap != null)
          Semantics(
            button: true,
            label: title,
            excludeSemantics: true,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTitleTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: leading,
                ),
              ),
            ),
          )
        else
          leading,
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
    required AppAccent accent,
    required VoidCallback onTap,
    String? semanticLabel,
    double size = 40,
  }) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: accent.tint(context, lightAlpha: 0.13, darkAlpha: 0.22),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.52, color: accent.ink(context)),
          ),
        ),
      ),
    );
  }

  /// 卡片标题右侧可点击的「全部 ›」动作（44dp 触控区 + 按压反馈）
  Widget _actionLink(String label, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyHint(String text, IconData icon, {VoidCallback? onTap}) {
    final content = Padding(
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
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: text,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: content,
          ),
        ),
      ),
    );
  }

  /// 打开笔记列表页，返回后刷新随机笔记
  Future<void> _openNoteList() async {
    await Get.toNamed('/note');
    db.fetchRandomNotes();
  }

  /// ⑤ 随机笔记：固定展示 3 条，点击标题或「全部 ›」进入笔记页，点击任意一条进入对应的笔记详情页
  Widget _buildRandomNotesTile() {
    // randomNotes 里存了 4 条候选（第 4 条留给桌面小组件按剩余空间备用），仪表盘固定展示前 3 条
    final allNotes = db.randomNotes;
    final notes = allNotes.take(3).toList();
    return MyDashboardTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tileHeader(
            title: '随机笔记',
            icon: Icons.auto_stories_outlined,
            accent: _accentNote,
            onTitleTap: _openNoteList,
            trailing: _actionLink('全部 ›', _openNoteList),
          ),
          if (notes.isEmpty)
            _emptyHint('还没有笔记，点击记一条 ›', Icons.sticky_note_2_outlined,
                onTap: () => Get.toNamed('/newNote'))
          else
            ...List.generate(notes.length, (i) {
              final note = notes[i];
              // 去掉 Markdown 标记（## / ** / 反引号等），压成单行预览
              final text = notePreviewText(note.text);
              return Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Material(
                  color: appInset(context),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () async {
                      await Get.toNamed('/noteDetail', arguments: note.id);
                      // 看完笔记返回后重新随机候选（4 条）
                      db.fetchRandomNotes();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color:
                                      _accentNote.base.withValues(alpha: 0.7),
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
                            const SizedBox(width: 4),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  /// 全局搜索结果：按数据类型分组，关键词高亮，点击跳转到对应数据页面
  Widget _buildSearchResults(BuildContext context) {
    if (_searching && _searchResults.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 90, 16, 24),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: kAccentPurple.ink(context),
            ),
          ),
        ),
      );
    }
    if (_searchResults.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 70, 16, 24),
        child: _buildSearchEmpty(context),
      );
    }

    final grouped = <AppSearchKind, List<AppSearchResult>>{};
    for (final r in _searchResults) {
      grouped.putIfAbsent(r.kind, () => []).add(r);
    }
    final children = <Widget>[];
    grouped.forEach((kind, list) {
      children.add(_searchGroupHeader(context, kind, list.length));
      for (final r in list) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppSearchResultTile(
            result: r,
            query: _query,
            onTap: () => _openSearchResult(r),
          ),
        ));
      }
    });
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      child: Column(children: children),
    );
  }

  Widget _searchGroupHeader(
      BuildContext context, AppSearchKind kind, int count) {
    final accent = kind.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Row(
        children: [
          Icon(kind.icon, size: 15, color: accent.ink(context)),
          const SizedBox(width: 6),
          Text(
            kind.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: accent.ink(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchEmpty(BuildContext context) {
    final sub = Theme.of(context).colorScheme.tertiary;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: kAccentPurple.tint(context, lightAlpha: 0.10, darkAlpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.search_off_rounded,
                size: 34, color: kAccentPurple.ink(context)),
          ),
          const SizedBox(height: 12),
          Text(
            '没有找到相关内容',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
          const SizedBox(height: 4),
          Text('换个关键词试试', style: TextStyle(fontSize: 12.5, color: sub)),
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
      appBar: GlassBar(
        centerTitle: true,
        backgroundColor: scheme.surface,
        // GlassAppBar 不会像 AppBar 那样因 Scaffold 带 drawer 自动加菜单键，这里手动补上
        leading: Builder(
          builder: (ctx) => GlassMenuButton(
            onPressed: widget.embedded
                ? widget.onMenu
                : () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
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
      drawer: widget.embedded ? null : const MyDrawer(),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: AppSearchField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                onChanged: _onSearchChanged,
                accent: _accentNote,
                semanticLabel: '搜索全部数据',
              ),
            ),
            if (_query.isEmpty) ...[
              const SizedBox(height: 2),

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
                                color: _accentRace.tint(context,
                                    lightAlpha: 0.10, darkAlpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '最近一场',
                                          style: TextStyle(
                                            fontSize: 10,
                                            height: 1.2,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.6,
                                            color: _accentRace.ink(context),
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
                                          style: TextStyle(
                                            fontSize: 30,
                                            height: 1.0,
                                            fontWeight: FontWeight.w800,
                                            color: _accentRace.ink(context),
                                          ),
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          '天',
                                          style: TextStyle(
                                            fontSize: 11,
                                            height: 1.4,
                                            color: _accentRace.ink(context),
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
                              // 第一行紧跟「最近一场」高亮卡片，不再画分割线
                              if (i > 1)
                                Divider(
                                  height: 1,
                                  thickness: 0.6,
                                  color: appLine(context),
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
                                        color: _accentRace.base
                                            .withValues(alpha: 0.55),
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
                        accent: kAccentPink,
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
                        onTap: _showAddDiaryDialog,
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
                      onTitleTap: () => Get.toNamed('/todo'),
                      trailing: Row(
                        children: [
                          if (todos.isNotEmpty) ...[
                            Text(
                              '${todos.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _accentTodo.ink(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          _roundIconButton(
                            icon: CupertinoIcons.plus_app,
                            accent: _accentTodo,
                            semanticLabel: '新增待办',
                            onTap: _showAddTodoDialog,
                          ),
                        ],
                      ),
                    ),
                    if (todos.isEmpty)
                      _emptyHint('没有需要完成的待办事项！', Icons.task_alt_rounded,
                          onTap: () => Get.toNamed('/todo'))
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

            // ⑤ 随机笔记：点击任意一条进入对应的笔记详情页
            Obx(() => _buildRandomNotesTile()),

            const SizedBox(height: 12),

            // 随机语录：作为滚动内容的最后一项，随页面一起滚走
            const MyQuoteFooter(),

            const SizedBox(height: 20),
            ] else
              _buildSearchResults(context),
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
    required AppAccent accent,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: accent.tint(context, lightAlpha: 0.07, darkAlpha: 0.16),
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
    required AppAccent accent,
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
                  color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.20),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, size: 22, color: accent.ink(context)),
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

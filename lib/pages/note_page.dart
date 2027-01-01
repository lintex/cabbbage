import 'dart:async';

import 'package:cabbbage/components/app_search_field.dart';
import 'package:cabbbage/components/empty_listview.dart';

import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_auto_load_more.dart';
import 'package:cabbbage/components/my_card.dart';
import 'package:cabbbage/components/my_float_action_button.dart';
import 'package:cabbbage/components/my_quote_footer.dart';

import 'package:cabbbage/models/note.dart';
import 'package:cabbbage/services/app_search_service.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cabbbage/models/database.dart';

// 笔记页面（顶部搜索框可搜索全部笔记）

class NotePage extends StatefulWidget {
  const NotePage({super.key});

  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  late final Database _db;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;
  String _query = '';
  bool _searching = false;
  List<Note> _results = const [];
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _db = Get.isRegistered<Database>()
        ? Get.find<Database>()
        : Get.put(Database());
    _db.addListener(_onDbChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _db.removeListener(_onDbChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    final query = value.trim();
    _debounce?.cancel();
    _seq++;
    if (query.isEmpty) {
      setState(() {
        _query = '';
        _searching = false;
        _results = const [];
      });
      return;
    }
    setState(() {
      _query = query;
      _searching = true;
      _results = const [];
    });
    _debounce = Timer(const Duration(milliseconds: 160), _runSearch);
  }

  Future<void> _runSearch() async {
    final query = _query;
    if (query.isEmpty) return;
    final seq = ++_seq;
    List<Note> results;
    try {
      results = await searchAllNotes(query);
    } catch (e) {
      debugPrint('[笔记] 搜索失败：$e');
      results = const [];
    }
    if (!mounted || seq != _seq || _query != query) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  /// 数据库变更（编辑 / 删除 / 新增 / 转换类型）后刷新搜索结果
  void _onDbChanged() {
    if (_query.isEmpty) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 60), () {
      if (!mounted || _query.isEmpty) return;
      _runSearch();
    });
  }

  List<Widget> _buildSearchRows(BuildContext context) {
    if (_searching && _results.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 120, bottom: 24),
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
        ),
      ];
    }
    if (_results.isEmpty) {
      final sub = appSub(context);
      return [
        Padding(
          padding: const EdgeInsets.only(top: 80, bottom: 24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: kAccentPurple.tint(context,
                        lightAlpha: 0.10, darkAlpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.search_off_rounded,
                      size: 34, color: kAccentPurple.ink(context)),
                ),
                const SizedBox(height: 12),
                Text(
                  '没有找到相关笔记',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: appInk(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text('换个关键词试试', style: TextStyle(fontSize: 12.5, color: sub)),
              ],
            ),
          ),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 2),
        child: Text(
          '找到 ${_results.length} 条笔记',
          style: TextStyle(fontSize: 12, color: appSub(context)),
        ),
      ),
      for (final note in _results)
        MyCard(
          note: note,
          highlightQuery: _query,
          highlightColor: kAccentPurple.ink(context),
        ),
    ];
  }

  Widget _searchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: AppSearchField(
        controller: _searchCtrl,
        focusNode: _searchFocus,
        onChanged: _onSearchChanged,
        accent: kAccentPurple,
        semanticLabel: '搜索笔记',
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return GetBuilder<Database>(
      builder: (db) {
        // 搜索框作为滚动内容第一项，和下方列表一起滚动（与仪表盘一致）
        final rows = <Widget>[_searchField(), const SizedBox(height: 4)];
        var hasMore = false;
        VoidCallback? onLoadMore;
        if (_query.isNotEmpty) {
          rows.addAll(_buildSearchRows(context));
        } else {
          final notes = db.currentNotes;
          if (notes.isEmpty) {
            rows.add(SizedBox(
              height: 340,
              child: EmptyListView(
                items: const [],
                onPressed: () => Get.toNamed('/newNote'),
                child: const SizedBox.shrink(),
              ),
            ));
          } else {
            for (final note in notes) {
              rows.add(MyCard(note: note));
            }
            // 随机语录：列表最后一项，随页面一起滚动
            rows.add(const MyQuoteFooter());
            hasMore = db.hasMoreNotes;
            onLoadMore = db.loadMoreNotes;
          }
        }
        final list = ListView.builder(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          // 底部留白：避免最后一条笔记 / 语录被右下角悬浮按钮遮挡
          padding: const EdgeInsets.only(bottom: 92),
          itemCount: rows.length,
          itemBuilder: (context, index) => rows[index],
        );
        // 搜索前后始终保留同一套外层结构：开始搜索时只更新列表内容，
        // 不替换 MyAutoLoadMore / ListView 层级，避免搜索框被卸载重建而打断拼音输入法。
        return MyAutoLoadMore(
          hasMore: hasMore,
          onLoadMore: onLoadMore ?? () {},
          child: list,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ? 此处不能使用Obx包裹ListView，必须使用GetBuilder
      appBar: const MyAppBar(title: "笔记"),
      body: _buildBody(context),
      floatingActionButton:
          MyFloatActionButton(onPressed: () => Get.toNamed('/newNote')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
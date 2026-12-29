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

  Widget _buildSearchResults(BuildContext context) {
    if (_searching && _results.isEmpty) {
      return Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: kAccentPurple.ink(context),
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      final sub = appSub(context);
      return Center(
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
      );
    }
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // 底部留白：避免最后一条笔记被右下角悬浮按钮遮挡
      padding: const EdgeInsets.only(bottom: 92),
      itemCount: _results.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 2),
            child: Text(
              '找到 ${_results.length} 条笔记',
              style: TextStyle(fontSize: 12, color: appSub(context)),
            ),
          );
        }
        return MyCard(note: _results[index - 1]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ? 此处不能使用Obx包裹ListView，必须使用GetBuilder
      appBar: const MyAppBar(title: "笔记"),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: AppSearchField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: _onSearchChanged,
              accent: kAccentPurple,
              semanticLabel: '搜索笔记',
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? GetBuilder<Database>(
                    builder: (db) => EmptyListView(
                      items: db.currentNotes,
                      onPressed: () => Get.toNamed('/newNote'),
                      // 滚动到列表底部自动加载下一页笔记
                      child: MyAutoLoadMore(
                        hasMore: db.hasMoreNotes,
                        onLoadMore: db.loadMoreNotes,
                        child: ListView.builder(
                          // 底部留白：避免最后一条笔记 / 语录被右下角悬浮按钮遮挡
                          padding: const EdgeInsets.only(bottom: 92),
                          itemCount: db.currentNotes.length + 1,
                          itemBuilder: (BuildContext context, int index) {
                            // 最后一项：随机语录，随列表一起滚动
                            if (index == db.currentNotes.length) {
                              return const MyQuoteFooter();
                            }
                            final currentNote = db.currentNotes[index];
                            return MyCard(note: currentNote);
                          },
                        ),
                      ),
                    ),
                  )
                : _buildSearchResults(context),
          ),
        ],
      ),
      floatingActionButton:
          MyFloatActionButton(onPressed: () => Get.toNamed('/newNote')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }
}
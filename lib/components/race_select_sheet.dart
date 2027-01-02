import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 底部弹窗里的单选列表（省份 / 城市）：
/// 支持搜索；城市还允许直接输入候选项之外的名称，仍只保存一个值。
class RaceSelectSheet extends StatefulWidget {
  const RaceSelectSheet({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    this.allowCustom = false,
  });

  final String title;
  final List<String> options;
  final String selected;
  final bool allowCustom;

  @override
  State<RaceSelectSheet> createState() => RaceSelectSheetState();
}

class RaceSelectSheetState extends State<RaceSelectSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = appInk(context);
    final sub = appSub(context);
    final q = _query.trim();
    final filtered = q.isEmpty
        ? widget.options
        : widget.options.where((o) => o.contains(q)).toList();
    final showCustom =
        widget.allowCustom && q.isNotEmpty && !widget.options.contains(q);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: glassStroke(context)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: sub),
              ),
            ],
          ),
          if (widget.options.length > 12 || widget.allowCustom) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(fontSize: 14, color: ink),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: glassFill(context),
                prefixIcon: Icon(Icons.search_rounded, size: 18, color: sub),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                border: border,
                enabledBorder: border,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: kRaceAccent.base, width: 1.6),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (widget.selected.isNotEmpty)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(Icons.clear_rounded, size: 18, color: sub),
                    title: Text('清除选择',
                        style: TextStyle(fontSize: 14, color: sub)),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                if (showCustom)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Icon(Icons.add_rounded,
                        size: 18, color: kRaceAccent.ink(context)),
                    title: Text(
                      '使用「$q」',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: kRaceAccent.ink(context),
                      ),
                    ),
                    onTap: () => Navigator.pop(context, q),
                  ),
                ...filtered.map((o) {
                  final selected = o == widget.selected;
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: selected ? kRaceAccent.ink(context) : sub,
                    ),
                    title: Text(
                      o,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w400,
                        color: selected ? kRaceAccent.ink(context) : ink,
                      ),
                    ),
                    onTap: () => Navigator.pop(context, o),
                  );
                }),
                if (filtered.isEmpty && !showCustom)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Text(
                        '没有匹配的选项',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

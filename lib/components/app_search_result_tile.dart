import 'package:cabbbage/services/app_search_service.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 仪表盘全局搜索的一条结果：分类色图标 + 关键词高亮标题 + 摘要 + 附加信息。
class AppSearchResultTile extends StatelessWidget {
  const AppSearchResultTile({
    super.key,
    required this.result,
    required this.query,
    required this.onTap,
  });

  final AppSearchResult result;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = result.kind.accent;
    final ink = appInk(context);
    final sub = appSub(context);
    final showSnippet = result.snippet.trim().isNotEmpty;
    return Semantics(
      button: true,
      label: '${result.kind.label} ${result.title}',
      child: Material(
        color: glassFlatFill(context),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.tint(context, lightAlpha: 0.12, darkAlpha: 0.22),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(result.kind.icon,
                        size: 19, color: accent.ink(context)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HighlightedText(
                          text: result.title,
                          query: query,
                          baseStyle: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                          highlightColor: accent.ink(context),
                        ),
                        if (showSnippet) ...[
                          const SizedBox(height: 3),
                          _HighlightedText(
                            text: result.snippet,
                            query: query,
                            maxLines: 2,
                            baseStyle: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: sub,
                            ),
                            highlightColor: accent.ink(context),
                          ),
                        ],
                        if (result.meta.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            '${result.kind.label} · ${result.meta}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: sub,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 20, color: sub),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    required this.baseStyle,
    required this.highlightColor,
    this.maxLines = 1,
  });

  final String text;
  final String query;
  final TextStyle baseStyle;
  final Color highlightColor;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final segments = splitSearchHighlights(text, query);
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          for (final s in segments)
            TextSpan(
              text: s.text,
              style: s.highlighted
                  ? baseStyle.copyWith(
                      color: highlightColor,
                      fontWeight: FontWeight.w800,
                    )
                  : null,
            ),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
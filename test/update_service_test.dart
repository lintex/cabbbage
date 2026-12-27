import 'package:cabbbage/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('更新说明排版', () {
    test('Markdown 更新说明转纯文本', () {
      const md = '## 课程表\n'
          '- 删除说明文字\n'
          '- **加粗** 与 `代码` 与 [链接](https://example.com)\n'
          '  - 子项\n'
          '\n'
          '### 其他\n'
          '1. 第一条\n'
          '---\n'
          '普通段落';
      final text = UpdateService.markdownNotesToText(md);
      expect(
        text,
        '课程表\n'
        '• 删除说明文字\n'
        '• 加粗 与 代码 与 链接\n'
        '  • 子项\n'
        '\n'
        '其他\n'
        '1. 第一条\n'
        '\n'
        '普通段落',
      );
    });

    test('空 Markdown 返回空字符串', () {
      expect(UpdateService.markdownNotesToText('   \n  '), '');
    });

    test('Atom HTML 更新说明转纯文本（含嵌套列表与实体）', () {
      const html = '<h2>课程表</h2>\n'
          '<ul>\n'
          '<li>删除说明文字</li>\n'
          '<li>修复问题\n'
          '<ul>\n'
          '<li>原因：冷启动</li>\n'
          '<li>现在会刷新</li>\n'
          '</ul>\n'
          '</li>\n'
          '</ul>\n'
          '<p>适用：<code>arm64-v8a</code> &amp; 其他&nbsp;说明</p>';
      final text = UpdateService.htmlNotesToText(html);
      expect(
        text,
        '课程表\n'
        '• 删除说明文字\n'
        '• 修复问题\n'
        '  • 原因：冷启动\n'
        '  • 现在会刷新\n'
        '\n'
        '适用：arm64-v8a & 其他 说明',
      );
    });

    test('HTML 实体解码', () {
      expect(
        UpdateService.htmlUnescape('&lt;h2&gt;标题&lt;/h2&gt; &amp; &#39;A&#39; &#x4E2D;'),
        '<h2>标题</h2> & \'A\' 中',
      );
    });
  });

  group('Atom 订阅源解析', () {
    const feed = '''<?xml version="1.0" encoding="UTF-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Release notes from cabbbage</title>
  <entry>
    <id>tag:github.com,2008:Repository/749325047/v26.1224.1318</id>
    <updated>2026-12-24T05:33:41Z</updated>
    <link rel="alternate" type="text/html" href="https://github.com/lintex/cabbbage/releases/tag/v26.1224.1318"/>
    <title>v26.1224.1318</title>
    <content type="html">&lt;p&gt;旧版本说明&lt;/p&gt;</content>
  </entry>
  <entry>
    <id>tag:github.com,2008:Repository/749325047/v26.1225.2213</id>
    <updated>2026-12-25T14:16:21Z</updated>
    <link rel="alternate" type="text/html" href="https://github.com/lintex/cabbbage/releases/tag/v26.1225.2213"/>
    <title>开笔记 26.1225.2213</title>
    <content type="html">&lt;h2&gt;课程表&lt;/h2&gt;
&lt;ul&gt;
&lt;li&gt;删除说明文字&lt;/li&gt;
&lt;li&gt;支持设置课节数（1–14 节）&lt;/li&gt;
&lt;/ul&gt;
&lt;p&gt;适用：arm64-v8a。&lt;/p&gt;</content>
  </entry>
</feed>''';

    test('取版本号最高的一条，并带出更新说明', () {
      final release = UpdateService.parseAtomFeed(feed);
      expect(release.version, '26.1225.2213');
      expect(release.tagName, 'v26.1225.2213');
      expect(release.notes, '课程表\n• 删除说明文字\n• 支持设置课节数（1–14 节）\n\n适用：arm64-v8a。');
      expect(
        release.downloadUrl,
        'https://github.com/lintex/cabbbage/releases/download/v26.1225.2213/Cabbbage.26.1225.2213.apk',
      );
      expect(release.assetSize, 0);
    });

    test('没有条目时抛出 UpdateException', () {
      expect(
        () => UpdateService.parseAtomFeed('<feed></feed>'),
        throwsA(isA<UpdateException>()),
      );
    });
  });

  group('安装包摘要解析', () {
    test('解析 GitHub Release 的 sha256 digest', () {
      final hex = 'a' * 64;
      expect(LatestRelease.parseDigest('sha256:$hex'), hex);
      expect(LatestRelease.parseDigest('SHA256:${'B' * 64}'), 'b' * 64);
    });

    test('非法或缺失的 digest 返回空串', () {
      expect(LatestRelease.parseDigest(null), '');
      expect(LatestRelease.parseDigest(''), '');
      expect(LatestRelease.parseDigest('md5:1234'), '');
      expect(LatestRelease.parseDigest('sha256:1234'), '');
    });
  });
}

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 笔记分享图片模板（画布 360 × 480 逻辑像素，导出时按 3 倍渲染为 1080 × 1440）。
class NoteShareTemplate {
  final String id;
  final String name;
  const NoteShareTemplate({required this.id, required this.name});
}

const List<NoteShareTemplate> noteShareTemplates = [
  NoteShareTemplate(id: 'sky', name: '晴空便签'),
  NoteShareTemplate(id: 'paper', name: '素笺'),
  NoteShareTemplate(id: 'forest', name: '墨绿'),
  NoteShareTemplate(id: 'sunset', name: '日落'),
  NoteShareTemplate(id: 'starry', name: '星夜'),
  NoteShareTemplate(id: 'grid', name: '手帐'),
];

const String kShareSans = 'sans-serif';
const String kShareSerif = 'serif';
const List<String> kShareSerifFallback = [
  'Songti SC',
  'STSong',
  'Noto Serif CJK SC',
  'Noto Serif SC',
];

/// 去掉笔记里的简单 Markdown 标记，让分享图片更干净。
String normalizeShareText(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').split('\n');
  final cleaned = <String>[];
  for (var line in lines) {
    var l = line;
    l = l.replaceFirst(RegExp(r'^\s*>\s?'), '');
    l = l.replaceFirst(RegExp(r'^\s{0,3}#{1,6}\s+'), '');
    l = l.replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m.group(1) ?? '');
    l = l.replaceAllMapped(RegExp(r'`([^`]+)`'), (m) => m.group(1) ?? '');
    cleaned.add(l.trimRight());
  }
  final buffer = StringBuffer();
  var blankLines = 0;
  for (final line in cleaned) {
    if (line.trim().isEmpty) {
      blankLines++;
      if (blankLines > 1) continue;
    } else {
      blankLines = 0;
    }
    if (buffer.isNotEmpty) buffer.write('\n');
    buffer.write(line);
  }
  return buffer.toString().trim();
}

/// 「标题 + 正文」拆分：首行不超过 10 个字、不以标点结尾，且与正文之间有空行。
({String? title, String body}) splitShareTitle(String text) {
  final m = RegExp(r'^\s*([^\n]{1,10})\s*\n\s*\n\s*([\s\S]+)$').firstMatch(text);
  if (m != null) {
    final title = m.group(1)!.trim();
    final body = m.group(2)!.trim();
    final endsWithPunctuation =
        RegExp(r'[。！？!?，,；;：:、…—]$').hasMatch(title);
    if (title.isNotEmpty && body.isNotEmpty && !endsWithPunctuation) {
      return (title: title, body: body);
    }
  }
  return (title: null, body: text.trim());
}

String formatShareDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}.${two(d.month)}.${two(d.day)}';
}

/// 根据字数自适应正文字号；超长文本再交给 FittedBox 等比缩小兜底。
double shareBodyFontSize(int charCount, double base, {double min = 11.0}) {
  double size = base;
  if (charCount <= 24) {
    size = base;
  } else if (charCount <= 44) {
    size = base * 0.93;
  } else if (charCount <= 72) {
    size = base * 0.84;
  } else if (charCount <= 110) {
    size = base * 0.74;
  } else if (charCount <= 170) {
    size = base * 0.65;
  } else if (charCount <= 260) {
    size = base * 0.56;
  } else {
    size = base * 0.48;
  }
  return size < min ? min : size;
}

/// 分享卡片：固定 360×480 画布，内部字号不受 App 全局字体缩放影响。
class NoteShareCard extends StatelessWidget {
  const NoteShareCard({
    super.key,
    required this.templateId,
    required this.text,
    required this.date,
  });

  final String templateId;
  final String text;
  final DateTime date;

  static const double width = 360;
  static const double height = 480;

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeShareText(text);
    final parts = splitShareTitle(normalized);
    final dateStr = formatShareDate(date);

    Widget child;
    switch (templateId) {
      case 'paper':
        child = _PaperTemplate(title: parts.title, body: parts.body, date: dateStr);
        break;
      case 'forest':
        child = _ForestTemplate(title: parts.title, body: parts.body, date: dateStr);
        break;
      case 'sunset':
        child = _SunsetTemplate(title: parts.title, body: parts.body, date: dateStr);
        break;
      case 'starry':
        child = _StarryTemplate(title: parts.title, body: parts.body, date: dateStr);
        break;
      case 'grid':
        child = _GridTemplate(title: parts.title, body: parts.body, date: dateStr);
        break;
      case 'sky':
      default:
        child = _SkyTemplate(title: parts.title, body: parts.body, date: dateStr);
    }

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRect(
          child: DefaultTextStyle(
            style: const TextStyle(
              fontFamily: kShareSans,
              color: Color(0xFF222222),
              decoration: TextDecoration.none,
              fontWeight: FontWeight.w400,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 标题：单行，超宽时等比缩小。
class _ShareTitle extends StatelessWidget {
  const _ShareTitle({required this.text, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
      ),
    );
  }
}

/// 正文：按字数选字号，超出区域时整体等比缩小，保证任何长度都能完整显示。
class _ShareBodyText extends StatelessWidget {
  const _ShareBodyText({
    required this.text,
    required this.color,
    required this.baseSize,
    required this.lineHeight,
    required this.letterSpacing,
    this.fontFamily = kShareSans,
    this.fontWeight = FontWeight.w400,
    this.textAlign = TextAlign.start,
    this.minSize = 11.0,
  });

  final String text;
  final Color color;
  final double baseSize;
  final double lineHeight;
  final double letterSpacing;
  final String fontFamily;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final double minSize;

  @override
  Widget build(BuildContext context) {
    final fontSize = shareBodyFontSize(text.runes.length, baseSize, min: minSize);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final maxH = constraints.maxHeight;
        return ClipRect(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment:
                  textAlign == TextAlign.center ? Alignment.topCenter : Alignment.topLeft,
              child: SizedBox(
                width: maxW,
                child: Text(
                  text,
                  textAlign: textAlign,
                  softWrap: true,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    fontFamilyFallback:
                        fontFamily == kShareSerif ? kShareSerifFallback : null,
                    fontSize: fontSize,
                    height: lineHeight,
                    letterSpacing: letterSpacing,
                    color: color,
                    fontWeight: fontWeight,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// 模板一：晴空便签（参考 ColorOS 便签：浅蓝底 + 屋顶晾衣小猫插画）
// ============================================================
class _SkyTemplate extends StatelessWidget {
  const _SkyTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF2F6FE), Color(0xFFE5EEFB), Color(0xFFD7E3F6)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        CustomPaint(painter: _SkyScenePainter()),
        Padding(
          padding: const EdgeInsets.fromLTRB(30, 36, 30, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 16, height: 1.3, color: const Color(0xFF8FA2BE)),
                  const SizedBox(width: 8),
                  Text(
                    date,
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 10.5,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF7C8FAB),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (title != null) ...[
                _ShareTitle(
                  text: title!,
                  style: const TextStyle(
                    fontFamily: kShareSerif,
                    fontFamilyFallback: kShareSerifFallback,
                    fontSize: 25,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: Color(0xFF3F5C7D),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 124),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF4F6E90),
                        baseSize: 20.5,
                        lineHeight: 1.82,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 124),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF4F6E90),
                        baseSize: 20.5,
                        lineHeight: 1.82,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          right: 24,
          bottom: 15,
          child: _ShareSign(
            color: const Color(0xFF7B6F78).withValues(alpha: 0.62),
            fontSize: 10.5,
            letterSpacing: 2.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SkyScenePainter extends CustomPainter {
  Offset _quadPoint(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  double _quadAngle(Offset p0, Offset p1, Offset p2, double t) {
    final dx = 2 * (1 - t) * (p1.dx - p0.dx) + 2 * t * (p2.dx - p1.dx);
    final dy = 2 * (1 - t) * (p1.dy - p0.dy) + 2 * t * (p2.dy - p1.dy);
    return math.atan2(dy, dx);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 右侧远处的蓝色楼
    canvas.drawRect(
      Rect.fromLTWH(236, 318, w - 236, h - 318),
      Paint()..color = const Color(0xFFA8BAD5),
    );
    canvas.drawRect(
      Rect.fromLTWH(236, 318, w - 236, 5),
      Paint()..color = const Color(0xFFBCCAE0),
    );

    // 左边的小楼
    canvas.drawRect(
      Rect.fromLTWH(0, 404, 94, h - 404),
      Paint()..color = const Color(0xFFC5CDDF),
    );

    // 中间主楼：屋顶（浅色斜面）+ 立面
    final roof = Path()
      ..moveTo(62, 374)
      ..lineTo(96, 346)
      ..lineTo(262, 346)
      ..lineTo(292, 374)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFE3C8C1));

    final facade = Path()
      ..moveTo(62, 374)
      ..lineTo(292, 374)
      ..lineTo(292, h)
      ..lineTo(62, h)
      ..close();
    canvas.drawPath(facade, Paint()..color = const Color(0xFFD2B3AD));

    // 立面底部加一点柔和的暗部
    canvas.drawRect(
      Rect.fromLTRB(62, 424, 292, h),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 424),
          Offset(0, h),
          [const Color(0x00000000), const Color(0x1F5B4A4A)],
        ),
    );

    // 右下角的淡紫色楼
    canvas.drawRect(
      Rect.fromLTWH(292, 394, w - 292, h - 394),
      Paint()..color = const Color(0xFFB7A2C3),
    );

    // 晾衣杆与晾衣绳
    final polePaint = Paint()
      ..color = const Color(0xFF8E9CB2)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(286, 304), const Offset(286, 376), polePaint);
    canvas.drawLine(const Offset(273, 310), const Offset(299, 308), polePaint);
    const lineStart = Offset(56, 330);
    const lineCtrl = Offset(172, 344);
    const lineEnd = Offset(286, 368);
    final linePath = Path()
      ..moveTo(lineStart.dx, lineStart.dy)
      ..quadraticBezierTo(lineCtrl.dx, lineCtrl.dy, lineEnd.dx, lineEnd.dy);
    canvas.drawPath(
      linePath,
      Paint()
        ..color = const Color(0xFF8E9CB2)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );

    // 挂在绳子上的衣物
    void hang(double t) {
      final p = _quadPoint(lineStart, lineCtrl, lineEnd, t);
      final angle = _quadAngle(lineStart, lineCtrl, lineEnd, t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);

      void rrect(Rect r, Color color, [double radius = 1.6]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(radius)),
          Paint()..color = color,
        );
      }

      void pin(double x) {
        rrect(Rect.fromLTWH(x - 1, -2.2, 2, 4.4), const Color(0xFF7E8BA0), 0.8);
      }

      if (t < 0.25) {
        // 靛蓝色长裤
        rrect(const Rect.fromLTWH(-6.5, 0, 13, 5.5), const Color(0xFF6C83A5));
        rrect(const Rect.fromLTWH(-6.5, 4, 5.2, 17), const Color(0xFF6C83A5));
        rrect(const Rect.fromLTWH(1.3, 4, 5.2, 17), const Color(0xFF6C83A5));
        pin(-4.2);
        pin(4.2);
      } else if (t < 0.44) {
        // 米白色毛巾
        rrect(const Rect.fromLTWH(-7, 0, 14, 21), const Color(0xFFF2EBE0), 2.4);
        rrect(const Rect.fromLTWH(-7, 13.5, 14, 1.4), const Color(0xFFD9CEC0), 0.6);
        pin(-5);
        pin(5);
      } else if (t < 0.6) {
        // 一双浅蓝袜子
        rrect(const Rect.fromLTWH(-5.6, 0, 4.4, 12), const Color(0xFFC3D3E7), 2);
        rrect(const Rect.fromLTWH(1.2, 0, 4.4, 12), const Color(0xFFC3D3E7), 2);
        pin(-3.4);
        pin(3.4);
      } else if (t < 0.78) {
        // 豆沙色衬衣
        rrect(const Rect.fromLTWH(-6.4, 0, 12.8, 18), const Color(0xFFD5A29D), 2.2);
        canvas.drawLine(
          const Offset(0, 1),
          const Offset(0, 15),
          Paint()
            ..color = const Color(0xFFBC8985).withValues(alpha: 0.7)
            ..strokeWidth = 0.7,
        );
        pin(-3.6);
        pin(3.6);
      } else {
        // 灰蓝色短裙
        final skirt = Path()
          ..moveTo(-4.6, 0)
          ..lineTo(4.6, 0)
          ..lineTo(7.2, 18)
          ..lineTo(-7.2, 18)
          ..close();
        canvas.drawPath(skirt, Paint()..color = const Color(0xFF5C6E88));
        pin(-2.4);
        pin(2.4);
      }

      canvas.restore();
    }

    for (final t in [0.16, 0.35, 0.52, 0.69, 0.86]) {
      hang(t);
    }

    // 屋顶上的小猫剪影
    _drawCat(canvas, const Offset(126, 346), const Color(0xFF4F5F79));

    // 屋顶点缀：一盆小绿植 + 小烟囱
    final potRect = const Rect.fromLTWH(246, 330, 12, 16);
    canvas.drawRRect(
      RRect.fromRectAndRadius(potRect, const Radius.circular(2)),
      Paint()..color = const Color(0xFFB9827B),
    );
    final leafPaint = Paint()..color = const Color(0xFF7C9A8C);
    canvas.save();
    canvas.translate(252, 328);
    canvas.rotate(-0.5);
    canvas.drawOval(const Rect.fromLTWH(-10, -4, 20, 8), leafPaint);
    canvas.rotate(1.0);
    canvas.drawOval(const Rect.fromLTWH(-10, -4, 20, 8), leafPaint);
    canvas.restore();
    canvas.drawLine(
      const Offset(252, 331),
      const Offset(252, 322),
      Paint()
        ..color = const Color(0xFF6E8B7E)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawCat(Canvas canvas, Offset foot, Color color) {
    final paint = Paint()..color = color;
    final body = Path()
      ..moveTo(foot.dx - 7, foot.dy)
      ..quadraticBezierTo(foot.dx - 10, foot.dy - 9, foot.dx - 5, foot.dy - 13)
      ..lineTo(foot.dx - 4.5, foot.dy - 20)
      ..lineTo(foot.dx - 1.6, foot.dy - 16.5)
      ..lineTo(foot.dx + 2.2, foot.dy - 16.5)
      ..lineTo(foot.dx + 4.8, foot.dy - 20)
      ..lineTo(foot.dx + 5.2, foot.dy - 13)
      ..quadraticBezierTo(foot.dx + 9, foot.dy - 6, foot.dx + 6, foot.dy)
      ..close();
    canvas.drawPath(body, paint);
    final tail = Path()
      ..moveTo(foot.dx + 5, foot.dy - 3)
      ..quadraticBezierTo(foot.dx + 15, foot.dy - 2, foot.dx + 13, foot.dy - 12)
      ..quadraticBezierTo(foot.dx + 12, foot.dy - 14, foot.dx + 10.6, foot.dy - 12);
    canvas.drawPath(
      tail,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SkyScenePainter oldDelegate) => false;
}

// ============================================================
// 模板二：素笺（米白纸张 + 细边框 + 朱红小印）
// ============================================================
class _PaperTemplate extends StatelessWidget {
  const _PaperTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFFF8F5ED)),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFDCD3C1), width: 1),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 34, 32, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'N O T E',
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 9.5,
                      letterSpacing: 2.4,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFA69A84),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  Text(
                    date,
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 10,
                      letterSpacing: 1.4,
                      color: Color(0xFFA69A84),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              if (title != null) ...[
                _ShareTitle(
                  text: title!,
                  style: const TextStyle(
                    fontFamily: kShareSerif,
                    fontFamilyFallback: kShareSerifFallback,
                    fontSize: 23,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: Color(0xFF2E2922),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: _ShareBodyText(
                      text: body,
                      color: const Color(0xFF352F27),
                      baseSize: 19.5,
                      lineHeight: 1.95,
                      letterSpacing: 1.0,
                      fontFamily: kShareSerif,
                      minSize: 10.5,
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF352F27),
                        baseSize: 19.5,
                        lineHeight: 1.95,
                        letterSpacing: 1.0,
                        fontFamily: kShareSerif,
                        minSize: 10.5,
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  Container(width: 18, height: 0.9, color: const Color(0xFFB9AD96)),
                  const SizedBox(width: 8),
                  const _ShareSign(
                    color: Color(0xFF9A8E78),
                    fontSize: 10,
                    letterSpacing: 2.2,
                  ),
                  const Spacer(),
                  Container(
                    width: 23,
                    height: 23,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFB4524A),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      '记',
                      style: TextStyle(
                        fontFamily: kShareSerif,
                        fontFamilyFallback: kShareSerifFallback,
                        fontSize: 12.5,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFF8F2E8),
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================
// 模板三：墨绿（深绿渐变 + 金色细线 + 月环）
// ============================================================
class _ForestTemplate extends StatelessWidget {
  const _ForestTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0D2924), Color(0xFF143A31), Color(0xFF1D4B3D)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        Positioned(
          left: 10,
          top: -48,
          child: Text(
            '“',
            style: TextStyle(
              fontFamily: kShareSerif,
              fontFamilyFallback: kShareSerifFallback,
              fontSize: 180,
              height: 1,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.06),
              decoration: TextDecoration.none,
            ),
          ),
        ),
        CustomPaint(painter: _ForestPainter()),
        Padding(
          padding: const EdgeInsets.fromLTRB(34, 40, 34, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 20, height: 1.1, color: const Color(0xFFC7B283)),
                  const SizedBox(width: 10),
                  Text(
                    date,
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 10.5,
                      letterSpacing: 2.4,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFFCBB88D),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              if (title != null) ...[
                _ShareTitle(
                  text: title!,
                  style: const TextStyle(
                    fontFamily: kShareSerif,
                    fontFamilyFallback: kShareSerifFallback,
                    fontSize: 23,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                    color: Color(0xFFF4ECDA),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 26),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFFEFE7D6),
                        baseSize: 19.5,
                        lineHeight: 2.0,
                        letterSpacing: 1.3,
                        fontFamily: kShareSerif,
                        minSize: 10.5,
                      ),
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFFEFE7D6),
                        baseSize: 19.5,
                        lineHeight: 2.0,
                        letterSpacing: 1.3,
                        fontFamily: kShareSerif,
                        minSize: 10.5,
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  Container(
                    width: 20,
                    height: 1.1,
                    color: const Color(0xFFC7B283).withValues(alpha: 0.6),
                  ),
                  const Spacer(),
                  _ShareSign(
                    color: const Color(0xFFCBB88D).withValues(alpha: 0.75),
                    fontSize: 10,
                    letterSpacing: 3,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ForestPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 月环
    const moonCenter = Offset(292, 92);
    canvas.drawCircle(
      moonCenter,
      25,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFD8C28F).withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      moonCenter,
      25,
      Paint()..color = const Color(0xFFD8C28F).withValues(alpha: 0.08),
    );

    // 星点
    final starPaint = Paint()..color = const Color(0xFFE2CE9F).withValues(alpha: 0.7);
    const stars = [
      Offset(258, 66, ),
      Offset(326, 132),
      Offset(278, 140),
      Offset(330, 62),
      Offset(226, 96),
    ];
    for (var i = 0; i < stars.length; i++) {
      canvas.drawCircle(stars[i], i.isEven ? 1.1 : 0.8, starPaint);
    }

    // 底部山峦剪影
    final hill1 = Path()
      ..moveTo(0, 430)
      ..quadraticBezierTo(90, 402, 190, 432)
      ..quadraticBezierTo(280, 458, w, 424)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill1,
      Paint()..color = const Color(0xFF0A231E).withValues(alpha: 0.55),
    );
    final hill2 = Path()
      ..moveTo(0, 456)
      ..quadraticBezierTo(120, 436, 230, 458)
      ..quadraticBezierTo(310, 472, w, 452)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill2,
      Paint()..color = const Color(0xFF071B17).withValues(alpha: 0.62),
    );
  }

  @override
  bool shouldRepaint(covariant _ForestPainter oldDelegate) => false;
}

// ============================================================
// 模板四：日落（暖橙渐变 + 大太阳 + 层叠山丘）
// ============================================================
class _SunsetTemplate extends StatelessWidget {
  const _SunsetTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE7CD), Color(0xFFFFC89F), Color(0xFFF49C86)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        CustomPaint(painter: _SunsetPainter()),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 38, 32, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    date,
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 10.5,
                      letterSpacing: 1.8,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF8A4B58),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEE8773),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (title != null) ...[
                _ShareTitle(
                  text: title!,
                  style: const TextStyle(
                    fontFamily: kShareSans,
                    fontSize: 22,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: Color(0xFF4A2A38),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 110),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF4B2A39),
                        baseSize: 20.0,
                        lineHeight: 1.88,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 118),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF4B2A39),
                        baseSize: 20.0,
                        lineHeight: 1.88,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: _ShareSign(
                  color: const Color(0xFFFFF1E0).withValues(alpha: 0.85),
                  fontSize: 10.5,
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SunsetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 太阳光晕与太阳
    const sunCenter = Offset(274, 338);
    canvas.drawCircle(
      sunCenter,
      98,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      sunCenter,
      82,
      Paint()..color = const Color(0xFFFFEBCB).withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      sunCenter,
      66,
      Paint()..color = const Color(0xFFFFF1D8).withValues(alpha: 0.88),
    );

    // 飞鸟
    void bird(Offset c, double s) {
      final p = Path()
        ..moveTo(c.dx - 6 * s, c.dy)
        ..quadraticBezierTo(c.dx - 3 * s, c.dy - 3.6 * s, c.dx, c.dy)
        ..quadraticBezierTo(c.dx + 3 * s, c.dy - 3.6 * s, c.dx + 6 * s, c.dy);
      canvas.drawPath(
        p,
        Paint()
          ..color = const Color(0xFF8C5A62).withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }

    bird(const Offset(232, 72), 1.0);
    bird(const Offset(252, 60), 0.78);
    bird(const Offset(270, 74), 0.56);

    // 层叠山丘
    final hillBack = Path()
      ..moveTo(0, 392)
      ..cubicTo(70, 370, 130, 384, 200, 406)
      ..cubicTo(260, 424, 310, 406, w, 390)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hillBack,
      Paint()..color = const Color(0xFFE68880).withValues(alpha: 0.72),
    );
    final hillMid = Path()
      ..moveTo(0, 432)
      ..quadraticBezierTo(70, 404, 160, 430)
      ..quadraticBezierTo(250, 458, w, 420)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hillMid,
      Paint()..color = const Color(0xFFC96C7D).withValues(alpha: 0.86),
    );
    final hillFront = Path()
      ..moveTo(0, 462)
      ..quadraticBezierTo(120, 440, 230, 464)
      ..quadraticBezierTo(300, 478, w, 456)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hillFront,
      Paint()..color = const Color(0xFF9E5379).withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _SunsetPainter oldDelegate) => false;
}

// ============================================================
// 模板五：星夜（深蓝夜空 + 弯月 + 星点）
// ============================================================
class _StarryTemplate extends StatelessWidget {
  const _StarryTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0A1024), Color(0xFF131D3A), Color(0xFF243260)],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        CustomPaint(painter: _StarryPainter()),
        Padding(
          padding: const EdgeInsets.fromLTRB(34, 42, 34, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date,
                style: TextStyle(
                  fontFamily: kShareSans,
                  fontSize: 10.5,
                  letterSpacing: 2.2,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFB7C2E6).withValues(alpha: 0.8),
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 26),
              if (title != null) ...[
                Align(
                  alignment: Alignment.center,
                  child: _ShareTitle(
                    text: title!,
                    style: const TextStyle(
                      fontFamily: kShareSerif,
                      fontFamilyFallback: kShareSerifFallback,
                      fontSize: 22,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                      color: Color(0xFFF6F2E6),
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 14),
                    child: _ShareBodyText(
                      text: body,
                      color: const Color(0xFFF4F0E4),
                      baseSize: 19.5,
                      lineHeight: 2.0,
                      letterSpacing: 1.2,
                      fontFamily: kShareSerif,
                      textAlign: TextAlign.center,
                      minSize: 10.5,
                    ),
                  ),
                ),
              ),
              Center(
                child: _ShareSign(
                  color: const Color(0xFFAEB9DD).withValues(alpha: 0.62),
                  fontSize: 10,
                  letterSpacing: 3.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StarryPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rnd = math.Random(20261224);

    // 星点
    for (var i = 0; i < 46; i++) {
      final dx = rnd.nextDouble() * w;
      final dy = rnd.nextDouble() * h * 0.86;
      final radius = 0.4 + rnd.nextDouble() * 1.1;
      final opacity = 0.16 + rnd.nextDouble() * 0.62;
      canvas.drawCircle(
        Offset(dx, dy),
        radius,
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
    }

    // 十字星芒
    void sparkle(Offset c, double len, double opacity) {
      final paint = Paint()
        ..color = const Color(0xFFF6EBD0).withValues(alpha: opacity)
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(c.dx - len, c.dy), Offset(c.dx + len, c.dy), paint);
      canvas.drawLine(Offset(c.dx, c.dy - len), Offset(c.dx, c.dy + len), paint);
    }

    sparkle(const Offset(44, 172), 4.2, 0.72);
    sparkle(const Offset(132, 48), 3.0, 0.55);
    sparkle(const Offset(318, 168), 3.4, 0.6);
    sparkle(const Offset(94, 206), 2.6, 0.45);

    // 弯月
    const moonCenter = Offset(296, 86);
    canvas.drawCircle(
      moonCenter,
      40,
      Paint()..color = Colors.white.withValues(alpha: 0.045),
    );
    final moonPath = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moonCenter, radius: 22)),
      Path()..addOval(Rect.fromCircle(center: const Offset(306, 80), radius: 19)),
    );
    canvas.drawPath(moonPath, Paint()..color = const Color(0xFFF5EAD0));

    // 流星
    final meteorPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(42, 146),
        const Offset(98, 118),
        [Colors.white.withValues(alpha: 0.0), Colors.white.withValues(alpha: 0.55)],
      )
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(42, 146), const Offset(98, 118), meteorPaint);
    canvas.drawCircle(
      const Offset(42, 146),
      1.4,
      Paint()..color = Colors.white.withValues(alpha: 0.8),
    );

    // 底部远山
    final hill = Path()
      ..moveTo(0, 438)
      ..quadraticBezierTo(90, 420, 190, 446)
      ..quadraticBezierTo(290, 468, w, 432)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill,
      Paint()..color = const Color(0xFF070C1C).withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(covariant _StarryPainter oldDelegate) => false;
}

// ============================================================
// 模板六：手帐（格纹纸 + 和纸胶带 + 绿叶小枝）
// ============================================================
class _GridTemplate extends StatelessWidget {
  const _GridTemplate({this.title, required this.body, required this.date});
  final String? title;
  final String body;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFFFCFBF3)),
        CustomPaint(painter: _GridPaperPainter()),
        Positioned(
          top: 15,
          left: 28,
          child: Transform.rotate(
            angle: -0.09,
            child: Container(
              width: 80,
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFFB7D3C0).withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(34, 48, 30, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    date,
                    style: const TextStyle(
                      fontFamily: kShareSans,
                      fontSize: 10.5,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6F8878),
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8A598),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (title != null) ...[
                _ShareTitle(
                  text: title!,
                  style: const TextStyle(
                    fontFamily: kShareSans,
                    fontSize: 22,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: Color(0xFF2C3A31),
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 68, right: 4),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF2F3C33),
                        baseSize: 19.5,
                        lineHeight: 1.95,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ] else
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 66, right: 4),
                      child: _ShareBodyText(
                        text: body,
                        color: const Color(0xFF2F3C33),
                        baseSize: 19.5,
                        lineHeight: 1.95,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8FAE96),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const _ShareSign(
                    color: Color(0xFF708778),
                    fontSize: 10.5,
                    letterSpacing: 2.2,
                    fontWeight: FontWeight.w600,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GridPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const step = 18.0;
    final gridPaint = Paint()
      ..color = const Color(0xFFDFE8DE)
      ..strokeWidth = 0.7;
    for (double x = 12; x < w; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }
    for (double y = 12; y < h; y += step) {
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    // 左侧装订线
    canvas.drawLine(
      const Offset(23, 0),
      Offset(23, h),
      Paint()
        ..color = const Color(0xFFE8B7B0).withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );

    // 右下角绿叶小枝
    const p0 = Offset(336, 456);
    const p1 = Offset(320, 422);
    const p2 = Offset(300, 392);
    const p3 = Offset(288, 368);
    final stem = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy)
      ..quadraticBezierTo(294, 380, p3.dx, p3.dy);
    canvas.drawPath(
      stem,
      Paint()
        ..color = const Color(0xFF86A48C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    void leaf(Offset anchor, double angle, double length, double width, Color color) {
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(angle);
      final p = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(length * 0.5, -width, length, 0)
        ..quadraticBezierTo(length * 0.5, width, 0, 0)
        ..close();
      canvas.drawPath(p, Paint()..color = color);
      canvas.restore();
    }

    leaf(const Offset(326, 438), -2.5, 22, 8, const Color(0xFF9CBBA1).withValues(alpha: 0.9));
    leaf(const Offset(321, 426), -0.72, 20, 7.5, const Color(0xFF8FAE96).withValues(alpha: 0.9));
    leaf(const Offset(309, 406), -2.42, 21, 7.5, const Color(0xFFA6C2A9).withValues(alpha: 0.92));
    leaf(const Offset(303, 396), -0.86, 18, 6.8, const Color(0xFF8FAE96).withValues(alpha: 0.9));
    leaf(const Offset(294, 380), -2.3, 17, 6.4, const Color(0xFF9CBBA1).withValues(alpha: 0.9));
    leaf(const Offset(288, 368), -1.35, 15, 5.6, const Color(0xFF7FA087).withValues(alpha: 0.9));

    // 桂花小点
    final dot = Paint()..color = const Color(0xFFD7A18D).withValues(alpha: 0.85);
    canvas.drawCircle(const Offset(344, 462), 2.4, dot);
    canvas.drawCircle(const Offset(337, 468), 1.6, dot);
    canvas.drawCircle(const Offset(348, 452), 1.6, dot);
  }

  @override
  bool shouldRepaint(covariant _GridPaperPainter oldDelegate) => false;
}

/// 分享卡片落款：开笔记 Cabbbage
class _ShareSign extends StatelessWidget {
  final Color color;
  final double fontSize;
  final double letterSpacing;
  final FontWeight fontWeight;

  const _ShareSign({
    required this.color,
    this.fontSize = 10.0,
    this.letterSpacing = 2.2,
    this.fontWeight = FontWeight.w500,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '开笔记',
          style: TextStyle(
            fontFamily: kShareSans,
            fontSize: fontSize,
            height: 1,
            letterSpacing: letterSpacing,
            fontWeight: fontWeight,
            color: color,
            decoration: TextDecoration.none,
          ),
        ),
        SizedBox(width: fontSize * 0.55),
        Text(
          'Cabbbage',
          style: TextStyle(
            fontFamily: kShareSans,
            fontSize: fontSize,
            height: 1,
            letterSpacing: 0.7,
            fontWeight: FontWeight.w500,
            color: color.withValues(alpha: color.opacity * 0.82),
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}

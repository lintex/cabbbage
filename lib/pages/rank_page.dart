import 'package:cabbbage/components/my_app_bar.dart';
import 'package:cabbbage/components/my_input_field.dart';
import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/my_section_card.dart';
import 'package:cabbbage/models/rank_standard.dart';
import 'package:cabbbage/tools/pace_math.dart';
import 'package:cabbbage/theme/app_colors.dart';
import 'package:cabbbage/theme/glass.dart';
import 'package:flutter/material.dart';

/// 田协大众选手等级标准查询
class RankPage extends StatefulWidget {
  const RankPage({super.key});

  @override
  State<RankPage> createState() => _RankPageState();
}

class _RankPageState extends State<RankPage> {
  String _gender = '男';
  String _event = '马拉松';
  int _age = 42;

  final TextEditingController _hour = TextEditingController(text: '3');
  final TextEditingController _minute = TextEditingController(text: '30');
  final TextEditingController _second = TextEditingController(text: '0');

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    _second.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    final accentFill = kAccentGreen.fill(context);
    final accentOn = kAccentGreen.on(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? accentFill : scheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? kAccentGreen.base : scheme.outline),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            color: selected ? accentOn : scheme.inversePrimary,
          ),
        ),
      ),
    );
  }

  /// 等级强调色：精英橙 / 一级绿 / 二级蓝 / 未达标灰。
  AppAccent _gradeAccent(String grade) {
    switch (grade) {
      case '精英级':
        return kAccentOrange;
      case '一级':
        return kAccentGreen;
      case '二级':
        return kAccentBlue;
      default:
        return kAccentGrey;
    }
  }

  Widget _thresholdRow(String label, int seconds, AppAccent accent) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
                color: accent.ink(context), shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 62,
            child: Text(label,
                style: TextStyle(fontSize: 13, color: scheme.inversePrimary)),
          ),
          Text(
            formatRankTime(seconds),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(width: 6),
          Text('以内',
              style: TextStyle(fontSize: 11, color: scheme.tertiary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = int.tryParse(_hour.text.trim()) ?? 0;
    final m = int.tryParse(_minute.text.trim()) ?? 0;
    final s = int.tryParse(_second.text.trim()) ?? 0;
    final totalSec = totalSecondsFromHms(h, m, s);
    final result = totalSec > 0
        ? evaluateRank(
            event: _event,
            gender: _gender,
            age: _age,
            timeSeconds: totalSec,
          )
        : null;

    return Scaffold(
      appBar: const MyAppBar(title: '田协大众等级标准'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 50),
        children: [
          MySectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('成绩条件',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text('性别',
                    style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _chip('男', _gender == '男',
                        () => setState(() => _gender = '男')),
                    const SizedBox(width: 8),
                    _chip('女', _gender == '女',
                        () => setState(() => _gender = '女')),
                  ],
                ),
                const SizedBox(height: 14),
                Text('比赛项目',
                    style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kRankEvents
                      .map((e) => _chip(
                          e, _event == e, () => setState(() => _event = e)))
                      .toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text('年龄',
                        style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: glassFill(context),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: glassStroke(context)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _age,
                          dropdownColor: scheme.surface,
                          iconEnabledColor: scheme.tertiary,
                          style: TextStyle(
                              color: scheme.inversePrimary, fontSize: 14),
                          items: [
                            for (var a = 18; a <= 80; a++)
                              DropdownMenuItem<int>(
                                value: a,
                                child: Text('$a 岁'),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _age = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text('完赛时间（时 / 分 / 秒）',
                    style: TextStyle(fontSize: 12, color: scheme.tertiary)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: MyInputField(
                        controller: _hour,
                        hint: '时',
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MyInputField(
                        controller: _minute,
                        hint: '分',
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MyInputField(
                        controller: _second,
                        hint: '秒',
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          MySectionCard(
            child: result == null
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text(
                        '请输入有效成绩（分、秒需小于 60）',
                        style: TextStyle(fontSize: 13, color: scheme.tertiary),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('评定结果',
                          style: TextStyle(
                              fontSize: 12, color: scheme.tertiary)),
                      const SizedBox(height: 6),
                      Text(
                        result.grade,
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: _gradeAccent(result.grade).ink(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_gender · $_event · ${result.ageLabel}',
                        style: TextStyle(
                            fontSize: 13, color: scheme.inversePrimary),
                      ),
                      const SizedBox(height: 12),
                      Divider(color: scheme.outline, height: 1),
                      const SizedBox(height: 8),
                      _thresholdRow('精英级', result.elite, kAccentOrange),
                      _thresholdRow('一级', result.first, kAccentGreen),
                      _thresholdRow('二级', result.second, kAccentBlue),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Text(
              '数据来源：中国田径协会大众选手等级评定标准，仅供参考。',
              style: TextStyle(fontSize: 11, color: scheme.tertiary),
            ),
          ),
          // 随机语录：列表最后一项，随页面滚动
          const MyQuoteFooter(),
        ],
      ),
    );
  }
}

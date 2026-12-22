import 'package:cabbbage/pages/healthPage/diet_tab.dart';
import 'package:cabbbage/pages/healthPage/exercise_tab.dart';
import 'package:cabbbage/pages/healthPage/weight_tab.dart';
import 'package:flutter/material.dart';

/// 健康记录：体重 / 锻炼 / 饮食 三合一页面。
class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = Theme.of(context).focusColor;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('健康记录', style: TextStyle(fontSize: 18)),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          bottom: TabBar(
            labelColor: accent,
            unselectedLabelColor: scheme.inversePrimary,
            indicatorColor: accent,
            tabs: const [
              Tab(text: '体重'),
              Tab(text: '锻炼'),
              Tab(text: '饮食'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            WeightTab(),
            ExerciseTab(),
            DietTab(),
          ],
        ),
      ),
    );
  }
}

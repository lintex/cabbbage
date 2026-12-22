// 参赛物品清单的数据结构与默认种子（移植自小西工具 checkList 默认清单）

class KitItem {
  final String id;
  String name;
  bool checked;

  KitItem({required this.id, required this.name, this.checked = false});

  factory KitItem.fromJson(Map<String, dynamic> json) {
    return KitItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      checked: json['checked'] == true,
    );
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'checked': checked};
}

class KitPanel {
  final String id;
  String title;
  bool expanded;
  List<KitItem> items;

  KitPanel({
    required this.id,
    required this.title,
    this.expanded = false,
    List<KitItem>? items,
  }) : items = items ?? [];

  factory KitPanel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final list = <KitItem>[];
    if (rawItems is List) {
      for (final e in rawItems) {
        if (e is Map) {
          list.add(KitItem.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    return KitPanel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      expanded: json['expanded'] == true,
      items: list,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'expanded': expanded,
        'items': items.map((e) => e.toJson()).toList(),
      };

  int get checkedCount => items.where((e) => e.checked).length;
}

/// 默认 6 大分类、65 项参赛物品（与小程序一致）。
List<Map<String, dynamic>> defaultKitSeedJson() {
  return [
    {
      'title': '🧳 必带物品',
      'expanded': true,
      'items': [
        '🪪 身份证',
        '👟 跑鞋',
        '🩳 跑步短裤',
        '🧦 跑步五指袜',
        '🧢 空顶帽',
        '🩲 换洗内裤袜子',
        '🔌 充电头、充电线',
        '🔋 充电宝',
        '⌚️ 运动手表',
        '🎧 耳机',
        '🧽 沐浴球',
        '🧻 湿厕纸',
      ],
    },
    {
      'title': '🍗 食品补给类',
      'expanded': false,
      'items': [
        '🍫 能量胶（带三条备用）',
        '🍥 盐丸（赛道上一般都有）',
        '💊 酸轻片',
        '🍼 赛速饮',
        '🍜 快餐面（当地买）',
        '🧋 红牛（当地买）',
        '🌭 火腿肠（当地买）',
        '🥚 鸡蛋（当地买）',
        '☕ 咖啡（当地买）',
        '🥗 榨菜（当地买）',
      ],
    },
    {
      'title': '🛁 生活用品类',
      'expanded': false,
      'items': [
        '🩹 乳头创可贴（天冷必带）',
        '✂️ 指甲剪（事先剪好）',
        '🦟 驱蚊药水（夏天必带）',
        '💊 拉肚子的药（肠炎宁）',
        '🕶️ 跑步墨镜（必带不用做表情管理）',
        '🪒 刮胡刀（提前刮好）',
      ],
    },
    {
      'title': '👕 其他季节物品',
      'expanded': false,
      'items': [
        '🎽 跑步背心（备用）',
        '🥋 跑步袖套（夏季或冬季）',
        '🧤 保暖手套（冬季）',
        '👕 保暖运动内衣（冬季）',
        '🩴 软拖鞋（赛后穿）',
        '👓 近视眼镜',
        '💤 助眠药物',
        '🧴 扶他林（肌肉止痛）',
        '☀️ 防晒霜（常备）',
      ],
    },
    {
      'title': '⛰️ 越野跑专属物品',
      'expanded': false,
      'items': [
        '🥾 越野跑鞋',
        '🎽 越野跑背心',
        '🎒 跑步背包',
        '🩼 登山杖',
        '🍼 越野跑水袋、水壶',
        '🧤 健身手套（防磨手）',
        '🥋 保温毯（强制装备）',
        '👔 长袖保暖衣（50公里强制装备）',
        '🧥 压胶冲锋衣（强制装备）',
        '🥛 水杯',
        '👖 防水冲锋裤（100公里强制装备）',
        '🧦 防水袜子',
        '📑 体检报告（强制装备）',
        '🔦 头灯及备用电池（强制装备）',
        '🩹 医疗急救包（强制装备）',
        '🍩 能量食品（强制装备）',
      ],
    },
    {
      'title': '🚲 骑行物品',
      'expanded': false,
      'items': [
        '🪖 骑行头盔',
        '🥼 防晒皮肤衣',
        '🎏 防晒袖套',
        '🦺 分体雨衣',
        '🥊 滑雪手套',
        '🪃 折叠晾衣架',
        '🧼 洗衣粉',
        '👔 气筒 充气宝',
        '🛞 补胎工具',
        '💧 润滑油',
        '🔦 前灯 💡 尾灯',
        '🩳 骑行裤',
      ],
    },
  ];
}

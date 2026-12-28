/// 比赛参赛记录（本地 JSON 存于 GetStorage，可随云同步）。
///
/// 字段来自用户提供的《马拉松参赛记录》表格：
/// - [no] 对应表格 ID，是参加的第几次比赛，列表按它升序排序；
/// - [event] 比赛项目（单选）；
/// - [province] / [city] 省份、城市（单选）；
/// - [raceTypes] 由表格「赛事级别」改为「赛事类型」（多选）；
/// - [rank] 当前成绩在当前项目的排名；
/// - [finishers] 当前项目完赛人数，[eventTotal] 当前项目人数，[total] 比赛总人数。
class RaceRecord {
  RaceRecord({
    required this.id,
    required this.no,
    required this.name,
    this.date = '',
    this.startTime = '',
    this.event = '',
    this.bib = '',
    this.finishTime = '',
    this.rank,
    this.finishers,
    this.eventTotal,
    this.total,
    this.fullCount,
    this.note = '',
    this.shoes = '',
    this.province = '',
    this.city = '',
    this.start = '',
    this.finish = '',
    this.hotel = '',
    this.packet = '',
    List<String> raceTypes = const [],
  }) : raceTypes = List<String>.from(raceTypes);

  /// 记录唯一 id（云端同步主键，不随「第几次比赛」变化）
  final String id;

  /// 参加的第几次比赛（表格 ID），列表按它升序排列
  final int no;

  /// 赛事名称
  final String name;

  /// 比赛日期 yyyy-MM-dd
  final String date;

  /// 起跑时间 HH:mm（可为空）
  final String startTime;

  /// 比赛项目（单选，如 全马 / 半马 / 50公里）
  final String event;

  /// 参赛号
  final String bib;

  /// 完赛成绩（如 3:45:27，可为空）
  final String finishTime;

  /// 排名：当前成绩在当前项目的排名
  final int? rank;

  /// 当前项目完赛人数
  final int? finishers;

  /// 当前项目人数（该项目的参赛总人数）
  final int? eventTotal;

  /// 比赛总人数（整场赛事的总人数）
  final int? total;

  /// 全马个数
  final int? fullCount;

  /// 备注
  final String note;

  /// 跑鞋
  final String shoes;

  /// 省份（单选）
  final String province;

  /// 城市（单选）
  final String city;

  /// 起点
  final String start;

  /// 终点
  final String finish;

  /// 酒店
  final String hotel;

  /// 领物点
  final String packet;

  /// 赛事类型（原表格「赛事级别」，多选，如 金标 / 省会 / 越野跑）
  final List<String> raceTypes;

  static int? _intOrNull(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final s = value.toString().trim().replaceAll(',', '');
    if (s.isEmpty) return null;
    return int.tryParse(s) ?? double.tryParse(s)?.round();
  }

  static List<String> _stringList(dynamic raw) {
    final out = <String>[];
    if (raw is List) {
      for (final e in raw) {
        final s = e.toString().trim();
        if (s.isNotEmpty && !out.contains(s)) out.add(s);
      }
    } else if (raw is String) {
      for (final part in raw.split(RegExp(r'[,，]'))) {
        final s = part.trim();
        if (s.isNotEmpty && !out.contains(s)) out.add(s);
      }
    }
    return out;
  }

  factory RaceRecord.fromJson(Map<String, dynamic> json) {
    return RaceRecord(
      id: (json['id'] ?? '').toString(),
      no: _intOrNull(json['no']) ?? 0,
      name: (json['name'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      startTime: (json['startTime'] ?? '').toString(),
      event: (json['event'] ?? '').toString(),
      bib: (json['bib'] ?? '').toString(),
      finishTime: (json['finishTime'] ?? '').toString(),
      rank: _intOrNull(json['rank']),
      finishers: _intOrNull(json['finishers']),
      eventTotal: _intOrNull(json['eventTotal']),
      total: _intOrNull(json['total']),
      fullCount: _intOrNull(json['fullCount']),
      note: (json['note'] ?? '').toString(),
      shoes: (json['shoes'] ?? '').toString(),
      province: (json['province'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      start: (json['start'] ?? '').toString(),
      finish: (json['finish'] ?? '').toString(),
      hotel: (json['hotel'] ?? '').toString(),
      packet: (json['packet'] ?? '').toString(),
      raceTypes: _stringList(json['raceTypes']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'no': no,
        'name': name,
        'date': date,
        'startTime': startTime,
        'event': event,
        'bib': bib,
        'finishTime': finishTime,
        'rank': rank,
        'finishers': finishers,
        'eventTotal': eventTotal,
        'total': total,
        'fullCount': fullCount,
        'note': note,
        'shoes': shoes,
        'province': province,
        'city': city,
        'start': start,
        'finish': finish,
        'hotel': hotel,
        'packet': packet,
        'raceTypes': raceTypes,
      };

  /// 计算完赛比例时用的分母：
  /// 当前项目完赛人数 → 当前项目人数（项目总人数）→ 比赛总人数。
  int? get ratioDenominator {
    if (finishers != null && finishers! > 0) return finishers;
    if (eventTotal != null && eventTotal! > 0) return eventTotal;
    if (total != null && total! > 0) return total;
    return null;
  }

  /// 分母对应的字段名称（用于详情 / 编辑页展示计算口径）。
  String get ratioBasisLabel {
    if (finishers != null && finishers! > 0) return '完赛人数';
    if (eventTotal != null && eventTotal! > 0) return '项目人数';
    if (total != null && total! > 0) return '总人数';
    return '';
  }

  /// 完赛比例：当前排名 ÷ 当前项目完赛人数；没有完赛人数时依次退到
  /// 项目人数、比赛总人数。缺少排名或人数时返回 null。
  double? get finishRatio {
    final r = rank;
    final d = ratioDenominator;
    if (r == null || r < 0 || d == null) return null;
    return r / d;
  }

  /// 完赛比例百分比（四舍五入到整数，与表格「比例」列一致）。
  int? get finishPercent {
    final ratio = finishRatio;
    if (ratio == null) return null;
    return (ratio * 100).round();
  }

  /// 展示用文案：49%；无法计算时为 --。
  String get finishPercentText {
    final p = finishPercent;
    return p == null ? '--' : '$p%';
  }

  /// 比赛日期展示：2026年10月25日（解析失败时原样返回）。
  String get dateLabel {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    return '${d.year}年${d.month}月${d.day}日';
  }

  /// 列表用短日期：2026.10.25。
  String get dateShortLabel {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    return '${d.year}.${_two(d.month)}.${_two(d.day)}';
  }

  /// 日期 + 起跑时间（未设置时间时只显示日期）。
  String get dateTimeLabel =>
      startTime.trim().isEmpty ? dateLabel : '$dateLabel ${startTime.trim()}';

  static String _two(int n) => n < 10 ? '0$n' : '$n';
}

// ───────────────────────────── 单选 / 多选选项 ─────────────────────────────

/// 比赛项目（单选）：表格已有的 11 种项目 + 常见补充项。
const List<String> raceProjectOptions = [
  '全马',
  '半马',
  '10公里',
  '5公里',
  '健康跑',
  '20公里',
  '30公里',
  '33公里',
  '39公里',
  '50公里',
  '100公里',
  '骑跑两项',
  '铁人三项',
  '越野跑',
  '其他',
];

/// 赛事类型（多选）：原表格「赛事级别」列出现过的取值。
const List<String> raceTypeOptions = [
  '白金',
  '金标',
  'A1',
  '标牌',
  '省会',
  '越野跑',
  '铁人三项',
];

/// 省份（单选）：34 个省级行政区。
const List<String> raceProvinceOptions = [
  '北京市',
  '天津市',
  '河北省',
  '山西省',
  '内蒙古自治区',
  '辽宁省',
  '吉林省',
  '黑龙江省',
  '上海市',
  '江苏省',
  '浙江省',
  '安徽省',
  '福建省',
  '江西省',
  '山东省',
  '河南省',
  '湖北省',
  '湖南省',
  '广东省',
  '广西壮族自治区',
  '海南省',
  '重庆市',
  '四川省',
  '贵州省',
  '云南省',
  '西藏自治区',
  '陕西省',
  '甘肃省',
  '青海省',
  '宁夏回族自治区',
  '新疆维吾尔自治区',
  '台湾省',
  '香港特别行政区',
  '澳门特别行政区',
];

/// 省份 → 城市（单选城市候选项，地级市为主，含表格里出现过的省直辖 / 县级市）。
const Map<String, List<String>> raceProvinceCities = {
  '北京市': ['北京市'],
  '天津市': ['天津市'],
  '河北省': [
    '石家庄市', '唐山市', '秦皇岛市', '邯郸市', '邢台市', '保定市', '张家口市', '承德市', '沧州市', '廊坊市', '衡水市',
  ],
  '山西省': [
    '太原市', '大同市', '阳泉市', '长治市', '晋城市', '朔州市', '晋中市', '运城市', '忻州市', '临汾市', '吕梁市',
  ],
  '内蒙古自治区': [
    '呼和浩特市', '包头市', '乌海市', '赤峰市', '通辽市', '鄂尔多斯市', '呼伦贝尔市', '巴彦淖尔市', '乌兰察布市',
    '兴安盟', '锡林郭勒盟', '阿拉善盟',
  ],
  '辽宁省': [
    '沈阳市', '大连市', '鞍山市', '抚顺市', '本溪市', '丹东市', '锦州市', '营口市', '阜新市', '辽阳市', '盘锦市',
    '铁岭市', '朝阳市', '葫芦岛市',
  ],
  '吉林省': [
    '长春市', '吉林市', '四平市', '辽源市', '通化市', '白山市', '松原市', '白城市', '延边朝鲜族自治州',
  ],
  '黑龙江省': [
    '哈尔滨市', '齐齐哈尔市', '鸡西市', '鹤岗市', '双鸭山市', '大庆市', '伊春市', '佳木斯市', '七台河市', '牡丹江市',
    '黑河市', '绥化市', '大兴安岭地区',
  ],
  '上海市': ['上海市'],
  '江苏省': [
    '南京市', '无锡市', '徐州市', '常州市', '苏州市', '南通市', '连云港市', '淮安市', '盐城市', '扬州市', '镇江市',
    '泰州市', '宿迁市',
  ],
  '浙江省': [
    '杭州市', '宁波市', '温州市', '嘉兴市', '湖州市', '绍兴市', '金华市', '衢州市', '舟山市', '台州市', '丽水市',
  ],
  '安徽省': [
    '合肥市', '芜湖市', '蚌埠市', '淮南市', '马鞍山市', '淮北市', '铜陵市', '安庆市', '黄山市', '滁州市', '阜阳市',
    '宿州市', '六安市', '亳州市', '池州市', '宣城市',
  ],
  '福建省': [
    '福州市', '厦门市', '莆田市', '三明市', '泉州市', '漳州市', '南平市', '龙岩市', '宁德市',
  ],
  '江西省': [
    '南昌市', '景德镇市', '萍乡市', '九江市', '新余市', '鹰潭市', '赣州市', '吉安市', '宜春市', '抚州市', '上饶市',
  ],
  '山东省': [
    '济南市', '青岛市', '淄博市', '枣庄市', '东营市', '烟台市', '潍坊市', '济宁市', '泰安市', '威海市', '日照市',
    '临沂市', '德州市', '聊城市', '滨州市', '菏泽市',
  ],
  '河南省': [
    '郑州市', '开封市', '洛阳市', '平顶山市', '安阳市', '鹤壁市', '新乡市', '焦作市', '濮阳市', '许昌市', '漯河市',
    '三门峡市', '南阳市', '商丘市', '信阳市', '周口市', '驻马店市', '济源市', '登封市',
  ],
  '湖北省': [
    '武汉市', '黄石市', '十堰市', '宜昌市', '襄阳市', '鄂州市', '荆门市', '孝感市', '荆州市', '黄冈市', '咸宁市',
    '随州市', '恩施土家族苗族自治州', '仙桃市', '潜江市', '天门市', '神农架林区',
  ],
  '湖南省': [
    '长沙市', '株洲市', '湘潭市', '衡阳市', '邵阳市', '岳阳市', '常德市', '张家界市', '益阳市', '郴州市', '永州市',
    '怀化市', '娄底市', '湘西土家族苗族自治州',
  ],
  '广东省': [
    '广州市', '韶关市', '深圳市', '珠海市', '汕头市', '佛山市', '江门市', '湛江市', '茂名市', '肇庆市', '惠州市',
    '梅州市', '汕尾市', '河源市', '阳江市', '清远市', '东莞市', '中山市', '潮州市', '揭阳市', '云浮市',
  ],
  '广西壮族自治区': [
    '南宁市', '柳州市', '桂林市', '梧州市', '北海市', '防城港市', '钦州市', '贵港市', '玉林市', '百色市', '贺州市',
    '河池市', '来宾市', '崇左市',
  ],
  '海南省': [
    '海口市', '三亚市', '三沙市', '儋州市', '五指山市', '琼海市', '文昌市', '万宁市', '东方市', '定安县', '屯昌县',
    '澄迈县', '临高县', '白沙黎族自治县', '昌江黎族自治县', '乐东黎族自治县', '陵水黎族自治县', '保亭黎族苗族自治县',
    '琼中黎族苗族自治县',
  ],
  '重庆市': ['重庆市'],
  '四川省': [
    '成都市', '自贡市', '攀枝花市', '泸州市', '德阳市', '绵阳市', '广元市', '遂宁市', '内江市', '乐山市', '南充市',
    '眉山市', '宜宾市', '广安市', '达州市', '雅安市', '巴中市', '资阳市', '阿坝藏族羌族自治州',
    '甘孜藏族自治州', '凉山彝族自治州',
  ],
  '贵州省': [
    '贵阳市', '六盘水市', '遵义市', '安顺市', '毕节市', '铜仁市', '黔西南布依族苗族自治州',
    '黔东南苗族侗族自治州', '黔南布依族苗族自治州',
  ],
  '云南省': [
    '昆明市', '曲靖市', '玉溪市', '保山市', '昭通市', '丽江市', '普洱市', '临沧市', '楚雄彝族自治州',
    '红河哈尼族彝族自治州', '文山壮族苗族自治州', '西双版纳傣族自治州', '大理白族自治州', '德宏傣族景颇族自治州',
    '怒江傈僳族自治州', '迪庆藏族自治州',
  ],
  '西藏自治区': ['拉萨市', '日喀则市', '昌都市', '林芝市', '山南市', '那曲市', '阿里地区'],
  '陕西省': [
    '西安市', '铜川市', '宝鸡市', '咸阳市', '渭南市', '延安市', '汉中市', '榆林市', '安康市', '商洛市',
  ],
  '甘肃省': [
    '兰州市', '嘉峪关市', '金昌市', '白银市', '天水市', '武威市', '张掖市', '平凉市', '酒泉市', '庆阳市', '定西市',
    '陇南市', '临夏回族自治州', '甘南藏族自治州',
  ],
  '青海省': [
    '西宁市', '海东市', '海北藏族自治州', '黄南藏族自治州', '海南藏族自治州', '果洛藏族自治州', '玉树藏族自治州',
    '海西蒙古族藏族自治州',
  ],
  '宁夏回族自治区': ['银川市', '石嘴山市', '吴忠市', '固原市', '中卫市'],
  '新疆维吾尔自治区': [
    '乌鲁木齐市', '克拉玛依市', '吐鲁番市', '哈密市', '昌吉回族自治州', '博尔塔拉蒙古自治州',
    '巴音郭楞蒙古自治州', '阿克苏地区', '克孜勒苏柯尔克孜自治州', '喀什地区', '和田地区', '伊犁哈萨克自治州',
    '塔城地区', '阿勒泰地区', '石河子市', '阿拉尔市', '图木舒克市', '五家渠市', '北屯市', '铁门关市', '双河市',
    '可克达拉市', '昆玉市', '胡杨河市',
  ],
  '台湾省': ['台北市', '新北市', '桃园市', '台中市', '台南市', '高雄市', '基隆市', '新竹市', '嘉义市'],
  '香港特别行政区': ['香港'],
  '澳门特别行政区': ['澳门'],
};
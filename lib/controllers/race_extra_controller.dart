import 'package:cabbbage/models/marathon.dart';
import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// 管理马拉松扩展信息（按赛事 id 映射）。
class RaceExtraController extends GetxController {
  final GetStorage _box = GetStorage();
  static const String _key = 'race_extras';

  final RxMap<int, RaceExtra> extras = <int, RaceExtra>{}.obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 重新从 GetStorage 读取（云端同步写回本地后调用）
  void reload() {
    _load();
  }

  void _load() {
    final raw = _box.read(_key);
    final map = <int, RaceExtra>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        final id = int.tryParse(key.toString());
        if (id != null && value is Map) {
          map[id] = RaceExtra.fromJson(Map<String, dynamic>.from(value));
        }
      });
    }
    extras.assignAll(map);
  }

  void _persist() {
    final data = <String, dynamic>{};
    extras.forEach((key, value) {
      data['$key'] = value.toJson();
    });
    _box.write(_key, data);
    notifyCloudLocalChanged();
  }

  RaceExtra extraOf(int id) {
    return extras[id] ??
        RaceExtra(events: '', raceStatus: '未开始', lotteryDate: '', lotteryTime: '');
  }

  /// 结合旧数据推导后的有效扩展信息（status 为空时由 isChosen 推断）。
  RaceExtra effectiveExtra(Marathon m) {
    final saved = extras[m.id];
    if (saved != null) {
      final s = saved.raceStatus.trim();
      final status = s.isEmpty ? statusFromChosen(m.isChosen) : s;
      return RaceExtra(
        events: saved.events,
        raceStatus: status,
        lotteryDate: saved.lotteryDate,
        lotteryTime: saved.lotteryTime,
        signupDeadlineDate: saved.signupDeadlineDate,
        signupDeadlineTime: saved.signupDeadlineTime,
      );
    }
    return RaceExtra(
      events: '',
      raceStatus: statusFromChosen(m.isChosen),
      lotteryDate: '',
      lotteryTime: '',
    );
  }

  String statusOf(Marathon m) => effectiveExtra(m).raceStatus;

  void saveExtra(int id, RaceExtra extra) {
    final next = Map<int, RaceExtra>.from(extras);
    next[id] = extra;
    extras.assignAll(next);
    _persist();
  }

  void removeExtra(int id) {
    final next = Map<int, RaceExtra>.from(extras);
    next.remove(id);
    extras.assignAll(next);
    _persist();
  }
}

import 'dart:convert';

import 'package:cabbbage/services/cloud/cloud_models.dart';
import 'package:cabbbage/services/cloud/cloud_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

CloudChange _change(String id, {int dataBytes = 10}) {
  return CloudChange(
    collection: 'notes',
    id: id,
    data: {'text': 'x' * dataBytes},
    updatedAt: 1,
  );
}

void main() {
  group('云同步推送分批', () {
    test('按条数上限分批，且会从队列中移除已取出的条目', () {
      final queue = List.generate(50, (i) => _change('id-$i'));
      final batch = CloudSyncService.planPushBatch(
        queue,
        maxCount: 20,
        maxBodyBytes: 900 * 1024,
      );
      expect(batch.length, 20);
      expect(queue.length, 30);
      expect(batch.first.id, 'id-0');
      expect(queue.first.id, 'id-20');
    });

    test('按请求体字节数上限提前截断，避免超过 Worker 1MB 限制', () {
      // 每条约 10KB，上限 25KB（扣除 128 字节外层开销后最多放入 2 条）
      final queue = List.generate(5, (i) => _change('id-$i', dataBytes: 10 * 1024));
      final batch = CloudSyncService.planPushBatch(
        queue,
        maxCount: 20,
        maxBodyBytes: 25 * 1024,
      );
      expect(batch.length, 2);
      final bytes = utf8.encode(jsonEncode(batch.map((e) => e.toJson()).toList())).length;
      expect(bytes, lessThan(25 * 1024));
      expect(queue.length, 3);
    });

    test('单条记录即使超过字节上限也会被取出，不会卡住后续队列', () {
      final queue = [_change('big', dataBytes: 50 * 1024), _change('small')];
      final batch = CloudSyncService.planPushBatch(
        queue,
        maxCount: 20,
        maxBodyBytes: 10 * 1024,
      );
      expect(batch.length, 1);
      expect(batch.first.id, 'big');
      expect(queue.length, 1);
    });
  });

  group('云同步拉取应用', () {
    CloudChange drink(String id, List<String> hosts,
        {int seq = 0, String collection = 'drink_records'}) {
      return CloudChange(
        collection: collection,
        id: id,
        data: {'id': id, 'hosts': hosts},
        updatedAt: 1,
        seq: seq,
      );
    }

    bool Function(CloudChange) matchesByShadow(
        Map<String, Map<String, dynamic>> shadow) {
      return (CloudChange c) {
        final expected = shadow['${c.collection}|${c.id}'];
        if (expected == null) return false;
        return jsonEncode(expected) == jsonEncode(c.data);
      };
    }

    test('同一记录同页出现旧版本回声与刚推送的新版本时，不应用旧版本覆盖新数据', () {
      final changes = [
        drink('r1', ['张三'], seq: 10), // 旧版本回声
        drink('r1', ['张三', '李四'], seq: 12), // 本次刚推送的新版本回声
      ];
      final toApply = CloudSyncService.planRemoteApply(
        changes: changes,
        conflicts: const [],
        matchesShadow: matchesByShadow({
          'drink_records|r1': {'id': 'r1', 'hosts': ['张三', '李四']},
        }),
      );
      expect(toApply, isEmpty);
    });

    test('其它设备更新到更新的版本时应用最新一条，忽略同页旧版本', () {
      final changes = [
        drink('r1', ['张三'], seq: 10),
        drink('r1', ['张三', '王五'], seq: 15),
      ];
      final toApply = CloudSyncService.planRemoteApply(
        changes: changes,
        conflicts: const [],
        matchesShadow: matchesByShadow({
          'drink_records|r1': {'id': 'r1', 'hosts': ['张三']},
        }),
      );
      expect(toApply.length, 1);
      expect(toApply.single.seq, 15);
      expect(toApply.single.data['hosts'], ['张三', '王五']);
    });

    test('同 seq 时冲突（服务端当前版本）优先，不被拉取的旧回声覆盖', () {
      final changes = [drink('r1', ['张三'], seq: 5)];
      final conflicts = [drink('r1', ['张三', '李四'], seq: 5)];
      final toApply = CloudSyncService.planRemoteApply(
        changes: changes,
        conflicts: conflicts,
        matchesShadow: (_) => false,
      );
      expect(toApply.length, 1);
      expect(toApply.single.data['hosts'], ['张三', '李四']);
    });
  });
}

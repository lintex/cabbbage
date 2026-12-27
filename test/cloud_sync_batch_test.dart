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
}

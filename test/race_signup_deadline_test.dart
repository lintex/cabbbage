import 'package:cabbbage/models/race_extra.dart';
import 'package:cabbbage/pages/raceAssistantPage/race_style.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('报名截止时间', () {
    test('RaceExtra 序列化保留报名截止日期与时间', () {
      final ex = RaceExtra(
        events: '马拉松',
        raceStatus: '报名中',
        signupDeadlineDate: '2027-01-03',
        signupDeadlineTime: '18:00',
      );
      final back = RaceExtra.fromJson(ex.toJson());
      expect(back.signupDeadlineDate, '2027-01-03');
      expect(back.signupDeadlineTime, '18:00');
      expect(back.events, '马拉松');
      expect(back.raceStatus, '报名中');
    });

    test('未填写截止日期时不显示提示与文案', () {
      final ex = RaceExtra();
      expect(raceSignupDeadlineText(ex), '');
      expect(raceSignupDeadlineHint(ex), '');
      expect(raceSignupClosed(ex), isFalse);
    });

    test('按日期计算距报名截止天数与截止判断', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      String ymd(DateTime d) => Tools.fmtYMD(d);

      final future = today.add(const Duration(days: 5));
      final exFuture = RaceExtra(
        signupDeadlineDate: ymd(future),
        signupDeadlineTime: '23:59',
      );
      expect(raceSignupDeadlineHint(exFuture), '距报名截止 5 天');
      expect(raceSignupClosed(exFuture), isFalse);

      final exToday = RaceExtra(
        signupDeadlineDate: ymd(today),
        signupDeadlineTime: '23:59',
      );
      expect(raceSignupDeadlineHint(exToday), '今天报名截止');
      expect(raceSignupClosed(exToday), isFalse);

      final past = today.subtract(const Duration(days: 1));
      final exPast = RaceExtra(
        signupDeadlineDate: ymd(past),
        signupDeadlineTime: '18:00',
      );
      expect(raceSignupDeadlineHint(exPast), '报名已截止');
      expect(raceSignupClosed(exPast), isTrue);
    });

    test('截止文案拼接日期与时间', () {
      final ex = RaceExtra(
        signupDeadlineDate: '2027-01-03',
        signupDeadlineTime: '18:00',
      );
      expect(raceSignupDeadlineText(ex), '2027-01-03 18:00');
      final exNoTime = RaceExtra(signupDeadlineDate: '2027-01-03');
      expect(raceSignupDeadlineText(exNoTime), '2027-01-03');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xaut_app/models/exam.dart';
import 'package:xaut_app/providers/exams_provider.dart';
import 'package:xaut_app/services/app_crypto_service.dart';

ExamItem _makeExam({
  required String courseName,
  required String examTime,
  String room = '曲江10-101',
  String campus = '曲江校区',
  String batch = '期末考试',
  String courseCode = 'CS101',
  String teacher = '任课教师',
}) {
  return ExamItem(
    campus: campus,
    batch: batch,
    courseCode: courseCode,
    courseName: courseName,
    teacher: teacher,
    examTime: examTime,
    room: room,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppCryptoService.allowInMemoryTestKey = true;
  });

  group('ExamsProvider Smart Sorting & Countdown Tests', () {
    final fixedNow = DateTime(2026, 11, 10, 10, 0, 0); // 2026-11-10 10:00

    test('ExamItem evaluateStatus categorizes exam times accurately', () {
      // 1. 正在考试中: 2026-11-10 09:30 ~ 11:30
      final ongoingExam = _makeExam(
        courseName: '操作系统',
        examTime: '2026-11-10 09:30~11:30',
        room: '曲江10-101',
      );
      final statusOngoing = ongoingExam.evaluateStatus(fixedNow);
      expect(statusOngoing.status, equals(ExamStatus.ongoing));
      expect(statusOngoing.badgeText, equals('考试中'));

      // 2. 今天下午考试: 2026-11-10 14:00 ~ 16:00
      final todayExam = _makeExam(
        courseName: '计算机网络',
        examTime: '2026-11-10 14:00~16:00',
        room: '曲江10-102',
      );
      final statusToday = todayExam.evaluateStatus(fixedNow);
      expect(statusToday.status, equals(ExamStatus.today));
      expect(statusToday.badgeText, equals('今天'));

      // 3. 明天考试: 2026-11-11 08:30 ~ 10:30
      final tomorrowExam = _makeExam(
        courseName: '数据库系统',
        examTime: '2026-11-11 08:30~10:30',
        room: '曲江10-103',
      );
      final statusTomorrow = tomorrowExam.evaluateStatus(fixedNow);
      expect(statusTomorrow.status, equals(ExamStatus.tomorrow));
      expect(statusTomorrow.badgeText, equals('明天'));

      // 4. 4天后考试: 2026-11-14 14:00 ~ 16:00
      final upcomingExam = _makeExam(
        courseName: '编译原理',
        examTime: '2026-11-14 14:00~16:00',
        room: '曲江10-104',
      );
      final statusUpcoming = upcomingExam.evaluateStatus(fixedNow);
      expect(statusUpcoming.status, equals(ExamStatus.upcoming));
      expect(statusUpcoming.badgeText, equals('还有 4 天'));

      // 5. 昨天已考完: 2026-11-09 14:00 ~ 16:00
      final finishedExam = _makeExam(
        courseName: '线性代数',
        examTime: '2026-11-09 14:00~16:00',
        room: '曲江10-105',
      );
      final statusFinished = finishedExam.evaluateStatus(fixedNow);
      expect(statusFinished.status, equals(ExamStatus.finished));
      expect(statusFinished.badgeText, equals('已结束'));

      // 6. 待定考试: 时间为空或无效
      final unscheduledExam = _makeExam(
        courseName: '软件工程综合实训',
        examTime: '时间待定',
        room: '待定',
      );
      final statusUnscheduled = unscheduledExam.evaluateStatus(fixedNow);
      expect(statusUnscheduled.status, equals(ExamStatus.unscheduled));
      expect(statusUnscheduled.badgeText, equals('时间待定'));
    });

    test('sortExams orders upcoming first (ascending), unscheduled middle, finished bottom', () {
      final list = [
        _makeExam(courseName: '已考完科目', examTime: '2026-11-05 14:00~16:00'),
        _makeExam(courseName: '大后天考试', examTime: '2026-11-13 08:30~10:30'),
        _makeExam(courseName: '今天下午考试', examTime: '2026-11-10 14:00~16:00'),
        _makeExam(courseName: '时间待定科目', examTime: '时间待定'),
        _makeExam(courseName: '明天考试', examTime: '2026-11-11 08:30~10:30'),
      ];

      final sorted = ExamsProvider.sortExams(list, fixedNow);

      expect(sorted[0].courseName, equals('今天下午考试'));
      expect(sorted[1].courseName, equals('明天考试'));
      expect(sorted[2].courseName, equals('大后天考试'));
      expect(sorted[3].courseName, equals('时间待定科目'));
      expect(sorted[4].courseName, equals('已考完科目'));
    });

    test('ExamsProvider correctly computes upcomingCount with injected nowProvider', () async {
      final provider = ExamsProvider(nowProvider: () => fixedNow);

      // 注入 3 门考试：1 门今天，1 门大后天，1 门已结束
      final sampleExams = [
        _makeExam(courseName: '考试A', examTime: '2026-11-10 14:00~16:00'),
        _makeExam(courseName: '考试B', examTime: '2026-11-13 08:30~10:30'),
        _makeExam(courseName: '考试C', examTime: '2026-11-01 14:00~16:00'),
      ];

      await provider.updateExams(sampleExams);

      expect(provider.upcomingCount, equals(2));
      expect(provider.exams.first.courseName, equals('考试A'));
      expect(provider.exams.last.courseName, equals('考试C'));
    });

    test('ExamItem tryParseTime & evaluateStatus handle cross-midnight exam accurately', () {
      final overnightExam = _makeExam(
        courseName: '计算机系统实验(跨夜)',
        examTime: '2026-11-20 22:00~01:00',
      );

      final parsed = overnightExam.parseTimeRange();
      expect(parsed.start, equals(DateTime(2026, 11, 20, 22, 0)));
      expect(parsed.end, equals(DateTime(2026, 11, 21, 1, 0)));

      // 次日凌晨 00:30 仍应判定为“考试中”
      final statusAtMidnight =
          overnightExam.evaluateStatus(DateTime(2026, 11, 21, 0, 30));
      expect(statusAtMidnight.status, equals(ExamStatus.ongoing));
      expect(statusAtMidnight.badgeText, equals('考试中'));

      // 次日 01:05 之后判定为“已结束”
      final statusAfterEnd =
          overnightExam.evaluateStatus(DateTime(2026, 11, 21, 1, 5));
      expect(statusAfterEnd.status, equals(ExamStatus.finished));
      expect(statusAfterEnd.badgeText, equals('已结束'));
    });

    test('ExamsProvider caches sorted exams & upcomingCount per second bucket and invalidates on update/time change', () async {
      DateTime currentNow = DateTime(2026, 11, 10, 9, 59, 59, 100);
      final provider = ExamsProvider(nowProvider: () => currentNow);
      expect(provider.hasExams, isFalse);

      await provider.updateExams([
        _makeExam(courseName: '考试B', examTime: '2026-11-10 10:30~12:00'),
        _makeExam(courseName: '考试A', examTime: '2026-11-10 08:30~10:00'),
      ]);
      expect(provider.hasExams, isTrue);

      // 同一秒桶内重复读取命中只读缓存实例
      final firstRead = provider.exams;
      final firstCount = provider.upcomingCount;
      currentNow = DateTime(2026, 11, 10, 9, 59, 59, 900);
      final secondRead = provider.exams;
      expect(identical(firstRead, secondRead), isTrue);
      expect(firstCount, equals(2));
      expect(() => firstRead.clear(), throwsUnsupportedError);

      // 时间跨入下一秒后（10:00:01，考试A已结束）缓存自动失效重算
      currentNow = DateTime(2026, 11, 10, 10, 0, 1, 0);
      final afterSecondTick = provider.exams;
      expect(identical(firstRead, afterSecondTick), isFalse);
      expect(provider.upcomingCount, equals(1));
      expect(afterSecondTick.first.courseName, equals('考试B'));

      // updateExams 与 refreshCountdown 主动清空缓存
      await provider.updateExams([
        _makeExam(courseName: '新考试', examTime: '2026-11-15 09:00~11:00'),
      ]);
      final afterUpdate = provider.exams;
      expect(identical(afterSecondTick, afterUpdate), isFalse);
      expect(afterUpdate.single.courseName, equals('新考试'));

      provider.refreshCountdown();
      final afterRefresh = provider.exams;
      expect(identical(afterUpdate, afterRefresh), isFalse);

      // resetInMemoryAfterCorruptReset 清空缓存与 hasExams
      provider.resetInMemoryAfterCorruptReset();
      expect(provider.hasExams, isFalse);
      expect(provider.exams, isEmpty);
      expect(provider.upcomingCount, equals(0));
    });
  });
}

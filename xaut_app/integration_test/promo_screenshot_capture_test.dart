import 'dart:io' show Platform;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xaut_app/main.dart' show XautApp;
import 'package:xaut_app/models/course.dart';
import 'package:xaut_app/models/exam.dart';
import 'package:xaut_app/models/grade.dart';
import 'package:xaut_app/providers/appearance_provider.dart';
import 'package:xaut_app/providers/exams_provider.dart';
import 'package:xaut_app/providers/grades_provider.dart';
import 'package:xaut_app/providers/schedule_provider.dart';
import 'package:xaut_app/screens/exams_screen.dart';
import 'package:xaut_app/screens/grades_screen.dart';
import 'package:xaut_app/screens/home_screen.dart';
import 'package:xaut_app/services/app_crypto_service.dart';
import 'package:xaut_app/services/legal_service.dart';
import 'package:xaut_app/widgets/app_settings_sheet.dart';
import 'package:xaut_app/widgets/schedule/weekday_header.dart';

const String _legalVersionKey = 'jinhua_legal_terms_version';
const String _promoSemester = '2026-2027-1';
const int _promoCurrentWeek = 12;

Future<void> _pumpFrames(
  WidgetTester tester, {
  int count = 10,
  Duration step = const Duration(milliseconds: 50),
}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() predicate, {
  int maxPumps = 120,
  Duration step = const Duration(milliseconds: 50),
  String description = 'condition',
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(step);
    if (predicate()) return;
  }
  fail('Timed out waiting for $description');
}

void _hideSnackBars(WidgetTester tester) {
  final homeElements = find.byType(HomeScreen).evaluate();
  if (homeElements.isNotEmpty) {
    final messenger = ScaffoldMessenger.maybeOf(homeElements.first);
    messenger?.hideCurrentSnackBar();
    messenger?.removeCurrentSnackBar();
  }
}

Future<void> _openSettingsSheet(WidgetTester tester) async {
  final moreBtn = find.byTooltip('更多操作').first;
  expect(moreBtn, findsOneWidget);
  await tester.tap(moreBtn);
  await _pumpFrames(tester, count: 10, step: const Duration(milliseconds: 60));

  final settingsEntry = find.text('设置与关于').last;
  expect(settingsEntry, findsOneWidget);
  await tester.tap(settingsEntry);
  await _pumpUntil(
    tester,
    () => find.byType(AppSettingsSheet).evaluate().isNotEmpty,
    description: 'AppSettingsSheet to open',
  );
  await _pumpFrames(tester, count: 12);
}

List<Course> _buildPromoCourses() {
  const weeksAll = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
  return const [
    Course(
      name: '高等数学(上)',
      teacher: '张教授',
      room: '曲江校区 教10-302',
      day: 1,
      startSection: 1,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[01-02节]',
    ),
    Course(
      name: '电路基础',
      teacher: '李老师',
      room: '金花校区 教3-205',
      day: 1,
      startSection: 7,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[07-08节]',
    ),
    Course(
      name: '大学物理(下)',
      teacher: '王教授',
      room: '曲江校区 教6-104',
      day: 2,
      startSection: 3,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[03-04节]',
    ),
    Course(
      name: 'C语言程序设计',
      teacher: '陈老师',
      room: '曲江校区 综合楼机房304',
      day: 2,
      startSection: 7,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[07-08节]',
    ),
    Course(
      name: '工程力学A',
      teacher: '刘教授',
      room: '金花校区 教2-301',
      day: 3,
      startSection: 1,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[01-02节]',
    ),
    Course(
      name: '形势与政策3',
      teacher: '赵老师',
      room: '曲江校区 教10-101',
      day: 3,
      startSection: 11,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[11-12节]',
    ),
    Course(
      name: '概率论与数理统计',
      teacher: '周教授',
      room: '金花校区 教3-108',
      day: 4,
      startSection: 3,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[03-04节]',
    ),
    Course(
      name: '大学英语(三)',
      teacher: '孙老师',
      room: '曲江校区 教8-206',
      day: 5,
      startSection: 1,
      stepCount: 2,
      weeks: weeksAll,
      rawWeekStr: '1-16(周)[01-02节]',
    ),
  ];
}

List<GradeItem> _buildPromoGrades() {
  return const [
    GradeItem(
      semester: '2026-2027-1',
      courseCode: 'MATH2011',
      courseName: '高等数学(上)',
      score: '95',
      credit: 5.0,
      gpa: 5.0,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2026-2027-1',
      courseCode: 'PHYS2021',
      courseName: '大学物理(下)',
      score: '91',
      credit: 4.0,
      gpa: 4.6,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2026-2027-1',
      courseCode: 'ELEC2104',
      courseName: '电路基础',
      score: '88',
      credit: 4.0,
      gpa: 4.3,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2026-2027-1',
      courseCode: 'ENGL2003',
      courseName: '大学英语(三)',
      score: '86',
      credit: 3.0,
      gpa: 4.1,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2025-2026-2',
      courseCode: 'CSEN1032',
      courseName: 'C语言程序设计',
      score: '优',
      credit: 3.5,
      gpa: 4.5,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2025-2026-2',
      courseCode: 'MECH1108',
      courseName: '工程力学A',
      score: '84',
      credit: 3.5,
      gpa: 3.9,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2025-2026-2',
      courseCode: 'MATH1045',
      courseName: '概率论与数理统计',
      score: '82',
      credit: 3.0,
      gpa: 3.7,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2025-2026-2',
      courseCode: 'HIST1012',
      courseName: '工程伦理与规范',
      score: '良',
      credit: 2.0,
      gpa: 3.5,
      category: '选修',
      examType: '考查',
    ),
    GradeItem(
      semester: '2025-2026-1',
      courseCode: 'MATH1008',
      courseName: '线性代数',
      score: '89',
      credit: 2.5,
      gpa: 4.4,
      category: '必修',
      examType: '考试',
    ),
    GradeItem(
      semester: '2025-2026-1',
      courseCode: 'PRAC1001',
      courseName: '工程认知实践',
      score: '合格',
      credit: 1.5,
      gpa: 0.0,
      category: '必修',
      examType: '考查',
    ),
  ];
}

String _fmtDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

List<ExamItem> _buildPromoExams() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return [
    ExamItem(
      campus: '金花校区',
      batch: '第1批次',
      courseCode: 'ELEC2104',
      courseName: '电路基础',
      teacher: '李老师',
      examTime: '${_fmtDate(today)} 14:30~16:30',
      room: '教3-205',
    ),
    ExamItem(
      campus: '曲江校区',
      batch: '第1批次',
      courseCode: 'MATH2011',
      courseName: '高等数学(上)',
      teacher: '张教授',
      examTime: '${_fmtDate(today.add(const Duration(days: 1)))} 09:00~11:00',
      room: '教10-302',
    ),
    ExamItem(
      campus: '曲江校区',
      batch: '第2批次',
      courseCode: 'PHYS2021',
      courseName: '大学物理(下)',
      teacher: '王教授',
      examTime: '${_fmtDate(today.add(const Duration(days: 3)))} 14:30~16:30',
      room: '教6-104',
    ),
    ExamItem(
      campus: '金花校区',
      batch: '第2批次',
      courseCode: 'MECH1108',
      courseName: '工程力学A',
      teacher: '刘教授',
      examTime: '${_fmtDate(today.add(const Duration(days: 6)))} 09:00~11:00',
      room: '教2-301',
    ),
    ExamItem(
      campus: '曲江校区',
      batch: '第1批次',
      courseCode: 'ENGL2003',
      courseName: '大学英语(三)',
      teacher: '孙老师',
      examTime: '${_fmtDate(today.subtract(const Duration(days: 4)))} 09:00~11:00',
      room: '教8-206',
    ),
  ];
}

Future<void> _captureShot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  _hideSnackBars(tester);
  await _pumpFrames(tester, count: 10, step: const Duration(milliseconds: 50));
  await binding.takeScreenshot(name);
  await _pumpFrames(tester, count: 4, step: const Duration(milliseconds: 50));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture 6 promo screenshots with synthetic XAUT data', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString(_legalVersionKey, LegalService.currentVersion);
    await prefs.setString(
      AppearanceProvider.uiStyleKey,
      AppearanceProvider.encodeUiStyle(AppUiStyle.liquidGlass),
    );

    AppCryptoService.allowInMemoryTestKey = true;
    AppCryptoService.resetForTesting();
    AppCryptoService.allowInMemoryTestKey = true;
    LegalService.registerCustomLicenses();

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    try {
      await tester.pumpWidget(
        const XautApp(
          isLegalAccepted: true,
          initialReduceTransparency: false,
          initialUiStyle: AppUiStyle.liquidGlass,
          initialHasChosenUiStyle: true,
          initialHapticFeedbackEnabled: true,
        ),
      );

      await _pumpUntil(
        tester,
        () => find.byType(HomeScreen).evaluate().isNotEmpty,
        description: 'HomeScreen to mount',
      );

      final homeElement = tester.element(find.byType(HomeScreen));
      final scheduleProvider = homeElement.read<ScheduleProvider>();
      final gradesProvider = homeElement.read<GradesProvider>();
      final examsProvider = homeElement.read<ExamsProvider>();
      final appearanceProvider = homeElement.read<AppearanceProvider>();

      await _pumpUntil(
        tester,
        () =>
            !scheduleProvider.isLoading &&
            !gradesProvider.isLoading &&
            !examsProvider.isLoading,
        description: 'providers initial load',
      );

      await scheduleProvider.updateCourses(_buildPromoCourses());
      await scheduleProvider.calibrateFromCurrentWeek(
        _promoCurrentWeek,
        semester: _promoSemester,
      );
      await scheduleProvider.setAutoHideEmptyWeekend(true);
      await scheduleProvider.setOnlyCurrentWeek(true);
      await scheduleProvider.setCurrentWeek(_promoCurrentWeek);
      await gradesProvider.updateGrades(_buildPromoGrades());
      await examsProvider.updateExams(_buildPromoExams());
      await _pumpFrames(tester, count: 16, step: const Duration(milliseconds: 60));

      // Verify 5-column weekday header (empty Sat/Sun auto-collapsed).
      final headers =
          tester.widgetList<WeekdayHeader>(find.byType(WeekdayHeader)).toList();
      expect(headers, isNotEmpty);
      final currentHeader = headers.firstWhere(
        (h) => h.week == _promoCurrentWeek,
        orElse: () => headers.first,
      );
      expect(currentHeader.visibleDays, equals(const [1, 2, 3, 4, 5]));

      if (Platform.isAndroid) {
        await binding.convertFlutterSurfaceToImage();
        await _pumpFrames(tester, count: 12, step: const Duration(milliseconds: 60));
      }

      // 1. Light Liquid Glass 5-column schedule.
      await _captureShot(binding, tester, 'android_01_schedule_glass');

      // 2. Light Liquid Glass grades & dynamic GPA page.
      await tester.tap(find.text('成绩').last);
      await _pumpUntil(
        tester,
        () => find.byType(GradesScreen).evaluate().isNotEmpty,
        description: 'GradesScreen to appear',
      );
      expect(find.textContaining('绩点: -1'), findsNothing);
      await _pumpFrames(tester, count: 12, step: const Duration(milliseconds: 60));
      await _captureShot(binding, tester, 'android_02_grades_glass');

      // 3. Light Liquid Glass exams countdown page.
      await tester.tap(find.text('考试').last);
      await _pumpUntil(
        tester,
        () => find.byType(ExamsScreen).evaluate().isNotEmpty,
        description: 'ExamsScreen to appear',
      );
      expect(find.textContaining('座位号'), findsNothing);
      await _pumpFrames(tester, count: 12, step: const Duration(milliseconds: 60));
      await _captureShot(binding, tester, 'android_03_exams_glass');

      // 4. Settings & About layered bottom sheet over schedule page.
      await tester.tap(find.text('课表').last);
      await _pumpFrames(tester, count: 12, step: const Duration(milliseconds: 60));
      await _openSettingsSheet(tester);
      await _captureShot(binding, tester, 'android_04_settings_sheet');

      // 5. Close drawer & switch to Classic Material 3 schedule page.
      final sheetCtx = tester.element(find.byType(AppSettingsSheet));
      Navigator.of(sheetCtx).pop();
      await _pumpUntil(
        tester,
        () => find.byType(AppSettingsSheet).evaluate().isEmpty,
        description: 'AppSettingsSheet to close',
      );
      await appearanceProvider.setUiStyle(AppUiStyle.classicMaterial);
      await _pumpFrames(tester, count: 14, step: const Duration(milliseconds: 60));
      expect(appearanceProvider.isClassicUi, isTrue);
      await _captureShot(binding, tester, 'android_05_schedule_classic');

      // 6. Switch back to Liquid Glass + dark mode schedule page.
      await appearanceProvider.setUiStyle(AppUiStyle.liquidGlass);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await _pumpFrames(tester, count: 16, step: const Duration(milliseconds: 60));
      expect(appearanceProvider.isClassicUi, isFalse);
      await _captureShot(binding, tester, 'android_06_schedule_dark');
    } finally {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    }
  });
}

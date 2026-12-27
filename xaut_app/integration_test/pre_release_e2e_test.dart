// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'package:xaut_app/screens/legal_gate_screen.dart';
import 'package:xaut_app/services/app_crypto_service.dart';
import 'package:xaut_app/services/legal_service.dart';
import 'package:xaut_app/widgets/app_settings_sheet.dart';
import 'package:xaut_app/widgets/calendar_export_dialog.dart';
import 'package:xaut_app/widgets/diagnostics_dialog.dart';
import 'package:xaut_app/widgets/schedule/weekday_header.dart';
import 'package:xaut_app/widgets/ui_style_picker_dialog.dart';
import 'package:xaut_app/main.dart' show XautApp;

void _expectNoException(WidgetTester tester, String stage) {
  final err = tester.takeException();
  final detail = err is FlutterError
      ? err.diagnostics.map((d) => d.toStringDeep()).join('\n')
      : err?.toString();
  expect(err, isNull, reason: '[$stage] unexpected exception: $detail');
}

Future<void> _pumpFrames(
  WidgetTester tester, {
  int count = 6,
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

Future<void> _openMoreMenu(WidgetTester tester) async {
  final moreBtn = find.byTooltip('更多操作').first;
  expect(moreBtn, findsOneWidget);
  await tester.tap(moreBtn);
  await _pumpFrames(tester, count: 8, step: const Duration(milliseconds: 60));
}

Future<void> _openSettingsSheet(WidgetTester tester) async {
  await _openMoreMenu(tester);
  final settingsEntry = find.text('设置与关于').last;
  expect(settingsEntry, findsOneWidget);
  await tester.tap(settingsEntry);
  await _pumpUntil(
    tester,
    () => find.byType(AppSettingsSheet).evaluate().isNotEmpty,
    description: 'AppSettingsSheet to open',
  );
  await _pumpFrames(tester, count: 6);
}

Future<void> _tapInSettingsSheet(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await _pumpFrames(tester, count: 2);
  await tester.tap(target);
}

List<Course> _buildSyntheticCourses() {
  return const [
    Course(
      name: '高等数学（合成测试）',
      teacher: '测试教师甲',
      room: '曲江校区教十楼智慧多媒体阶梯教室 10-402',
      day: 1,
      startSection: 1,
      stepCount: 2,
      weeks: [1, 2, 3],
      rawWeekStr: '1-3(周)[01-02节]',
    ),
    Course(
      name: '线性代数（合成测试）',
      teacher: '测试教师乙',
      room: '金花校区教二楼 2-201',
      day: 2,
      startSection: 3,
      stepCount: 2,
      weeks: [1, 2, 3],
      rawWeekStr: '1-3(周)[03-04节]',
    ),
    Course(
      name: '大学物理（合成测试）',
      teacher: '测试教师丙',
      room: '金花校区教三楼 3-305',
      day: 4,
      startSection: 7,
      stepCount: 2,
      weeks: [1, 2, 3],
      rawWeekStr: '1-3(周)[07-08节]',
    ),
    Course(
      name: '程序设计实验（周六）',
      teacher: '测试教师丁',
      room: '曲江校区实验楼 4-108',
      day: 6,
      startSection: 1,
      stepCount: 2,
      weeks: [2],
      rawWeekStr: '2(周)[01-02节]',
    ),
    Course(
      name: '工程伦理研讨（周日）',
      teacher: '测试教师戊',
      room: '金花校区报告厅 1-101',
      day: 7,
      startSection: 5,
      stepCount: 2,
      weeks: [3],
      rawWeekStr: '3(周)[05-06节]',
    ),
  ];
}

List<GradeItem> _buildSyntheticGrades() {
  const semesters = [
    '2025-2026-2',
    '2025-2026-1',
    '2024-2025-2',
    '2024-2025-1',
  ];
  final items = <GradeItem>[
    const GradeItem(
      semester: '2025-2026-2',
      courseCode: 'SYN0001',
      courseName: '创新实践模块（二级制无绩点）',
      score: '合格',
      credit: 2.0,
      gpa: -1.0,
      category: '必修',
      examType: '考查',
    ),
    const GradeItem(
      semester: '2025-2026-2',
      courseCode: 'SYN0002',
      courseName: '毕业设计预研（五级制优）',
      score: '优',
      credit: 3.0,
      gpa: 4.5,
      category: '必修',
      examType: '考查',
    ),
    const GradeItem(
      semester: '2025-2026-2',
      courseCode: 'SYN0003',
      courseName: '专业认知实习（五级制良）',
      score: '良',
      credit: 1.5,
      gpa: 3.5,
      category: '必修',
      examType: '考查',
    ),
    const GradeItem(
      semester: '2025-2026-2',
      courseCode: 'SYN0004',
      courseName: '公益劳动实践（通过无绩点）',
      score: '通过',
      credit: 1.0,
      gpa: -1.0,
      category: '通识',
      examType: '考查',
    ),
  ];

  for (var i = items.length; i < 120; i++) {
    final scoreVal = 65 + (i * 7) % 35;
    final gpaVal = ((scoreVal - 50) / 10.0).clamp(1.0, 4.9);
    items.add(
      GradeItem(
        semester: semesters[i % semesters.length],
        courseCode: 'SYN${(i + 1).toString().padLeft(4, '0')}',
        courseName: '合成测试课程 #${i + 1}',
        score: '$scoreVal',
        credit: (i % 4 + 1) * 1.0,
        gpa: double.parse(gpaVal.toStringAsFixed(1)),
        category: i % 3 == 0 ? '必修' : '选修',
        examType: i % 2 == 0 ? '考试' : '考查',
      ),
    );
  }
  return items;
}

List<ExamItem> _buildSyntheticExams() {
  final now = DateTime.now();
  return List<ExamItem>.generate(60, (index) {
    final date = now.add(Duration(days: index - 5));
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final isUnscheduled = index % 15 == 0;
    return ExamItem(
      campus: index.isEven ? '金花校区' : '曲江校区',
      batch: '第${(index % 4) + 1}批次',
      courseCode: 'EXM${(index + 1).toString().padLeft(3, '0')}',
      courseName: '合成期末考核科目 #${index + 1}',
      teacher: '监考教师${(index % 9) + 1}',
      examTime: isUnscheduled ? '' : '$y-$m-$d 09:00~11:00',
      room: isUnscheduled ? '' : '教${(index % 6) + 1}楼 ${index % 5 + 1}0${index % 9 + 1}',
    );
  });
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pre-release E2E full regression (5 synthetic scenarios)', (tester) async {
    // 准备完全干净的测试环境（使用纯合成脱敏数据，不污染真实凭据）
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    AppCryptoService.allowInMemoryTestKey = true;
    AppCryptoService.resetForTesting();
    AppCryptoService.allowInMemoryTestKey = true;
    LegalService.registerCustomLicenses();

    await tester.pumpWidget(
      const XautApp(
        isLegalAccepted: false,
        initialReduceTransparency: false,
        initialUiStyle: AppUiStyle.liquidGlass,
        initialHasChosenUiStyle: false,
        initialHapticFeedbackEnabled: true,
      ),
    );

    // -------------------------------------------------------------------------
    // 场景 1：合规门禁与首次风格引导
    // -------------------------------------------------------------------------
    await _pumpUntil(
      tester,
      () =>
          find.byType(LegalGateScreen).evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty,
      description: 'LegalGateScreen docs to finish loading',
    );
    _expectNoException(tester, 'Scenario 1 - LegalGate initial');

    const docTitles = ['用户协议', '隐私政策', '免责声明'];
    for (var i = 0; i < docTitles.length; i++) {
      final seg = find.descendant(
        of: find.byType(SegmentedButton<int>),
        matching: find.text(docTitles[i]),
      );
      if (seg.evaluate().isNotEmpty) {
        await tester.tap(seg.first);
        await _pumpFrames(tester, count: 4);
      }
      final scrollFinder = find.byKey(PageStorageKey<String>('legal_doc_scroll_$i'));
      if (scrollFinder.evaluate().isNotEmpty) {
        final sv = tester.widget<SingleChildScrollView>(scrollFinder.first);
        final ctrl = sv.controller;
        if (ctrl != null && ctrl.hasClients) {
          ctrl.jumpTo(ctrl.position.maxScrollExtent);
          await _pumpFrames(tester, count: 4);
        }
      }
    }

    final checkbox = find.byType(Checkbox).first;
    await tester.tap(checkbox);
    await _pumpFrames(tester, count: 4);

    final agreeBtn = find.text('同意并继续');
    expect(agreeBtn, findsOneWidget);
    await tester.tap(agreeBtn);

    await _pumpUntil(
      tester,
      () => find.byType(UiStylePickerDialog).evaluate().isNotEmpty,
      description: 'UiStylePickerDialog onboarding to appear',
    );
    _expectNoException(tester, 'Scenario 1 - UiStylePickerDialog');

    final liquidCard = find.text('液态玻璃（新）');
    expect(liquidCard, findsOneWidget);
    await tester.tap(liquidCard);
    await _pumpFrames(tester, count: 4);

    await tester.tap(find.text('开始使用'));
    await _pumpUntil(
      tester,
      () =>
          find.byType(HomeScreen).evaluate().isNotEmpty &&
          find.byType(UiStylePickerDialog).evaluate().isEmpty,
      description: 'HomeScreen after onboarding',
    );
    _expectNoException(tester, 'Scenario 1 - Entered HomeScreen');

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

    // -------------------------------------------------------------------------
    // 场景 2：动态隐藏无课周末与长教室展示
    // -------------------------------------------------------------------------
    await scheduleProvider.updateCourses(_buildSyntheticCourses());
    await scheduleProvider.calibrateFromCurrentWeek(1, semester: '2025-2026-2');
    await scheduleProvider.setAutoHideEmptyWeekend(true);
    await scheduleProvider.setOnlyCurrentWeek(true);
    await scheduleProvider.setCurrentWeek(1);
    await _pumpFrames(tester, count: 10);

    WeekdayHeader currentHeader() {
      final headers = tester.widgetList<WeekdayHeader>(find.byType(WeekdayHeader)).toList();
      expect(headers, isNotEmpty);
      return headers.firstWhere(
        (h) => h.week == scheduleProvider.currentWeek,
        orElse: () => headers.first,
      );
    }

    // 第 1 周：仅周一~周五有课 -> 5 列，无周六/周日
    final w1Header = currentHeader();
    expect(w1Header.visibleDays, equals(const [1, 2, 3, 4, 5]));
    expect(
      find.textContaining('智慧多媒体阶梯教室'),
      findsWidgets,
      reason: '长教室名应在课表卡片中正常渲染',
    );
    _expectNoException(tester, 'Scenario 2 - Week 1 (5 cols)');

    // 第 2 周：周六有课 -> 6 列，含周六无周日
    await scheduleProvider.setCurrentWeek(2);
    await _pumpFrames(tester, count: 10);
    final w2Header = currentHeader();
    expect(w2Header.visibleDays, equals(const [1, 2, 3, 4, 5, 6]));
    _expectNoException(tester, 'Scenario 2 - Week 2 (6 cols)');

    // 第 3 周：周日有课 -> 7 列
    await scheduleProvider.setCurrentWeek(3);
    await _pumpFrames(tester, count: 10);
    final w3Header = currentHeader();
    expect(w3Header.visibleDays, equals(const [1, 2, 3, 4, 5, 6, 7]));
    _expectNoException(tester, 'Scenario 2 - Week 3 (7 cols)');

    // 切回第 1 周，准备菜单与设置抽屉验证
    await scheduleProvider.setCurrentWeek(1);
    await _pumpFrames(tester, count: 8);

    // -------------------------------------------------------------------------
    // 场景 3：瘦身菜单、设置抽屉与双风格/无障碍切换
    // -------------------------------------------------------------------------
    await _openSettingsSheet(tester);
    _expectNoException(tester, 'Scenario 3 - Open AppSettingsSheet');

    // 切换「无课周末自动收起」
    await _tapInSettingsSheet(tester, find.text('无课周末自动收起'));
    await _pumpFrames(tester, count: 4);
    expect(scheduleProvider.autoHideEmptyWeekend, isFalse);
    await _tapInSettingsSheet(tester, find.text('无课周末自动收起'));
    await _pumpFrames(tester, count: 4);
    expect(scheduleProvider.autoHideEmptyWeekend, isTrue);

    // 切换「触觉反馈」
    await _tapInSettingsSheet(tester, find.text('触觉反馈'));
    await _pumpFrames(tester, count: 4);
    expect(appearanceProvider.hapticFeedbackEnabled, isFalse);
    await _tapInSettingsSheet(tester, find.text('触觉反馈'));
    await _pumpFrames(tester, count: 4);
    expect(appearanceProvider.hapticFeedbackEnabled, isTrue);

    // 切换「减弱透明与动态模糊」
    await _tapInSettingsSheet(tester, find.text('减弱透明与动态模糊'));
    await _pumpFrames(tester, count: 6);
    expect(appearanceProvider.reduceTransparency, isTrue);
    await _tapInSettingsSheet(tester, find.text('减弱透明与动态模糊'));
    await _pumpFrames(tester, count: 6);
    expect(appearanceProvider.reduceTransparency, isFalse);
    _expectNoException(tester, 'Scenario 3 - Toggle switches');

    // 切换风格：液态玻璃 -> 经典样式 -> 液态玻璃
    await _tapInSettingsSheet(tester, find.text('切换界面风格'));
    await _pumpUntil(
      tester,
      () => find.byType(UiStylePickerDialog).evaluate().isNotEmpty,
      description: 'UiStylePickerDialog (switch to classic)',
    );
    await tester.tap(find.text('经典样式（原 UI）'));
    await _pumpFrames(tester, count: 4);
    await tester.tap(find.text('应用风格'));
    await _pumpFrames(tester, count: 8);
    expect(appearanceProvider.isClassicUi, isTrue);
    expect(find.byType(HomeScreen), findsOneWidget);
    _expectNoException(tester, 'Scenario 3 - Classic style');

    await _openSettingsSheet(tester);
    await _tapInSettingsSheet(tester, find.text('切换界面风格'));
    await _pumpUntil(
      tester,
      () => find.byType(UiStylePickerDialog).evaluate().isNotEmpty,
      description: 'UiStylePickerDialog (switch back to liquid glass)',
    );
    await tester.tap(find.text('液态玻璃（新）'));
    await _pumpFrames(tester, count: 4);
    await tester.tap(find.text('应用风格'));
    await _pumpFrames(tester, count: 8);
    expect(appearanceProvider.isClassicUi, isFalse);
    expect(find.byType(HomeScreen), findsOneWidget);
    _expectNoException(tester, 'Scenario 3 - Back to Liquid Glass');

    // -------------------------------------------------------------------------
    // 场景 4：120 条成绩 + 60 条考试真实 GPU 滚动压测
    // -------------------------------------------------------------------------
    await gradesProvider.updateGrades(_buildSyntheticGrades());
    await examsProvider.updateExams(_buildSyntheticExams());
    await _pumpFrames(tester, count: 6);

    // 切换到「成绩」页
    await tester.tap(find.text('成绩').last);
    await _pumpUntil(
      tester,
      () => find.byType(GradesScreen).evaluate().isNotEmpty,
      description: 'GradesScreen to appear',
    );
    await _pumpFrames(tester, count: 8);

    // 校验缺失绩点哨兵值显示为 "--" 而非 "-1"
    expect(find.text('绩点: --'), findsWidgets);
    expect(find.textContaining('绩点: -1'), findsNothing);
    _expectNoException(tester, 'Scenario 4 - Grades initial');

    final gradesScroll = find.descendant(
      of: find.byType(GradesScreen),
      matching: find.byType(CustomScrollView),
    );
    expect(gradesScroll, findsOneWidget);
    for (var round = 0; round < 3; round++) {
      await tester.fling(gradesScroll, const Offset(0, -1400), 3200);
      await _pumpFrames(tester, count: 8, step: const Duration(milliseconds: 40));
      expect(find.textContaining('绩点: -1'), findsNothing);
    }
    for (var round = 0; round < 3; round++) {
      await tester.fling(gradesScroll, const Offset(0, 1400), 3200);
      await _pumpFrames(tester, count: 8, step: const Duration(milliseconds: 40));
    }
    _expectNoException(tester, 'Scenario 4 - Grades fling stress');

    // 切换到「考试」页
    await tester.tap(find.text('考试').last);
    await _pumpUntil(
      tester,
      () => find.byType(ExamsScreen).evaluate().isNotEmpty,
      description: 'ExamsScreen to appear',
    );
    await _pumpFrames(tester, count: 8);
    expect(find.textContaining('座位号'), findsNothing);

    final examsScroll = find.descendant(
      of: find.byType(ExamsScreen),
      matching: find.byType(ListView),
    );
    expect(examsScroll, findsOneWidget);
    for (var round = 0; round < 3; round++) {
      await tester.fling(examsScroll, const Offset(0, -1400), 3200);
      await _pumpFrames(tester, count: 8, step: const Duration(milliseconds: 40));
      expect(find.textContaining('座位号'), findsNothing);
    }
    for (var round = 0; round < 3; round++) {
      await tester.fling(examsScroll, const Offset(0, 1400), 3200);
      await _pumpFrames(tester, count: 8, step: const Duration(milliseconds: 40));
    }
    _expectNoException(tester, 'Scenario 4 - Exams fling stress');

    // -------------------------------------------------------------------------
    // 场景 5：日历导出 + 诊断摘要 + 撤回清空闭环
    // -------------------------------------------------------------------------
    // 切回课表打开日历导出弹窗
    await tester.tap(find.text('课表').last);
    await _pumpFrames(tester, count: 8);

    await _openMoreMenu(tester);
    await tester.tap(find.text('导出系统日历 (.ics)').last);
    await _pumpUntil(
      tester,
      () => find.byType(CalendarExportDialog).evaluate().isNotEmpty,
      description: 'CalendarExportDialog to appear',
    );
    await _pumpFrames(tester, count: 6);
    expect(find.text('导出至系统日历'), findsOneWidget);
    expect(find.text('学期课程表'), findsOneWidget);
    expect(find.text('期末考试日程'), findsOneWidget);
    expect(find.textContaining('成绩暂不支持导出'), findsOneWidget);
    expect(find.textContaining('座位号'), findsNothing);
    _expectNoException(tester, 'Scenario 5 - CalendarExportDialog');

    final exportCtx = tester.element(find.byType(CalendarExportDialog));
    Navigator.of(exportCtx).pop();
    await _pumpFrames(tester, count: 6);

    // 打开设置抽屉 -> 查看诊断摘要
    await _openSettingsSheet(tester);
    await _tapInSettingsSheet(tester, find.text('查看诊断摘要'));
    await _pumpUntil(
      tester,
      () => find.text('客户端脱敏诊断摘要').evaluate().isNotEmpty,
      description: 'DiagnosticsDialog to appear',
    );
    await _pumpFrames(tester, count: 6);
    expect(find.text('运行环境'), findsOneWidget);
    expect(find.text('应用版本'), findsOneWidget);
    expect(find.text('WebView2 运行时'), findsOneWidget);
    expect(find.text('复制到剪贴板'), findsOneWidget);
    _expectNoException(tester, 'Scenario 5 - DiagnosticsDialog');
    // 保持DiagnosticsDialog静态类引用
    expect(DiagnosticsDialog.issuesUrl, contains('korty258/xaut-assistant'));

    await tester.tap(find.text('关闭').last);
    await _pumpFrames(tester, count: 6);

    // 打开设置抽屉 -> 关于与法律条款 -> 撤回同意并清空
    await _openSettingsSheet(tester);
    await _tapInSettingsSheet(tester, find.text('关于与法律条款'));
    await _pumpUntil(
      tester,
      () => find.byType(LegalGateScreen).evaluate().isNotEmpty,
      description: 'LegalGateScreen reader mode',
    );
    await _pumpFrames(tester, count: 8);

    await tester.tap(find.text('撤回同意').first);
    await _pumpUntil(
      tester,
      () => find.text('撤回同意并清空数据？').evaluate().isNotEmpty,
      description: 'revoke confirm dialog',
    );
    await tester.tap(find.text('确定撤回并清空'));

    await _pumpUntil(
      tester,
      () =>
          find.text('同意并继续').evaluate().isNotEmpty ||
          find.text('返回法律门禁').evaluate().isNotEmpty,
      maxPumps: 160,
      description: 'revoke completion or partial cleanup dialog',
    );
    if (find.text('返回法律门禁').evaluate().isNotEmpty) {
      await tester.tap(find.text('返回法律门禁'));
      await _pumpUntil(
        tester,
        () => find.text('同意并继续').evaluate().isNotEmpty,
        description: 'fresh LegalGateScreen after revoke',
      );
    }

    await _pumpUntil(
      tester,
      () => find.byType(LegalGateScreen).evaluate().length == 1,
      maxPumps: 60,
      description: 'previous LegalGateScreen route to finish exiting',
    );
    await _pumpFrames(tester, count: 6);

    expect(find.byType(LegalGateScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    _expectNoException(tester, 'Scenario 5 - Revoked back to LegalGateScreen');
  });
}

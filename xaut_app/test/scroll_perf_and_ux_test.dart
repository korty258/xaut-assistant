import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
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
import 'package:xaut_app/services/storage_service.dart';
import 'package:xaut_app/widgets/app_settings_sheet.dart';
import 'package:xaut_app/widgets/course_card.dart';
import 'package:xaut_app/widgets/glass/liquid_glass_chrome.dart';
import 'package:xaut_app/widgets/schedule/weekday_header.dart';

Future<void> _waitForProviders(
  WidgetTester tester, {
  ScheduleProvider? schedule,
  GradesProvider? grades,
  ExamsProvider? exams,
}) async {
  for (int i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump();
    final ready = (schedule == null || !schedule.isLoading) &&
        (grades == null || !grades.isLoading) &&
        (exams == null || !exams.isLoading);
    if (ready) break;
  }
}

void _expectNoException(WidgetTester tester) {
  final err = tester.takeException();
  final detail = err is FlutterError
      ? err.diagnostics.map((d) => d.toStringDeep()).join('\n')
      : err?.toString();
  expect(err, isNull, reason: detail);
}

Future<void> _settleBounded(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 40),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
    AppCryptoService.resetForTesting();
    AppCryptoService.allowInMemoryTestKey = true;
    AppearanceProvider.resetShaderWarmupForTesting();
  });

  tearDown(() {
    AppCryptoService.resetForTesting();
    AppearanceProvider.resetShaderWarmupForTesting();
    debugDefaultTargetPlatformOverride = null;
  });

  Widget buildFullShell({
    required ScheduleProvider schedule,
    required GradesProvider grades,
    required ExamsProvider exams,
    AppearanceProvider? appearance,
    Brightness brightness = Brightness.light,
    double textScale = 1.0,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1E88E5),
      brightness: brightness,
    );
    final effectiveAppearance = appearance ?? AppearanceProvider();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppearanceProvider>.value(
          value: effectiveAppearance,
        ),
        ChangeNotifierProvider<ScheduleProvider>.value(value: schedule),
        ChangeNotifierProvider<GradesProvider>.value(value: grades),
        ChangeNotifierProvider<ExamsProvider>.value(value: exams),
      ],
      child: LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        respectSystemAccessibility: true,
        brightnessResolver: Theme.maybeBrightnessOf,
        child: MaterialApp(
          theme: ThemeData(useMaterial3: true, colorScheme: colorScheme),
          builder: (context, child) => Consumer<AppearanceProvider>(
            builder: (context, appAppearance, innerChild) {
              final reduceTransparency = appAppearance.reduceTransparency;
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: GlassAccessibilityScope(
                  reduceTransparency: reduceTransparency ? true : null,
                  child: GlassTheme(
                    data: reduceTransparency || appAppearance.isClassicUi
                        ? const GlassThemeData.minimal()
                        : const GlassThemeData(),
                    child: Material(
                      type: MaterialType.transparency,
                      child: innerChild ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              );
            },
            child: child,
          ),
          home: const HomeScreen(),
        ),
      ),
    );
  }

  group('Module 1: Empty Weekend Auto-Hide & CourseCard Layout', () {
    testWidgets(
      'dynamically switches between 5/6/7 columns across weeks, toggle, and revoke reset',
      (tester) async {
        final fixedNow = DateTime(2026, 11, 16, 9, 0);
        final schedule = ScheduleProvider(nowProvider: () => fixedNow);
        final grades = GradesProvider();
        final exams = ExamsProvider(nowProvider: () => fixedNow);
        await _waitForProviders(
          tester,
          schedule: schedule,
          grades: grades,
          exams: exams,
        );

        await tester.runAsync(() async {
          await schedule.calibrateFromCurrentWeek(1, semester: '2026-2027-1');
          await schedule.updateCourses(const [
            Course(
              name: '高等数学',
              teacher: '张老师',
              room: '教6-302',
              day: 1,
              startSection: 1,
              stepCount: 2,
              weeks: [1, 2, 3],
              rawWeekStr: '1-3周',
            ),
            Course(
              name: '大学物理实验',
              teacher: '李老师',
              room: '实验楼-A301',
              day: 6, // 周六仅第 2 周有课
              startSection: 3,
              stepCount: 2,
              weeks: [2],
              rawWeekStr: '2周',
            ),
            Course(
              name: '创新创业导论',
              teacher: '王老师',
              room: '教1-101',
              day: 7, // 周日仅第 3 周有课（周六无课仍须保留周六保持连续）
              startSection: 5,
              stepCount: 2,
              weeks: [3],
              rawWeekStr: '3周',
            ),
          ]);
        });

        // 1. 纯逻辑校验（默认开启无课周末自动收起 + 仅本周模式）
        expect(schedule.autoHideEmptyWeekend, isTrue);
        expect(schedule.getVisibleDaysForWeek(1), const [1, 2, 3, 4, 5]);
        expect(schedule.getVisibleDaysForWeek(2), const [1, 2, 3, 4, 5, 6]);
        expect(schedule.getVisibleDaysForWeek(3), const [1, 2, 3, 4, 5, 6, 7]);

        // 2. 渲染 UI 校验表头动态增减列数
        await tester.binding.setSurfaceSize(const Size(412, 860));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          buildFullShell(schedule: schedule, grades: grades, exams: exams),
        );
        await _settleBounded(tester);

        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周五')), findsOneWidget);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周六')), findsNothing);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周日')), findsNothing);

        // 切到第 2 周：周六有课，显示 6 列
        await tester.runAsync(() => schedule.setCurrentWeek(2));
        await _settleBounded(tester);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周六')), findsOneWidget);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周日')), findsNothing);

        // 切到第 3 周：周日有课，保持周一~周日完整 7 列
        await tester.runAsync(() => schedule.setCurrentWeek(3));
        await _settleBounded(tester);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周六')), findsOneWidget);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周日')), findsOneWidget);

        // 切回第 1 周后关闭自动收起 -> 始终显示 7 列并持久化
        await tester.runAsync(() async {
          await schedule.setCurrentWeek(1);
          await schedule.setAutoHideEmptyWeekend(false);
        });
        await _settleBounded(tester);
        expect(schedule.getVisibleDaysForWeek(1), const [1, 2, 3, 4, 5, 6, 7]);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周六')), findsOneWidget);
        expect(find.descendant(of: find.byType(WeekdayHeader), matching: find.text('周日')), findsOneWidget);

        final persisted = await tester.runAsync(
          () => StorageService.loadAutoHideEmptyWeekend(),
        );
        expect(persisted, isFalse);

        // resetInMemoryAfterRevoke 恢复默认 true
        schedule.resetInMemoryAfterRevoke();
        expect(schedule.autoHideEmptyWeekend, isTrue);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'CourseCard allows 2-line room text for >=2 section single column at normal scale and avoids overflow on 300dp 1.5x scale',
      (tester) async {
        const twoSecCourse = Course(
          name: '计算机组成与系统结构',
          teacher: '刘老师',
          room: '金花校区学科二号楼报告厅302',
          day: 1,
          startSection: 1,
          stepCount: 2,
          weeks: [1],
          rawWeekStr: '1周',
        );
        const oneSecCourse = Course(
          name: '形势与政策超长课程标题测试文本',
          teacher: '周老师',
          room: '教6-101阶梯教室',
          day: 2,
          startSection: 3,
          stepCount: 1,
          weeks: [2],
          rawWeekStr: '2周',
        );

        // 正常字号 + 2小节非子列：允许 maxLines = 2
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 72,
                height: 128,
                child: CourseCard(course: twoSecCourse, currentWeek: 1),
              ),
            ),
          ),
        );
        await tester.pump();
        final roomTextNormal = tester.widget<Text>(find.text(twoSecCourse.room));
        expect(roomTextNormal.maxLines, 2);
        _expectNoException(tester);

        // 1.5x 字号 + 极窄列宽：room 回落 maxLines = 1 且无 RenderFlex 溢出
        await tester.binding.setSurfaceSize(const Size(300, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(300, 700),
                textScaler: TextScaler.linear(1.5),
              ),
              child: const Scaffold(
                body: Row(
                  children: [
                    SizedBox(
                      width: 50,
                      height: 128,
                      child: CourseCard(course: twoSecCourse, currentWeek: 1),
                    ),
                    SizedBox(
                      width: 50,
                      height: 64,
                      child: CourseCard(course: oneSecCourse, currentWeek: 1),
                    ),
                    SizedBox(
                      width: 48,
                      height: 128,
                      child: CourseCard(
                        course: twoSecCourse,
                        currentWeek: 1,
                        isSubColumn: true,
                        allClusterCourses: [twoSecCourse, oneSecCourse],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final roomTextScaled = tester.widget<Text>(find.text(twoSecCourse.room).first);
        expect(roomTextScaled.maxLines, 1);
        _expectNoException(tester);
      },
    );
  });

  group('Module 2: Slim App Bar Menu & AppSettingsSheet', () {
    testWidgets(
      'slims schedule menu and AppSettingsSheet adapts cleanly on 300dp short viewport at 1.5x scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(300, 520));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final fixedNow = DateTime(2026, 11, 16, 9, 0);
        final schedule = ScheduleProvider(nowProvider: () => fixedNow);
        final grades = GradesProvider();
        final exams = ExamsProvider(nowProvider: () => fixedNow);
        final appearance = AppearanceProvider();
        await _waitForProviders(
          tester,
          schedule: schedule,
          grades: grades,
          exams: exams,
        );

        await tester.pumpWidget(
          buildFullShell(
            schedule: schedule,
            grades: grades,
            exams: exams,
            appearance: appearance,
            textScale: 1.5,
          ),
        );
        await _settleBounded(tester);

        // 1. 课表页右上角菜单已瘦身，不再直接铺开 4 项支持菜单
        await tester.tap(find.byTooltip('更多操作').first);
        await _settleBounded(tester);
        expect(find.text('校准开学日期'), findsOneWidget);
        expect(find.text('导出系统日历 (.ics)'), findsOneWidget);
        expect(find.text('清空课表数据'), findsOneWidget);
        expect(find.text('设置与关于'), findsOneWidget);
        expect(find.text('切换界面风格'), findsNothing);
        expect(find.text('减弱透明与动态模糊'), findsNothing);
        expect(find.text('查看诊断摘要'), findsNothing);
        expect(find.text('关于与法律条款'), findsNothing);

        // 2. 打开 AppSettingsSheet：液态玻璃模式 + 300dp 矮屏 + 1.5x 字号零溢出
        await tester.tap(find.text('设置与关于'));
        await _settleBounded(tester);
        expect(find.byType(AppSettingsSheet), findsOneWidget);
        expect(find.text('外观与交互'), findsOneWidget);
        expect(find.text('课表显示'), findsOneWidget);
        expect(find.text('诊断与合规'), findsOneWidget);
        _expectNoException(tester);

        // 3. 切换「无课周末自动收起」「触觉反馈」「减弱透明与动态模糊」并验证持久化
        final weekendSwitch = find.widgetWithText(SwitchListTile, '无课周末自动收起');
        await tester.ensureVisible(weekendSwitch);
        await tester.tap(weekendSwitch);
        await _settleBounded(tester);
        expect(schedule.autoHideEmptyWeekend, isFalse);

        final hapticSwitch = find.widgetWithText(SwitchListTile, '触觉反馈');
        await tester.ensureVisible(hapticSwitch);
        await tester.tap(hapticSwitch);
        await _settleBounded(tester);
        expect(appearance.hapticFeedbackEnabled, isFalse);

        final reduceSwitch = find.widgetWithText(SwitchListTile, '减弱透明与动态模糊');
        await tester.ensureVisible(reduceSwitch);
        await tester.tap(reduceSwitch);
        await _settleBounded(tester);
        expect(appearance.reduceTransparency, isTrue);

        final savedWeekend = await tester.runAsync(
          () => StorageService.loadAutoHideEmptyWeekend(),
        );
        final savedHaptic = await tester.runAsync(
          () => AppearanceProvider.loadHapticFeedbackEnabled(),
        );
        expect(savedWeekend, isFalse);
        expect(savedHaptic, isFalse);
        _expectNoException(tester);

        // 4. 导航至「关于与法律条款」并关闭抽屉
        final aboutTile = find.widgetWithText(ListTile, '关于与法律条款');
        await tester.ensureVisible(aboutTile);
        await tester.tap(aboutTile);
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
          if (find.byType(LegalGateScreen).evaluate().isNotEmpty) break;
        }
        await _settleBounded(tester);
        expect(find.byType(AppSettingsSheet), findsNothing);
        expect(find.byType(LegalGateScreen), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'AppSettingsSheet hides schedule section when ScheduleProvider is absent and adapts to classic UI',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(300, 520));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final appearance = AppearanceProvider(
          initialUiStyle: AppUiStyle.classicMaterial,
        );
        await tester.pumpWidget(
          ChangeNotifierProvider<AppearanceProvider>.value(
            value: appearance,
            child: MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(300, 520),
                  textScaler: TextScaler.linear(1.5),
                ),
                child: Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => AppSettingsSheet.show(context),
                      child: const Text('打开设置'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('打开设置'));
        await _settleBounded(tester);

        expect(find.text('外观与交互'), findsOneWidget);
        expect(find.text('经典样式'), findsOneWidget);
        expect(find.text('减弱透明与动态模糊'), findsNothing);
        expect(find.text('课表显示'), findsNothing);
        expect(find.text('无课周末自动收起'), findsNothing);
        _expectNoException(tester);
      },
    );
  });

  group('Module 3: Haptic Feedback Gating', () {
    testWidgets(
      'fires selection haptic on Android when enabled, and stays silent when disabled or on Windows',
      (tester) async {
        int hapticCalls = 0;
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            hapticCalls++;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );

        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          final fixedNow = DateTime(2026, 11, 16, 9, 0);
          final schedule = ScheduleProvider(nowProvider: () => fixedNow);
          final grades = GradesProvider();
          final exams = ExamsProvider(nowProvider: () => fixedNow);
          final appearance = AppearanceProvider();
          await _waitForProviders(
            tester,
            schedule: schedule,
            grades: grades,
            exams: exams,
          );

          await tester.runAsync(() async {
            await schedule.updateCourses(const [
              Course(
                name: '编译原理',
                teacher: '陈老师',
                room: '教6-302',
                day: 1,
                startSection: 1,
                stepCount: 2,
                weeks: [1, 2],
                rawWeekStr: '1-2周',
              ),
            ]);
          });

          await tester.binding.setSurfaceSize(const Size(412, 860));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            buildFullShell(
              schedule: schedule,
              grades: grades,
              exams: exams,
              appearance: appearance,
            ),
          );
          await _settleBounded(tester);

          // 1. 开启状态：切换 Tab 与切换「仅本周/所有周」触发触觉反馈
          await tester.tap(
            find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
          );
          await _settleBounded(tester);
          expect(hapticCalls, 1);

          await tester.tap(
            find.descendant(of: find.byType(GlassTabBar), matching: find.text('课表')).first,
          );
          await _settleBounded(tester);
          expect(hapticCalls, 2);

          await tester.tap(find.text('仅本周'));
          await _settleBounded(tester);
          expect(hapticCalls, 3);

          // 2. 滑动 PageView 翻周触发触觉反馈
          await tester.drag(find.byType(PageView), const Offset(-380, 0));
          await _settleBounded(tester);
          expect(hapticCalls, greaterThanOrEqualTo(4));

          // 3. 关闭触觉反馈开关 -> 后续交互触发次数为 0
          await tester.runAsync(() => appearance.setHapticFeedbackEnabled(false));
          final countBeforeDisabled = hapticCalls;
          await tester.tap(
            find.descendant(of: find.byType(GlassTabBar), matching: find.text('考试')).first,
          );
          await _settleBounded(tester);
          await tester.tap(
            find.descendant(of: find.byType(GlassTabBar), matching: find.text('课表')).first,
          );
          await _settleBounded(tester);
          expect(hapticCalls, countBeforeDisabled);

          // 4. Windows 桌面端即使开启触觉反馈也静默跳过
          appearance.resetToDefault();
          expect(appearance.hapticFeedbackEnabled, isTrue);
          debugDefaultTargetPlatformOverride = TargetPlatform.windows;
          await tester.tap(
            find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
          );
          await _settleBounded(tester);
          expect(hapticCalls, countBeforeDisabled);
          _expectNoException(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });

  group('Module 3: High-Speed Long List Scroll Perf & Glass Guard', () {
    testWidgets(
      'flinging 120 grades and 60 exams runs cleanly with zero nested BackdropFilter inside cards and RepaintBoundary isolation',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 860));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final fixedNow = DateTime(2026, 11, 16, 9, 0);
        final schedule = ScheduleProvider(nowProvider: () => fixedNow);
        final grades = GradesProvider();
        final exams = ExamsProvider(nowProvider: () => fixedNow);
        await _waitForProviders(
          tester,
          schedule: schedule,
          grades: grades,
          exams: exams,
        );

        final manyGrades = List<GradeItem>.generate(
          120,
          (i) => GradeItem(
            semester: i.isEven ? '2025-2026-2' : '2026-2027-1',
            courseCode: 'CS${100 + i}',
            courseName: '计算机专业核心课程 #$i',
            category: i % 3 == 0 ? '专业必修' : '学科基础',
            examType: '正常考试',
            credit: 2.5,
            score: '${70 + (i % 30)}',
            gpa: 3.0 + (i % 20) * 0.1,
          ),
        );
        final manyExams = List<ExamItem>.generate(
          60,
          (i) => ExamItem(
            batch: '2026-2027学年第一学期期末考试',
            courseCode: 'EX${100 + i}',
            courseName: '期末考核科目 #$i',
            teacher: '监考教师${i % 10}',
            examTime: '2026-12-${(10 + (i % 18)).toString().padLeft(2, '0')} 09:00-11:00',
            campus: i.isEven ? '金花校区' : '曲江校区',
            room: '教${1 + (i % 10)}-${200 + i}',
          ),
        );

        await tester.runAsync(() async {
          await grades.updateGrades(manyGrades);
          await exams.updateExams(manyExams);
        });

        await tester.pumpWidget(
          buildFullShell(schedule: schedule, grades: grades, exams: exams),
        );
        await _settleBounded(tester);

        // 1. 成绩页 120 条：确认顶部 GPA 卡片未包裹冗余 AdaptiveGlassCard、滚动体被 RepaintBoundary 隔离、卡片内零 BackdropFilter
        await tester.tap(
          find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
        );
        await _settleBounded(tester);

        expect(
          find.descendant(
            of: find.byType(GradesScreen),
            matching: find.byType(AdaptiveGlassCard),
          ),
          findsNothing,
        );
        expect(
          find.ancestor(
            of: find.descendant(
              of: find.byType(GradesScreen),
              matching: find.byType(CustomScrollView),
            ),
            matching: find.byType(RepaintBoundary),
          ),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.descendant(
            of: find.byType(LiquidGlassSurfaceCard),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );

        final gradesScroll = find.descendant(
          of: find.byType(GradesScreen),
          matching: find.byType(CustomScrollView),
        );
        for (int i = 0; i < 4; i++) {
          await tester.fling(gradesScroll, const Offset(0, -1800), 3200);
          await _settleBounded(tester);
        }
        for (int i = 0; i < 3; i++) {
          await tester.fling(gradesScroll, const Offset(0, 1800), 3200);
          await _settleBounded(tester);
        }
        expect(
          find.descendant(
            of: find.byType(LiquidGlassSurfaceCard),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        _expectNoException(tester);

        // 2. 考试页 60 条：确认滚动体被 RepaintBoundary 隔离、卡片内零 BackdropFilter、多轮高速甩动无异常
        await tester.tap(
          find.descendant(of: find.byType(GlassTabBar), matching: find.text('考试')).first,
        );
        await _settleBounded(tester);

        expect(
          find.ancestor(
            of: find.descendant(
              of: find.byType(ExamsScreen),
              matching: find.byType(ListView),
            ),
            matching: find.byType(RepaintBoundary),
          ),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.descendant(
            of: find.byType(LiquidGlassSurfaceCard),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );

        final examsScroll = find.descendant(
          of: find.byType(ExamsScreen),
          matching: find.byType(ListView),
        );
        for (int i = 0; i < 4; i++) {
          await tester.fling(examsScroll, const Offset(0, -1800), 3200);
          await _settleBounded(tester);
        }
        for (int i = 0; i < 3; i++) {
          await tester.fling(examsScroll, const Offset(0, 1800), 3200);
          await _settleBounded(tester);
        }
        expect(find.textContaining('座位号'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(LiquidGlassSurfaceCard),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        _expectNoException(tester);
      },
    );

    testWidgets(
      'AppSettingsSheet hides haptic feedback toggle on Windows and shows it on Android',
      (tester) async {
        final schedule = ScheduleProvider();
        await _waitForProviders(tester, schedule: schedule);
        final appearance = AppearanceProvider(
          initialUiStyle: AppUiStyle.liquidGlass,
          initialHasChosenUiStyle: true,
        );

        Future<void> pumpAndOpenSheet(TargetPlatform platform) async {
          debugDefaultTargetPlatformOverride = platform;
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<ScheduleProvider>.value(value: schedule),
                ChangeNotifierProvider<AppearanceProvider>.value(value: appearance),
              ],
              child: MaterialApp(
                home: LiquidGlassChromeScope(
                  hasHostBackdrop: true,
                  hasBottomTabBar: true,
                  child: Scaffold(
                    body: Builder(
                      builder: (ctx) => TextButton(
                        onPressed: () => AppSettingsSheet.show(ctx),
                        child: const Text('open-settings'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await _settleBounded(tester);
          await tester.tap(find.text('open-settings'));
          await _settleBounded(tester);
        }

        try {
          await pumpAndOpenSheet(TargetPlatform.windows);
          expect(find.byType(AppSettingsSheet), findsOneWidget);
          expect(find.text('触觉反馈'), findsNothing);
          await tester.tap(find.byTooltip('关闭'));
          await _settleBounded(tester);

          await pumpAndOpenSheet(TargetPlatform.android);
          expect(find.byType(AppSettingsSheet), findsOneWidget);
          expect(find.text('触觉反馈'), findsOneWidget);
          await tester.tap(find.byTooltip('关闭'));
          await _settleBounded(tester);
          _expectNoException(tester);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });
}

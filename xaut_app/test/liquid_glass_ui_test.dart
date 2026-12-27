import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xaut_app/main.dart';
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
import 'package:xaut_app/screens/schedule_screen.dart';
import 'package:xaut_app/services/app_crypto_service.dart';
import 'package:xaut_app/widgets/diagnostics_dialog.dart';
import 'package:xaut_app/widgets/glass/liquid_glass_chrome.dart';
import 'package:xaut_app/widgets/ui_style_picker_dialog.dart';

Future<void> _waitForProviders(
  WidgetTester tester, {
  ScheduleProvider? schedule,
  GradesProvider? grades,
  ExamsProvider? exams,
}) async {
  for (int i = 0; i < 60; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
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
    const Duration(milliseconds: 50),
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
  });

  Future<({ScheduleProvider schedule, GradesProvider grades, ExamsProvider exams})>
      seedAllProviders(WidgetTester tester) async {
    final fixedNow = DateTime(2026, 11, 16, 9, 0); // 周一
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
      await schedule.calibrateFromCurrentWeek(12, semester: '2026-2027-1');
      await schedule.updateCourses(const [
        Course(
          name: '编译原理与实践',
          teacher: '陈老师',
          room: '教6-302',
          day: 1,
          startSection: 1,
          stepCount: 2,
          weeks: [1, 2, 3, 12, 13, 14],
          rawWeekStr: '1-3,12-14周',
        ),
        Course(
          name: '操作系统实验',
          teacher: '刘老师',
          room: '实验楼B204',
          day: 3,
          startSection: 5,
          stepCount: 2,
          weeks: [10, 11, 12],
          rawWeekStr: '10-12周',
        ),
      ]);

      await grades.updateGrades(const [
        GradeItem(
          semester: '2025-2026-2',
          courseCode: 'CS401',
          courseName: '编译原理',
          category: '专业必修',
          examType: '正常考试',
          credit: 3.5,
          score: '93',
          gpa: 4.8,
        ),
        GradeItem(
          semester: '2025-2026-2',
          courseCode: 'CS402',
          courseName: '操作系统',
          category: '专业必修',
          examType: '正常考试',
          credit: 4.0,
          score: '85',
          gpa: 4.0,
        ),
      ]);

      await exams.updateExams(const [
        ExamItem(
          batch: '2026-2027学年第一学期期末考试',
          courseCode: 'CS401',
          courseName: '编译原理与实践',
          teacher: '王老师',
          examTime: '2026-12-20 09:00-11:00',
          campus: '金花校区',
          room: '教6-201',
        ),
        ExamItem(
          batch: '期中测验',
          courseCode: 'CS301',
          courseName: '计算机网络',
          teacher: '李老师',
          examTime: '2026-10-18 14:10-16:00',
          campus: '曲江校区',
          room: '教10-102',
        ),
      ]);
    });

    return (schedule: schedule, grades: grades, exams: exams);
  }

  Widget buildTestApp({
    required ScheduleProvider schedule,
    required GradesProvider grades,
    required ExamsProvider exams,
    AppearanceProvider? appearance,
    required Brightness brightness,
    double textScale = 1.0,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1E88E5),
      brightness: brightness,
    );
    final effectiveAppearance = appearance ?? AppearanceProvider();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppearanceProvider>.value(value: effectiveAppearance),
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
                    data: reduceTransparency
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

  group('Liquid Glass UI Light/Dark & Narrow High-Scale Resilience', () {
    testWidgets('renders all 3 tabs cleanly in light mode on 300dp viewport at 1.5x text scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(300, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final seeded = await seedAllProviders(tester);

      await tester.pumpWidget(
        buildTestApp(
          schedule: seeded.schedule,
          grades: seeded.grades,
          exams: seeded.exams,
          brightness: Brightness.light,
          textScale: 1.5,
        ),
      );
      await _settleBounded(tester);

      expect(find.byType(LiquidGlassBackdrop), findsOneWidget);
      expect(find.byType(GlassTabBar), findsOneWidget);
      expect(find.text('课表'), findsAtLeastNWidgets(1));
      expect(find.text('仅本周'), findsOneWidget);
      _expectNoException(tester);

      // 切换至成绩页
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
      );
      await _settleBounded(tester);
      expect(find.text('学业成绩与绩点'), findsOneWidget);
      expect(find.text('累计学业表现'), findsOneWidget);
      expect(find.byType(LiquidGlassSurfaceCard), findsAtLeastNWidgets(2));
      _expectNoException(tester);

      // 切换至考试页（核验零座位号红线与无溢出）
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('考试')).first,
      );
      await _settleBounded(tester);
      expect(find.text('考试安排与考场'), findsOneWidget);
      expect(find.textContaining('座位号'), findsNothing);
      _expectNoException(tester);
    });

    testWidgets('renders all 3 tabs cleanly in dark mode on 320dp viewport at 1.4x text scale',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final seeded = await seedAllProviders(tester);

      await tester.pumpWidget(
        buildTestApp(
          schedule: seeded.schedule,
          grades: seeded.grades,
          exams: seeded.exams,
          brightness: Brightness.dark,
          textScale: 1.4,
        ),
      );
      await _settleBounded(tester);

      // 切到非本周以展示 WeekStatusBanner 悬浮条
      await tester.runAsync(() => seeded.schedule.setCurrentWeek(14));
      await _settleBounded(tester);
      expect(find.text('回到本周'), findsOneWidget);
      _expectNoException(tester);

      // 切换至成绩与考试页检查深色模式渲染
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
      );
      await _settleBounded(tester);
      expect(find.text('编译原理'), findsOneWidget);
      _expectNoException(tester);

      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('考试')).first,
      );
      await _settleBounded(tester);
      expect(find.text('编译原理与实践'), findsOneWidget);
      _expectNoException(tester);
    });

    testWidgets('wide desktop layout supports inline week switcher arrows, glass menu, and modal sheet',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final seeded = await seedAllProviders(tester);

      await tester.pumpWidget(
        buildTestApp(
          schedule: seeded.schedule,
          grades: seeded.grades,
          exams: seeded.exams,
          brightness: Brightness.light,
        ),
      );
      await _settleBounded(tester);

      expect(find.text('第 12 周'), findsOneWidget);
      expect(find.text('仅本周'), findsOneWidget);

      // 桌面端点击下一周箭头
      await tester.tap(find.byTooltip('下一周'));
      await _settleBounded(tester);
      expect(seeded.schedule.currentWeek, 13);

      // 点击周次胶囊弹出 GlassModalSheet
      await tester.tap(find.byTooltip('选择教学周次'));
      await _settleBounded(tester);
      expect(find.text('切换教学周次'), findsOneWidget);

      // 选择第 12 周并关闭弹层
      await tester.tap(find.text('第 12 周').last);
      await _settleBounded(tester);
      expect(seeded.schedule.currentWeek, 12);

      // 点击液态玻璃更多菜单，验证收口至「设置与关于」后打开设置抽屉检查支持项
      await tester.tap(find.byTooltip('更多操作').first);
      await _settleBounded(tester);
      expect(find.text('设置与关于'), findsOneWidget);
      expect(find.text('减弱透明与动态模糊'), findsNothing);
      expect(find.text('查看诊断摘要'), findsNothing);
      expect(find.text('关于与法律条款'), findsNothing);
      await tester.tap(find.text('设置与关于'));
      await _settleBounded(tester);
      expect(find.text('减弱透明与动态模糊'), findsOneWidget);
      expect(find.text('查看诊断摘要'), findsOneWidget);
      expect(find.text('关于与法律条款'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await _settleBounded(tester);
      _expectNoException(tester);
    });

    testWidgets('reduce transparency toggle persists preference and degrades glass surfaces cleanly',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final seeded = await seedAllProviders(tester);
      final appearance = AppearanceProvider();

      await tester.pumpWidget(
        buildTestApp(
          schedule: seeded.schedule,
          grades: seeded.grades,
          exams: seeded.exams,
          appearance: appearance,
          brightness: Brightness.light,
        ),
      );
      await _settleBounded(tester);
      expect(appearance.reduceTransparency, isFalse);

      // 1. 打开更多菜单 -> 设置与关于，开启「减弱透明与动态模糊」
      await tester.tap(find.byTooltip('更多操作').first);
      await _settleBounded(tester);
      await tester.tap(find.text('设置与关于'));
      await _settleBounded(tester);
      await tester.tap(find.text('减弱透明与动态模糊'));
      await _settleBounded(tester);
      await tester.tap(find.byTooltip('关闭'));
      await _settleBounded(tester);

      expect(appearance.reduceTransparency, isTrue);
      expect(find.text('已开启「减弱透明与动态模糊」（高对比实心表面模式）'), findsOneWidget);
      final persistedTrue = await tester.runAsync(
        () => AppearanceProvider.loadReduceTransparency(),
      );
      expect(persistedTrue, isTrue);

      // 2. 在减弱透明模式下切换至成绩与考试页，验证无渲染异常
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
      );
      await _settleBounded(tester);
      expect(find.text('编译原理'), findsOneWidget);
      _expectNoException(tester);

      // 3. 再次通过设置抽屉切换恢复标准液态玻璃模式
      await tester.tap(find.byTooltip('更多操作').first);
      await _settleBounded(tester);
      await tester.tap(find.text('设置与关于'));
      await _settleBounded(tester);
      await tester.tap(find.text('减弱透明与动态模糊'));
      await _settleBounded(tester);
      await tester.tap(find.byTooltip('关闭'));
      await _settleBounded(tester);

      expect(appearance.reduceTransparency, isFalse);
      expect(find.text('已恢复标准液态玻璃透明效果'), findsOneWidget);
      final persistedFalse = await tester.runAsync(
        () => AppearanceProvider.loadReduceTransparency(),
      );
      expect(persistedFalse, isFalse);

      // 4. 验证 toggleReduceTransparency 与 resetToDefault 行为
      await tester.runAsync(() => appearance.toggleReduceTransparency());
      expect(appearance.reduceTransparency, isTrue);
      appearance.resetToDefault();
      expect(appearance.reduceTransparency, isFalse);
      _expectNoException(tester);
    });

    testWidgets(
      'HomeScreen lazily mounts tabs on first frame and XautApp uses shader-free minimal theme on Windows',
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 768));
        addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const XautApp(isLegalAccepted: true));
      await _settleBounded(tester);

      // 首帧仅挂载 Tab 0（课表页），不提前构建成绩页与考试页（含 offstage 检查）
      expect(find.byType(ScheduleScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(GradesScreen, skipOffstage: false), findsNothing);
      expect(find.byType(ExamsScreen, skipOffstage: false), findsNothing);

      // Windows 端默认锁定 GlassQuality.minimal（零自定义片段着色器），保障冷启动秒开
      final scheduleCtx = tester.element(find.byType(ScheduleScreen));
      expect(GlassTheme.of(scheduleCtx).data.light.quality, GlassQuality.minimal);
      expect(GlassTheme.of(scheduleCtx).data.dark.quality, GlassQuality.minimal);

      // 点击「成绩」后按需挂载并驻留
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
      );
      await _settleBounded(tester);
      expect(find.byType(GradesScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(ExamsScreen, skipOffstage: false), findsNothing);

      // 点击「考试」后按需挂载并保留前两页在 IndexedStack 中
      await tester.tap(
        find.descendant(of: find.byType(GlassTabBar), matching: find.text('考试')).first,
      );
      await _settleBounded(tester);
      expect(find.byType(ScheduleScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(GradesScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(ExamsScreen, skipOffstage: false), findsOneWidget);
      _expectNoException(tester);
    });

    testWidgets(
      'toggling reduce transparency on Android never remounts MaterialApp or resets back to LegalGateScreen',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // 模拟首次启动（isLegalAccepted=false）进入法律门禁，同意后通过 pushReplacement 进入 HomeScreen
        await tester.pumpWidget(const XautApp(isLegalAccepted: false));
        await _settleBounded(tester);
        expect(find.byType(LegalGateScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);

        final legalCtx = tester.element(find.byType(LegalGateScreen));
        Navigator.of(legalCtx).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        );
        await _settleBounded(tester);
        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);

        // 切换至成绩 Tab，验证切换「减弱透明与动态模糊」时路由栈与 Tab 状态均不丢失
        await tester.tap(
          find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
        );
        await _settleBounded(tester);
        expect(find.text('学业成绩与绩点'), findsOneWidget);

        // 1. 通过设置抽屉开启「减弱透明与动态模糊」
        await tester.tap(find.byTooltip('更多操作').first);
        await _settleBounded(tester);
        await tester.tap(find.text('设置与关于'));
        await _settleBounded(tester);
        await tester.tap(find.text('减弱透明与动态模糊'));
        await _settleBounded(tester);
        await tester.tap(find.byTooltip('关闭'));
        await _settleBounded(tester);

        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('学业成绩与绩点'), findsOneWidget);
        final gradesCtxOn = tester.element(find.byType(GradesScreen));
        expect(GlassTheme.of(gradesCtxOn).data.light.quality, GlassQuality.minimal);
        expect(GlassAccessibilityData.of(gradesCtxOn).reduceTransparency, isTrue);
        _expectNoException(tester);

        // 2. 再次通过设置抽屉关闭「减弱透明与动态模糊」恢复标准模式
        await tester.tap(find.byTooltip('更多操作').first);
        await _settleBounded(tester);
        await tester.tap(find.text('设置与关于'));
        await _settleBounded(tester);
        await tester.tap(find.text('减弱透明与动态模糊'));
        await _settleBounded(tester);
        await tester.tap(find.byTooltip('关闭'));
        await _settleBounded(tester);

        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('学业成绩与绩点'), findsOneWidget);
        final gradesCtxOff = tester.element(find.byType(GradesScreen));
        expect(
          GlassTheme.of(gradesCtxOff).data.light.quality,
          isNot(GlassQuality.minimal),
        );
        expect(GlassAccessibilityData.of(gradesCtxOff).reduceTransparency, isFalse);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'first-install and upgrade onboarding lets user pick Classic Material 3 or Liquid Glass and switch anytime without losing state',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // 1. 首次启动未同意协议时，绝不抢占法律门禁
        final freshStartup = await tester.runAsync(
          () => AppearanceProvider.loadStartupState(),
        );
        expect(freshStartup!.hasChosenUiStyle, isFalse);
        expect(freshStartup.uiStyle, AppUiStyle.liquidGlass);

        await tester.pumpWidget(
          const XautApp(
            isLegalAccepted: false,
            initialHasChosenUiStyle: false,
          ),
        );
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
        }
        expect(find.byType(CircularProgressIndicator), findsNothing);
        await _settleBounded(tester);
        expect(find.byType(LegalGateScreen), findsOneWidget);
        expect(find.byType(UiStylePickerDialog), findsNothing);

        // 2. 同意法律门禁进入 HomeScreen 后，自动弹出一次风格选择引导弹窗
        final legalCtx = tester.element(find.byType(LegalGateScreen));
        Navigator.of(legalCtx).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        );
        // 等待 HomeScreen 与各 Provider 完成异步初始化并弹出首帧引导弹窗
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          if (find.byType(UiStylePickerDialog).evaluate().isNotEmpty) break;
        }
        await _settleBounded(tester);
        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(UiStylePickerDialog), findsOneWidget);
        expect(find.text('选择你喜欢的界面风格'), findsOneWidget);

        // 3. 选择「经典样式（原 UI）」并确认，验证持久化且切为原生 NavigationBar
        await tester.tap(find.text('经典样式（原 UI）'));
        await _settleBounded(tester);
        await tester.tap(find.text('开始使用'));
        await _settleBounded(tester);

        expect(find.byType(UiStylePickerDialog), findsNothing);
        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(GlassTabBar), findsNothing);
        final savedAfterOnboarding = await tester.runAsync(
          () => AppearanceProvider.loadStartupState(),
        );
        expect(savedAfterOnboarding!.hasChosenUiStyle, isTrue);
        expect(savedAfterOnboarding.uiStyle, AppUiStyle.classicMaterial);

        // 4. 在经典模式下切换至考试 Tab，并打开原生 PopupMenuButton 验证菜单项
        await tester.tap(
          find.descendant(of: find.byType(NavigationBar), matching: find.text('考试')).first,
        );
        await _settleBounded(tester);
        expect(find.text('考试安排与考场'), findsOneWidget);

        await tester.tap(find.byTooltip('更多操作').first);
        await _settleBounded(tester);
        expect(find.text('设置与关于'), findsOneWidget);
        expect(find.text('切换界面风格'), findsNothing);
        await tester.tap(find.text('设置与关于'));
        await _settleBounded(tester);
        expect(find.text('切换界面风格'), findsOneWidget);
        // 经典模式下隐藏仅针对液态玻璃的「减弱透明与动态模糊」
        expect(find.text('减弱透明与动态模糊'), findsNothing);

        // 5. 设置抽屉内切回「液态玻璃（新）」，验证仍停留在考试 Tab 且不重置法律门禁
        await tester.tap(find.text('切换界面风格'));
        await _settleBounded(tester);
        expect(find.byType(UiStylePickerDialog), findsOneWidget);
        await tester.tap(find.text('液态玻璃（新）'));
        await _settleBounded(tester);
        await tester.tap(find.text('应用风格'));
        await _settleBounded(tester);

        expect(find.byType(LegalGateScreen), findsNothing);
        expect(find.byType(GlassTabBar), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.text('考试安排与考场'), findsOneWidget);
        final savedGlass = await tester.runAsync(
          () => AppearanceProvider.loadSavedUiStyle(),
        );
        expect(savedGlass, AppUiStyle.liquidGlass);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'Classic Material 3 UI renders all 3 tabs, bottom sheet, and wide desktop controls cleanly without overflow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(300, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final seeded = await seedAllProviders(tester);
        final appearance = AppearanceProvider(
          initialUiStyle: AppUiStyle.classicMaterial,
          initialHasChosenUiStyle: true,
        );

        await tester.pumpWidget(
          buildTestApp(
            schedule: seeded.schedule,
            grades: seeded.grades,
            exams: seeded.exams,
            appearance: appearance,
            brightness: Brightness.light,
            textScale: 1.4,
          ),
        );
        await _settleBounded(tester);

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(GlassTabBar), findsNothing);
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.text('仅本周'), findsOneWidget);
        _expectNoException(tester);

        // 切换至成绩与考试页，核验经典卡片、无溢出与零座位号红线
        await tester.tap(
          find.descendant(of: find.byType(NavigationBar), matching: find.text('成绩')).first,
        );
        await _settleBounded(tester);
        expect(find.text('学业成绩与绩点'), findsOneWidget);
        expect(find.text('编译原理'), findsOneWidget);
        _expectNoException(tester);

        await tester.tap(
          find.descendant(of: find.byType(NavigationBar), matching: find.text('考试')).first,
        );
        await _settleBounded(tester);
        expect(find.text('考试安排与考场'), findsOneWidget);
        expect(find.textContaining('座位号'), findsNothing);
        _expectNoException(tester);

        // 切回宽屏桌面（1.0x 缩放）验证经典周次翻页胶囊与原生 BottomSheet
        await tester.binding.setSurfaceSize(const Size(1024, 768));
        await tester.pumpWidget(
          buildTestApp(
            schedule: seeded.schedule,
            grades: seeded.grades,
            exams: seeded.exams,
            appearance: appearance,
            brightness: Brightness.dark,
            textScale: 1.0,
          ),
        );
        await _settleBounded(tester);
        await tester.tap(
          find.descendant(of: find.byType(NavigationBar), matching: find.text('课表')).first,
        );
        await _settleBounded(tester);
        await tester.tap(find.byTooltip('下一周'));
        await _settleBounded(tester);
        expect(seeded.schedule.currentWeek, 13);
        expect(find.text('回到本周'), findsOneWidget);

        await tester.tap(find.byTooltip('选择教学周次'));
        await _settleBounded(tester);
        expect(find.text('切换教学周次'), findsOneWidget);
        await tester.tap(find.text('第 12 周').last);
        await _settleBounded(tester);
        expect(seeded.schedule.currentWeek, 12);

        // 验证 resetToDefault 会重置风格与引导标志
        appearance.resetToDefault();
        expect(appearance.uiStyle, AppUiStyle.liquidGlass);
        expect(appearance.hasChosenUiStyle, isFalse);
        _expectNoException(tester);
      },
    );

    test(
      'Android runtime switch back to Liquid Glass warms shaders exactly once and retries after failure',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          int warmupCalls = 0;
          bool shouldFail = false;
          AppearanceProvider.debugShaderWarmupAction = () async {
            warmupCalls++;
            if (shouldFail) {
              throw StateError('shader compile failed');
            }
          };

          // 1. 失败时清除在途状态，不抛异常，后续可重试
          shouldFail = true;
          final fromClassic = AppearanceProvider(
            initialUiStyle: AppUiStyle.classicMaterial,
            initialHasChosenUiStyle: true,
          );
          await fromClassic.setUiStyle(AppUiStyle.liquidGlass);
          await AppearanceProvider.ensureLiquidGlassShadersWarmed();
          expect(warmupCalls, 2);
          expect(AppearanceProvider.debugLiquidGlassShadersWarmed, isFalse);

          // 2. 从经典样式切回标准液态玻璃：成功预热一次，重复切换不再触发
          shouldFail = false;
          await fromClassic.setUiStyle(AppUiStyle.classicMaterial);
          await fromClassic.setUiStyle(AppUiStyle.liquidGlass);
          await AppearanceProvider.ensureLiquidGlassShadersWarmed();
          expect(warmupCalls, 3);
          expect(AppearanceProvider.debugLiquidGlassShadersWarmed, isTrue);

          // 再次切到减弱透明再切回，不重复预热
          await fromClassic.setReduceTransparency(true);
          await fromClassic.setReduceTransparency(false);
          await fromClassic.setUiStyle(AppUiStyle.classicMaterial);
          await fromClassic.setUiStyle(AppUiStyle.liquidGlass);
          expect(warmupCalls, 3);

          // 3. 验证从减弱透明启动，关闭减弱透明时触发一次预热
          AppearanceProvider.resetShaderWarmupForTesting();
          warmupCalls = 0;
          AppearanceProvider.debugShaderWarmupAction = () async {
            warmupCalls++;
          };
          final fromReduced = AppearanceProvider(
            initialUiStyle: AppUiStyle.liquidGlass,
            initialReduceTransparency: true,
          );
          await fromReduced.setReduceTransparency(false);
          await AppearanceProvider.ensureLiquidGlassShadersWarmed();
          expect(warmupCalls, 1);
          expect(AppearanceProvider.debugLiquidGlassShadersWarmed, isTrue);
          await fromReduced.setReduceTransparency(true);
          await fromReduced.setReduceTransparency(false);
          expect(warmupCalls, 1);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'switching back from Classic to Liquid Glass keeps SnackBar above GlassTabBar so Grades tab is tappable',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const XautApp(
            isLegalAccepted: true,
            initialUiStyle: AppUiStyle.classicMaterial,
            initialHasChosenUiStyle: true,
          ),
        );
        await _settleBounded(tester);
        expect(find.byType(NavigationBar), findsOneWidget);

        await tester.tap(find.byTooltip('更多操作').first);
        await _settleBounded(tester);
        await tester.tap(find.text('设置与关于'));
        await _settleBounded(tester);
        await tester.tap(find.text('切换界面风格'));
        await _settleBounded(tester);
        await tester.tap(find.text('液态玻璃（新）'));
        await _settleBounded(tester);
        await tester.tap(find.text('应用风格'));
        await _settleBounded(tester);

        expect(find.byType(GlassTabBar), findsOneWidget);
        final snackFinder = find.byType(SnackBar);
        expect(snackFinder, findsOneWidget);
        final snackWidget = tester.widget<SnackBar>(snackFinder);
        final snackMargin = snackWidget.margin as EdgeInsets?;
        expect(snackMargin, isNotNull);
        expect(snackMargin!.bottom, greaterThanOrEqualTo(92));

        // 不隐藏 SnackBar，直接点击底部「成绩」Tab 验证不会被遮挡拦截
        await tester.tap(
          find.descendant(of: find.byType(GlassTabBar), matching: find.text('成绩')).first,
        );
        await _settleBounded(tester);
        expect(find.byType(GradesScreen), findsOneWidget);
        _expectNoException(tester);
      },
    );

    test(
      'Windows desktop never triggers Liquid Glass shader warmup on runtime switch',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        try {
          int warmupCalls = 0;
          AppearanceProvider.debugShaderWarmupAction = () async {
            warmupCalls++;
          };

          final appearance = AppearanceProvider(
            initialUiStyle: AppUiStyle.classicMaterial,
            initialReduceTransparency: true,
          );
          await appearance.setUiStyle(AppUiStyle.liquidGlass);
          await appearance.setReduceTransparency(false);
          await AppearanceProvider.ensureLiquidGlassShadersWarmed();

          expect(warmupCalls, 0);
          expect(AppearanceProvider.debugLiquidGlassShadersWarmed, isFalse);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'showAdaptiveSnackBar adds 92px floating margin only when LiquidGlassChromeScope has bottom tab bar',
      (tester) async {
        // 1. 液态玻璃主页作用域（hasBottomTabBar: true）下直接调用与经由 DiagnosticsDialog.show 打开
        await tester.pumpWidget(
          MaterialApp(
            home: LiquidGlassChromeScope(
              hasHostBackdrop: true,
              hasBottomTabBar: true,
              child: Scaffold(
                body: Builder(
                  builder: (ctx) => Column(
                    children: [
                      TextButton(
                        onPressed: () => showAdaptiveSnackBar(
                          ctx,
                          content: const Text('glass-direct'),
                        ),
                        child: const Text('trigger-direct'),
                      ),
                      TextButton(
                        onPressed: () => DiagnosticsDialog.show(ctx),
                        child: const Text('trigger-diag'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _settleBounded(tester);

        await tester.tap(find.text('trigger-direct'));
        await _settleBounded(tester);
        var snack = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snack.behavior, SnackBarBehavior.floating);
        expect((snack.margin as EdgeInsets?)?.bottom, 92);

        await tester.tap(find.text('trigger-diag'));
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
          if (find.text('复制到剪贴板').evaluate().isNotEmpty) break;
        }
        await _settleBounded(tester);
        await tester.tap(find.text('复制到剪贴板'));
        await _settleBounded(tester);
        snack = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snack.behavior, SnackBarBehavior.floating);
        expect((snack.margin as EdgeInsets?)?.bottom, 92);

        // 2. 无底部悬浮栏作用域（经典模式 / LegalGateScreen）不加 92px 留白
        await tester.pumpWidget(
          MaterialApp(
            home: LiquidGlassChromeScope(
              hasHostBackdrop: false,
              hasBottomTabBar: false,
              child: Scaffold(
                body: Builder(
                  builder: (ctx) => Column(
                    children: [
                      TextButton(
                        onPressed: () => showAdaptiveSnackBar(
                          ctx,
                          content: const Text('classic-direct'),
                        ),
                        child: const Text('trigger-classic'),
                      ),
                      TextButton(
                        onPressed: () => DiagnosticsDialog.show(ctx),
                        child: const Text('trigger-legal-diag'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await _settleBounded(tester);

        await tester.tap(find.text('trigger-classic'));
        await _settleBounded(tester);
        snack = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snack.behavior, isNull);
        expect(snack.margin, isNull);

        await tester.tap(find.text('trigger-legal-diag'));
        for (int i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 40));
          if (find.text('复制到剪贴板').evaluate().isNotEmpty) break;
        }
        await _settleBounded(tester);
        await tester.tap(find.text('复制到剪贴板'));
        await _settleBounded(tester);
        snack = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snack.behavior, isNull);
        expect(snack.margin, isNull);

        // 3. 核验首次引导文案已同步至「更多操作 → 设置与关于」
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: UiStylePickerDialog(
                isOnboarding: true,
                initialStyle: AppUiStyle.liquidGlass,
              ),
            ),
          ),
        );
        await _settleBounded(tester);
        expect(find.textContaining('右上角「更多操作 → 设置与关于」中切换'), findsOneWidget);
        _expectNoException(tester);
      },
    );
  });
}

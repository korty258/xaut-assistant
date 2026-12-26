// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xaut_app/main.dart';
import 'package:xaut_app/models/course.dart';
import 'package:xaut_app/models/grade.dart';
import 'package:xaut_app/providers/appearance_provider.dart';
import 'package:xaut_app/providers/grades_provider.dart';
import 'package:xaut_app/providers/schedule_provider.dart';
import 'package:xaut_app/screens/grades_screen.dart';
import 'package:xaut_app/screens/legal_gate_screen.dart';
import 'package:xaut_app/screens/schedule_screen.dart';
import 'package:xaut_app/screens/webview_login_screen.dart';
import 'package:xaut_app/services/app_crypto_service.dart';
import 'package:xaut_app/services/diagnostics_service.dart';
import 'package:xaut_app/services/parser_service.dart';
import 'package:xaut_app/widgets/course_detail_dialog.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('XautApp basic smoke test', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const XautApp());
      await tester.pump();
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byType(IndexedStack).evaluate().isNotEmpty) break;
      }
    });
    expect(find.byType(XautApp), findsOneWidget);
  });

  testWidgets('LegalGateScreen tab switching keeps independent scroll views via IndexedStack', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(
        home: LegalGateScreen(isGate: true),
      ));
      await tester.pump();
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byType(IndexedStack).evaluate().isNotEmpty) break;
      }
    });

    expect(find.byType(LegalGateScreen), findsOneWidget);
    expect(find.text('用户协议'), findsOneWidget);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('免责声明'), findsOneWidget);
    expect(find.byType(IndexedStack), findsOneWidget);

    // Tap '免责声明' tab
    await tester.tap(find.text('免责声明'));
    await tester.pump();

    final indexedStack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(indexedStack.index, equals(2));
  });

  testWidgets('LegalGateScreen requires reading all 3 documents to unlock consent checkbox', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(
        home: LegalGateScreen(isGate: true),
      ));
      await tester.pump();
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byType(IndexedStack).evaluate().isNotEmpty) break;
      }
    });

    // Checkbox is initially disabled because not all docs are read
    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.onChanged, isNull);

    // Agree button is initially disabled
    final agreeButton = tester.widget<FilledButton>(find.widgetWithText(FilledButton, '同意并继续'));
    expect(agreeButton.onPressed, isNull);

    // Prompt shows remaining unread docs
    expect(find.textContaining('请完整滑动阅读全部 3 份条款至底部以解锁同意'), findsOneWidget);
  });

  testWidgets('CourseDetailDialog renders safely even with empty weeks', (WidgetTester tester) async {
    const emptyWeeksCourse = Course(
      name: '测试未知课程',
      teacher: '',
      room: '',
      day: 1,
      startSection: 1,
      stepCount: 2,
      weeks: [],
      rawWeekStr: '',
    );

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: CourseDetailDialog(
          initialCourse: emptyWeeksCourse,
          currentWeek: 9,
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('测试未知课程'), findsOneWidget);
    expect(find.text('未排具体周次/待定'), findsOneWidget);
    expect(find.text('我知道了'), findsOneWidget);
  });
  testWidgets('LegalGateScreen in about mode (isGate: false) provides 4 tabs including 开源致谢 and license page access', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(
        home: LegalGateScreen(isGate: false),
      ));
      await tester.pump();
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byType(IndexedStack).evaluate().isNotEmpty) break;
      }
    });

    expect(find.byType(LegalGateScreen), findsOneWidget);
    expect(find.text('用户协议'), findsOneWidget);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('免责声明'), findsOneWidget);
    expect(find.text('开源致谢'), findsOneWidget);
    expect(find.text('开源许可库'), findsOneWidget);

    // 诊断与问题反馈按钮在常驻底栏立即可见，无需切换 Tab 或滚动到底部
    final diagBtn = find.text('查看并复制诊断摘要');
    expect(diagBtn, findsOneWidget);
    expect(find.text('复制开源仓库 / 问题反馈地址'), findsOneWidget);

    await tester.tap(diagBtn);
    await tester.pumpAndSettle();
    expect(find.text('客户端脱敏诊断摘要'), findsOneWidget);
    expect(find.text('运行环境'), findsOneWidget);
    expect(find.text('模块本地同步时间'), findsOneWidget);
    expect(find.text('最近一次教务同步遥测'), findsOneWidget);
    expect(find.textContaining('### 金花助手'), findsNothing);
    expect(find.text('复制到剪贴板'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    // Tap '开源致谢' tab
    await tester.tap(find.text('开源致谢'));
    await tester.pump();

    final indexedStack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(indexedStack.index, equals(3));
    expect(find.text('打开全量开源组件许可证页面 (LicensePage)'), findsOneWidget);
  });

  testWidgets('ScheduleScreen overflow menu provides direct access to diagnostics dialog', (WidgetTester tester) async {
    AppCryptoService.allowInMemoryTestKey = true;
    addTearDown(() {
      AppCryptoService.resetForTesting();
      DiagnosticsService.resetForTesting();
    });

    DiagnosticsService.recordSyncEvent(
      triggerMode: 'full_sync',
      durationMs: 1280,
      coursesStatus: SyncModuleStatus.ok,
      gradesStatus: SyncModuleStatus.error,
      examsStatus: SyncModuleStatus.empty,
      gradesError: const FormatException('unexpected table markup'),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ScheduleProvider(),
        child: const MaterialApp(home: ScheduleScreen()),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text('设置与关于'), findsOneWidget);
    expect(find.text('查看诊断摘要'), findsNothing);
    expect(find.text('关于与法律条款'), findsNothing);

    await tester.tap(find.text('设置与关于'));
    await tester.pumpAndSettle();

    expect(find.text('查看诊断摘要'), findsOneWidget);
    expect(find.text('关于与法律条款'), findsOneWidget);

    await tester.tap(find.text('查看诊断摘要'));
    await tester.pumpAndSettle();

    expect(find.text('客户端脱敏诊断摘要'), findsOneWidget);
    expect(find.text('正常 (ok)'), findsOneWidget);
    expect(find.text('异常 (error)'), findsOneWidget);
    expect(find.text('无数据 (empty)'), findsOneWidget);
    expect(find.textContaining('FormatException'), findsOneWidget);
    expect(find.textContaining('### 金花助手'), findsNothing);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
  });

  test('WebViewLoginScreen.isAllowedUrl strictly enforces HTTPS and xaut.edu.cn domain', () {
    expect(WebViewLoginScreen.isAllowedUrl('https://jwgl.xaut.edu.cn/jsxsd/'), isTrue);
    expect(WebViewLoginScreen.isAllowedUrl('https://ids.xaut.edu.cn/authserver/login'), isTrue);
    expect(WebViewLoginScreen.isAllowedUrl('https://xaut.edu.cn'), isTrue);
    expect(WebViewLoginScreen.isAllowedUrl('about:blank'), isTrue);
    // Plaintext HTTP must be strictly rejected
    expect(WebViewLoginScreen.isAllowedUrl('http://jwgl.xaut.edu.cn/jsxsd/'), isFalse);
    expect(WebViewLoginScreen.isAllowedUrl('http://ids.xaut.edu.cn/'), isFalse);
    // Off-campus domain must be rejected
    expect(WebViewLoginScreen.isAllowedUrl('https://www.baidu.com'), isFalse);
    expect(WebViewLoginScreen.isAllowedUrl('https://phishing-xaut.edu.cn.evil.com'), isFalse);
  });

  testWidgets('GradesScreen hides missing GPA sentinel (-1.0) as -- while preserving 0.0 and positive GPA', (WidgetTester tester) async {
    AppCryptoService.allowInMemoryTestKey = true;
    addTearDown(() => AppCryptoService.resetForTesting());

    final gradesProvider = GradesProvider();
    final appearanceProvider = AppearanceProvider();

    await tester.runAsync(() async {
      for (int i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (!gradesProvider.isLoading) break;
      }
      await gradesProvider.updateGrades(const [
        GradeItem(
          semester: '2026-2027-1',
          courseCode: 'MIL1001',
          courseName: '军事理论',
          score: '合格',
          credit: 2.0,
          gpa: -1.0,
          category: '必修',
          examType: '考查',
        ),
        GradeItem(
          semester: '2026-2027-1',
          courseCode: 'MATH1002',
          courseName: '离散数学',
          score: '60',
          credit: 3.0,
          gpa: 0.0,
          category: '必修',
          examType: '补考',
        ),
        GradeItem(
          semester: '2026-2027-1',
          courseCode: 'CS1003',
          courseName: '程序设计',
          score: '87',
          credit: 4.0,
          gpa: 4.2,
          category: '必修',
          examType: '考试',
        ),
      ]);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppearanceProvider>.value(value: appearanceProvider),
          ChangeNotifierProvider<GradesProvider>.value(value: gradesProvider),
        ],
        child: const MaterialApp(home: GradesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('绩点: --'), findsOneWidget);
    expect(find.text('绩点: 0.0'), findsOneWidget);
    expect(find.text('绩点: 4.2'), findsOneWidget);
    expect(find.textContaining('绩点: -1'), findsNothing);
    expect(find.textContaining('-1.0'), findsNothing);
  });
}

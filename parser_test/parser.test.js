const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { JSDOM } = require('jsdom');

// 引入被测解析器生产套件
const parser = require('../xaut_app/assets/js/qiangzhi_parser.js');

function loadDomFixture(filename) {
  const filePath = path.join(__dirname, 'fixtures', filename);
  const html = fs.readFileSync(filePath, 'utf8');
  const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/' });
  return dom.window.document;
}

test('1. 课表解析回归测试 (parseQiangZhiCourses)', async (t) => {
  await t.test('完整样本 (timetable_full.html) 能够正确提取课程、连排及过滤伪课程', () => {
    const doc = loadDomFixture('timetable_full.html');
    const courses = parser.parseQiangZhiCourses(doc);

    // 应该严格解析出 6 门有效课程
    assert.equal(courses.length, 6, `预期 6 门课程，实际解析到 ${courses.length} 门`);

    // 1. 高等数学(上) - 星期一 1-2 节
    const math = courses.find(c => c.name === '高等数学(上)');
    assert.ok(math, '未能找到高等数学(上)');
    assert.equal(math.day, 1);
    assert.equal(math.startSection, 1);
    assert.equal(math.stepCount, 2);
    assert.equal(math.teacher, '张老师');
    assert.equal(math.room, '教1-301');
    assert.deepEqual(math.weeks, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]);

    // 2. 单双周叠排测试 - 星期三 1-2 节
    const physics = courses.find(c => c.name === '大学物理(一)');
    assert.ok(physics, '未能找到大学物理(一)');
    assert.equal(physics.day, 3);
    assert.equal(physics.startSection, 1);
    assert.equal(physics.stepCount, 2);
    assert.deepEqual(physics.weeks, [1, 3, 5, 7, 9, 11, 13, 15]);

    const english = courses.find(c => c.name === '大学英语(三)');
    assert.ok(english, '未能找到大学英语(三)');
    assert.equal(english.day, 3);
    assert.equal(english.startSection, 1);
    assert.equal(english.stepCount, 2);
    assert.deepEqual(english.weeks, [2, 4, 6, 8, 10, 12, 14, 16]);

    // 3. 4 节连排测试 - 星期四 7-10 节 [07-08-09-10节]
    const circuit = courses.find(c => c.name === '电路基础实验');
    assert.ok(circuit, '未能找到电路基础实验');
    assert.equal(circuit.day, 4);
    assert.equal(circuit.startSection, 7);
    assert.equal(circuit.stepCount, 4); // 验证 4 节连排
    assert.deepEqual(circuit.weeks, [15, 16]); // 验证节次 7-10 未被误当作周次

    // 4. 晚间第 6 大节测试 - 星期五 11-13 节 (3 小节)
    const policy = courses.find(c => c.name === '形势与政策');
    assert.ok(policy, '未能找到形势与政策');
    assert.equal(policy.day, 5);
    assert.equal(policy.startSection, 11);
    assert.equal(policy.stepCount, 3);
    assert.deepEqual(policy.weeks, [1, 2, 3, 4, 5, 6, 7, 8]);

    // 5. 校验防坑点：
    // - .kbcontent1 简版未被提取导致重复
    const mathCount = courses.filter(c => c.name === '高等数学(上)').length;
    assert.equal(mathCount, 1, '高等数学(上) 不应出现重复记录');

    // - 二维码 .item-box 未残留
    const hasEwmck = courses.some(c => JSON.stringify(c).includes('ewmck'));
    assert.equal(hasEwmck, false, '二维码残留不应出现在解析结果中');

    // - 表尾实践教学环节/备注未误入伪课程
    const hasRemark = courses.some(c => c.name.includes('金工实习') || c.name.includes('备注'));
    assert.equal(hasRemark, false, '表尾备注/未排时间课程不应作为课表条目提取');
  });

  await t.test('空白样本 (timetable_empty.html) 返回空数组', () => {
    const doc = loadDomFixture('timetable_empty.html');
    const courses = parser.parseQiangZhiCourses(doc);
    assert.deepEqual(courses, []);
  });

  await t.test('登录页负例 (login_page.html) 返回空数组且不抛出异常', () => {
    const doc = loadDomFixture('login_page.html');
    const courses = parser.parseQiangZhiCourses(doc);
    assert.deepEqual(courses, []);
  });
});

test('2. 成绩解析回归测试 (parseQiangZhiGrades)', async (t) => {
  await t.test('混合制样本 (grades_mixed.html) 能够正确抽取各列原始数据（包含百分制、等级制与缓考）', () => {
    const doc = loadDomFixture('grades_mixed.html');
    const result = parser.parseQiangZhiGrades(doc);

    assert.ok(result.grades, 'grades 字段应存在');
    assert.equal(result.grades.length, 6, '应解析出 6 条成绩记录');

    // 验证各列原始数据抽取精度（GPA与学分折算统一交由Dart端GradeCalculator处理）
    assert.equal(result.grades[0].courseName, '高等数学(上)');
    assert.equal(result.grades[0].score, '88');
    assert.equal(result.grades[0].credit, 4.0);

    assert.equal(result.grades[1].courseName, '大学英语(三)');
    assert.equal(result.grades[1].score, '优');
    assert.equal(result.grades[1].credit, 3.0);

    assert.equal(result.grades[4].courseName, '军事理论');
    assert.equal(result.grades[4].score, '合格');
    assert.equal(result.grades[4].credit, 2.0);

    assert.equal(result.grades[5].courseName, '创新创业实践');
    assert.equal(result.grades[5].score, '缓考');
    assert.equal(result.grades[5].credit, 1.0);
  });

  await t.test('缺失/非数值 GPA 单元格输出 -1 哨兵，显式 "0" 保留为 0', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr>
            <th>序号</th><th>开课学期</th><th>课程编号</th><th>课程名称</th>
            <th>成绩</th><th>学分</th><th>绩点</th><th>课程属性</th><th>考试性质</th>
          </tr>
          <tr>
            <td>1</td><td>2025-2026-2</td><td>CS301</td><td>算法分析</td>
            <td>88</td><td>3.0</td><td></td><td>必修</td><td>正常考试</td>
          </tr>
          <tr>
            <td>2</td><td>2025-2026-2</td><td>CS302</td><td>体系结构</td>
            <td>65</td><td>2.0</td><td>0</td><td>必修</td><td>补考一</td>
          </tr>
          <tr>
            <td>3</td><td>2025-2026-2</td><td>CS303</td><td>学术写作</td>
            <td>优</td><td>1.0</td><td>--</td><td>选修</td><td>正常考试</td>
          </tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list' });
    const result = parser.parseQiangZhiGrades(dom.window.document);

    assert.equal(result.grades.length, 3);
    assert.equal(result.grades[0].gpa, -1);
    assert.equal(result.grades[1].gpa, 0);
    assert.equal(result.grades[2].gpa, -1);
  });

  await t.test('登录页负例 (login_page.html) 返回空成绩与空统计', () => {
    const doc = loadDomFixture('login_page.html');
    const result = parser.parseQiangZhiGrades(doc);
    assert.deepEqual(result.grades, []);
    assert.deepEqual(result.summary, {});
  });

  await t.test('含 >= 3 单元格的短行/colspan 提示行与缺尾列课程行不崩溃且正确提取', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr>
            <th>序号</th><th>开课学期</th><th>课程名称</th>
            <th>成绩</th><th>学分</th><th>绩点</th><th>考核方式</th>
          </tr>
          <tr>
            <td>注：</td><td>本行仅含三个单元格</td><td colspan="5">统计说明占位</td>
          </tr>
          <tr>
            <td>1</td><td>2026-2027-1</td><td>大学物理(上)</td>
            <td>88</td><td>4.0</td>
          </tr>
          <tr>
            <td>2</td><td>2026-2027-1</td><td>高等数学(上)</td>
            <td>92</td><td>5.0</td><td>4.2</td><td>考试</td>
          </tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list' });
    const result = parser.parseQiangZhiGrades(dom.window.document);

    assert.equal(result.grades.length, 2);
    assert.equal(result.grades[0].courseName, '大学物理(上)');
    assert.equal(result.grades[0].score, '88');
    assert.equal(result.grades[0].gpa, -1);
    assert.equal(result.grades[0].examType, '');
    assert.equal(result.grades[1].courseName, '高等数学(上)');
    assert.equal(result.grades[1].gpa, 4.2);
  });
});

test('3. 考试安排解析回归测试 (parseQiangZhiExams)', async (t) => {
  await t.test('考试列表样本 (exams_list.html) 正确提取，且绝对不包含座位号', () => {
    const doc = loadDomFixture('exams_list.html');
    const exams = parser.parseQiangZhiExams(doc);

    assert.equal(exams.length, 2);
    assert.equal(exams[0].courseName, '高等数学(上)');
    assert.equal(exams[0].campus, '金花校区');
    assert.equal(exams[0].room, '教1-201');
    assert.equal(exams[0].examTime, '2026-12-25 09:00-11:00');

    // 红线校验：绝不可输出 seat / 座位号
    for (const exam of exams) {
      assert.equal(exam.seat, undefined);
      assert.equal(exam.seatNumber, undefined);
      assert.equal(exam.zwh, undefined);
    }
  });

  await t.test('登录页负例 (login_page.html) 返回空考试列表', () => {
    const doc = loadDomFixture('login_page.html');
    const exams = parser.parseQiangZhiExams(doc);
    assert.deepEqual(exams, []);
  });

  await t.test('外层布局 table 嵌套与带前置横幅行的考试表格正确解析', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <table width="100%">
          <tr><td>查询条件：课程名称 / 考试时间</td></tr>
          <tr><td>
            <table id="dataList">
              <tr><td colspan="7">2026-2027-1 学生考试安排表</td></tr>
              <tr>
                <th>序号</th><th>校区</th><th>考试场次</th><th>课程代码</th>
                <th>考试课程</th><th>授课教师</th><th>监考教师</th><th>考试时间</th><th>教室</th>
              </tr>
              <tr>
                <td>1</td><td>金花校区</td><td>期末第1场</td><td>CS201</td>
                <td>数据结构</td><td>王老师</td><td>赵老师</td><td>2027-01-05 09:00-11:00</td><td>教2-305</td>
              </tr>
            </table>
          </td></tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/xsks/xsksap_list' });
    const exams = parser.parseQiangZhiExams(dom.window.document);
    assert.equal(exams.length, 1);
    assert.equal(exams[0].courseName, '数据结构');
    assert.equal(exams[0].teacher, '王老师');
    assert.equal(exams[0].room, '教2-305');
  });

  await t.test('考试表格含少于表头列数的短行时不越界崩溃且正确解析后续行', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr>
            <th>序号</th><th>校区</th><th>考试场次</th><th>课程代码</th>
            <th>考试课程</th><th>授课教师</th><th>考试时间</th><th>教室</th>
          </tr>
          <tr>
            <td>说明</td><td>短行只有三格</td><td colspan="6">请提前15分钟候考</td>
          </tr>
          <tr>
            <td>1</td><td>曲江校区</td><td>期末第2场</td><td>MATH102</td>
            <td>线性代数</td><td>李老师</td><td>2027-01-08 14:30-16:30</td><td>教3-102</td>
          </tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/xsks/xsksap_list' });
    const exams = parser.parseQiangZhiExams(dom.window.document);
    assert.equal(exams.length, 1);
    assert.equal(exams[0].courseName, '线性代数');
    assert.equal(exams[0].room, '教3-102');
  });
});

test('4. 教学周与学期识别回归测试 (parseQiangZhiTeachingWeek)', async (t) => {
  await t.test('首页顶栏样本 (home_week_banner.html) 正确识别周次与学期', () => {
    const doc = loadDomFixture('home_week_banner.html');
    const weekInfo = parser.parseQiangZhiTeachingWeek(doc);

    assert.equal(weekInfo.currentWeek, 9);
    assert.equal(weekInfo.semester, '2026-2027-1');
  });

  await t.test('学期下拉框含前置空选项 "---请选择---" 时仍能正确识别 option[selected]', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <select name="xqlbmc"><option value="" selected="selected">---请选择---</option></select>
        <select id="xnxq01id" name="xnxq01id">
          <option value="">---请选择---</option>
          <option value="2026-2027-1" selected="selected">2026-2027-1</option>
        </select>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/xskb/xskb_list.do' });
    const weekInfo = parser.parseQiangZhiTeachingWeek(dom.window.document, false);
    assert.equal(weekInfo.semester, '2026-2027-1');
  });

  await t.test('登录页负例 (login_page.html) 周次为 null 且不抛出异常', () => {
    const doc = loadDomFixture('login_page.html');
    const weekInfo = parser.parseQiangZhiTeachingWeek(doc);

    assert.equal(weekInfo.currentWeek, null);
    assert.equal(weekInfo.semester, '');
  });
});

test('5. 复杂周次解析回归测试 (parseWeeks)', async (t) => {
  await t.test('混合单双周格式: "1-4单周,5-8周"', () => {
    assert.deepEqual(parser.parseWeeks('1-4单周,5-8周'), [1, 3, 5, 6, 7, 8]);
  });

  await t.test('前导无修饰继承末尾单周: "1-3,5-7单周"', () => {
    assert.deepEqual(parser.parseWeeks('1-3,5-7单周'), [1, 3, 5, 7]);
  });

  await t.test('前后不同单双周: "1-8单周,9-16双周"', () => {
    assert.deepEqual(parser.parseWeeks('1-8单周,9-16双周'), [1, 3, 5, 7, 10, 12, 14, 16]);
  });

  await t.test('含节次中括号混入: "1-4单周,5-8周[01-02节]"', () => {
    assert.deepEqual(parser.parseWeeks('1-4单周,5-8周[01-02节]'), [1, 3, 5, 6, 7, 8]);
  });
});

function loadSyncScriptTemplates() {
  const parserDir = path.join(__dirname, '../xaut_app/lib/services/parser');
  const fragmentsCode = fs.readFileSync(path.join(parserDir, 'sync_script_fragments.dart'), 'utf8');
  const examFragmentCode = fs.readFileSync(path.join(parserDir, 'exam_sync_script_fragment.dart'), 'utf8');
  const builderCode = fs.readFileSync(path.join(parserDir, 'sync_script_builder.dart'), 'utf8');

  const extractTriple = (source, pattern, label) => {
    const match = source.match(pattern);
    assert.ok(match, `未能提取 ${label}`);
    return match[1];
  };

  const originGuardJs = extractTriple(
    fragmentsCode,
    /static const String originGuardJs = r?'''([\s\S]*?)''';/,
    'originGuardJs'
  );
  const checkAuthJs = extractTriple(
    fragmentsCode,
    /static const String checkAuthJs = r?'''([\s\S]*?)''';/,
    'checkAuthJs'
  );
  const postToFlutterJs = extractTriple(
    fragmentsCode,
    /static const String postToFlutterJs = r?'''([\s\S]*?)''';/,
    'postToFlutterJs'
  );
  const bridgeRuntimeJs = extractTriple(
    fragmentsCode,
    /static const String bridgeRuntimeJs = r?'''([\s\S]*?)''';/,
    'bridgeRuntimeJs'
  );
  const examScheduleAsyncJs = extractTriple(
    examFragmentCode,
    /static const String examScheduleAsyncJs = r?'''([\s\S]*?)''';/,
    'examScheduleAsyncJs'
  );
  const preludeTemplate = extractTriple(
    builderCode,
    /static String buildBridgePreludeJs[\s\S]*?return '''([\s\S]*?)''';/,
    'buildBridgePreludeJs'
  );
  const runtimeTemplate = extractTriple(
    builderCode,
    /static String buildPostGuardRuntimeJs[\s\S]*?return '''([\s\S]*?)''';/,
    'buildPostGuardRuntimeJs'
  );
  const syncAllTemplate = extractTriple(
    builderCode,
    /static Future<String> buildSyncAllInjectionScript[\s\S]*?return '''([\s\S]*?)''';/,
    'buildSyncAllInjectionScript'
  );
  const gradesTemplate = extractTriple(
    builderCode,
    /static Future<String> buildGradesInjectionScript[\s\S]*?return '''([\s\S]*?)''';/,
    'buildGradesInjectionScript'
  );
  const weekDetectTemplate = extractTriple(
    builderCode,
    /static Future<String> buildWeekDetectScript[\s\S]*?return '''([\s\S]*?)''';/,
    'buildWeekDetectScript'
  );
  const courseTemplate = extractTriple(
    builderCode,
    /static Future<String> buildCourseInjectionScript[\s\S]*?return '''([\s\S]*?)''';/,
    'buildCourseInjectionScript'
  );
  const examsTemplate = extractTriple(
    builderCode,
    /static Future<String> buildExamsInjectionScript[\s\S]*?return '''([\s\S]*?)''';/,
    'buildExamsInjectionScript'
  );

  function buildPreludeJs(requestId, timeoutMs = 30000) {
    return preludeTemplate
      .replace(/\$safeRequestId/g, JSON.stringify(requestId))
      .replace(/\$timeoutMs/g, String(timeoutMs))
      .replace(/\$\{SyncScriptFragments\.postToFlutterJs\}/g, postToFlutterJs);
  }

  function buildRuntimeJs() {
    return runtimeTemplate
      .replace(/\$\{SyncScriptFragments\.bridgeRuntimeJs\}/g, bridgeRuntimeJs)
      .replace(/\$checkAuthJs/g, checkAuthJs)
      .replace(/\$\{ExamSyncScriptFragment\.examScheduleAsyncJs\}/g, examScheduleAsyncJs);
  }

  function buildHelperJs(requestId, timeoutMs = 30000) {
    return `${buildPreludeJs(requestId, timeoutMs)}\n${buildRuntimeJs()}`;
  }

  function assembleScript(template, requestId, parserJsCode, timeoutMs = 30000) {
    return template
      .replace(/\$preludeJs/g, buildPreludeJs(requestId, timeoutMs))
      .replace(/\$originGuardJs/g, originGuardJs)
      .replace(/\$jsCode/g, parserJsCode)
      .replace(/\$runtimeJs/g, buildRuntimeJs())
      .replace(/\\\$/g, '$');
  }

  return {
    originGuardJs,
    checkAuthJs,
    buildPreludeJs,
    buildRuntimeJs,
    buildHelperJs,
    assembleScript,
    syncAllTemplate,
    gradesTemplate,
    weekDetectTemplate,
    courseTemplate,
    examsTemplate,
  };
}

test('6. 考试异步拉取状态机回归测试 (fetchExamScheduleAsync)', async (t) => {
  const { buildHelperJs } = loadSyncScriptTemplates();
  const parserJsPath = path.join(__dirname, '../xaut_app/assets/js/qiangzhi_parser.js');
  const parserJsCode = fs.readFileSync(parserJsPath, 'utf8');

  function setupSandbox({ currentUrl = 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html', documentHtml = '<!DOCTYPE html><html><body></body></html>', fetchHandler } = {}) {
    const dom = new JSDOM(documentHtml, {
      url: currentUrl,
      runScripts: 'dangerously',
    });
    const win = dom.window;

    win.fetch = async (url, init = {}) => {
      if (fetchHandler) {
        return fetchHandler(url, init);
      }
      return { ok: false, status: 500, text: async () => '' };
    };

    win.eval(parserJsCode);

    let helperJs = buildHelperJs('test_req_exam', 30000);
    helperJs += '\nwindow.fetchExamScheduleAsync = fetchExamScheduleAsync;';
    win.eval(helperJs);

    return { win, dom };
  }

  await t.test('场景1: 查询页返回含空 #dataList 表壳，后续 xsksap_list 网络全部失败 -> status 必须为 error 并保留缓存', async () => {
    const queryHtmlWithEmptyShell = `
      <!DOCTYPE html><html><body>
        <select name="xnxqid"><option value="2026-2027-1" selected>2026-2027-1</option></select>
        <table id="dataList"></table>
      </body></html>
    `;
    const { win } = setupSandbox({
      fetchHandler: async (url, init) => {
        if (url.includes('/jsxsd/xsks/xsksap_query')) {
          return { ok: true, status: 200, text: async () => queryHtmlWithEmptyShell };
        }
        return { ok: false, status: 500, text: async () => '' };
      }
    });

    const res = await win.fetchExamScheduleAsync('', [], 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html');
    assert.equal(res.status, 'error');
    assert.equal(res.exams.length, 0);
    assert.ok(res.error && res.error.includes('考试安排网络请求失败'));
  });

  await t.test('场景2: 当前页存在空 #dataList 表壳，网络兜底全部失败 -> status 必须为 error 绝不误判 empty', async () => {
    const currentDocHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList"></table>
      </body></html>
    `;
    const { win } = setupSandbox({
      currentUrl: 'https://jwgl.xaut.edu.cn/jsxsd/xsks/xsksap_query',
      documentHtml: currentDocHtml,
      fetchHandler: async (url, init) => {
        return { ok: false, status: 502, text: async () => '' };
      }
    });

    const res = await win.fetchExamScheduleAsync('', [], 'https://jwgl.xaut.edu.cn/jsxsd/xsks/xsksap_query');
    assert.equal(res.status, 'error');
    assert.equal(res.exams.length, 0);
    assert.ok(res.error && res.error.includes('考试安排网络请求失败'));
  });

  await t.test('场景3: 查询页与权威列表页均成功，且列表页返回合法表头但无记录的空表 -> status 为 empty', async () => {
    const queryHtml = `
      <!DOCTYPE html><html><body>
        <select name="xnxqid"><option value="2026-2027-1" selected>2026-2027-1</option></select>
      </body></html>
    `;
    const authoritativeEmptyListHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr><th>序号</th><th>校区</th><th>课程名称</th><th>考试时间</th><th>考场</th></tr>
        </table>
      </body></html>
    `;
    const { win } = setupSandbox({
      fetchHandler: async (url, init) => {
        if (url.includes('/jsxsd/xsks/xsksap_query')) {
          return { ok: true, status: 200, text: async () => queryHtml };
        }
        if (url.includes('/jsxsd/xsks/xsksap_list')) {
          return { ok: true, status: 200, text: async () => authoritativeEmptyListHtml };
        }
        return { ok: false, status: 404, text: async () => '' };
      }
    });

    const res = await win.fetchExamScheduleAsync('', [], 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html');
    assert.equal(res.status, 'empty');
    assert.equal(res.exams.length, 0);
    assert.equal(res.error, null);
  });

  await t.test('场景4: 第一个候选学期失败但第二个候选学期成功返回数据 -> status 成功 ok 且不被前序失败掩盖', async () => {
    const queryHtml = `
      <!DOCTYPE html><html><body>
        <select name="xnxqid"><option value="2026-2027-1" selected>2026-2027-1</option></select>
      </body></html>
    `;
    const validExamsHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr><th>序号</th><th>校区</th><th>课程名称</th><th>考试时间</th><th>考场</th></tr>
          <tr><td>1</td><td>金花校区</td><td>大学物理</td><td>2027-01-10 09:00-11:00</td><td>教1-101</td></tr>
        </table>
      </body></html>
    `;
    const { win } = setupSandbox({
      fetchHandler: async (url, init) => {
        if (url.includes('/jsxsd/xsks/xsksap_query')) {
          return { ok: true, status: 200, text: async () => queryHtml };
        }
        if (url.includes('2026-2027-1') || (init.body && init.body.includes('2026-2027-1'))) {
          return { ok: false, status: 500, text: async () => '' };
        }
        if (url.includes('2025-2026-2') || (init.body && init.body.includes('2025-2026-2'))) {
          return { ok: true, status: 200, text: async () => validExamsHtml };
        }
        return { ok: false, status: 404, text: async () => '' };
      }
    });

    const res = await win.fetchExamScheduleAsync('2025-2026-2', [], 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html');
    assert.equal(res.status, 'ok');
    assert.equal(res.exams.length, 1);
    assert.equal(res.exams[0].courseName, '大学物理');
    assert.equal(res.error, null);
  });

  await t.test('场景5: 所有候选学期均无数据，但存在一次传输失败 -> 必须返回 error 严防弱网误清空缓存', async () => {
    const queryHtml = `
      <!DOCTYPE html><html><body>
        <select name="xnxqid"><option value="2026-2027-1" selected>2026-2027-1</option></select>
      </body></html>
    `;
    const authoritativeEmptyListHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr><th>序号</th><th>校区</th><th>课程名称</th><th>考试时间</th><th>考场</th></tr>
        </table>
      </body></html>
    `;
    const { win } = setupSandbox({
      fetchHandler: async (url, init) => {
        if (url.includes('/jsxsd/xsks/xsksap_query')) {
          return { ok: true, status: 200, text: async () => queryHtml };
        }
        if (init.method === 'GET' && url.includes('2026-2027-1')) {
          return { ok: false, status: 504, text: async () => '' };
        }
        return { ok: true, status: 200, text: async () => authoritativeEmptyListHtml };
      }
    });

    const res = await win.fetchExamScheduleAsync('', [], 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html');
    assert.equal(res.status, 'error');
    assert.equal(res.exams.length, 0);
    assert.ok(res.error && res.error.includes('考试安排网络请求失败'));
  });

  await t.test('场景6: 所有候选学期请求全部成功且均为权威空表（零传输失败） -> status 为 empty', async () => {
    const queryHtml = `
      <!DOCTYPE html><html><body>
        <select name="xnxqid"><option value="2026-2027-1" selected>2026-2027-1</option></select>
      </body></html>
    `;
    const authoritativeEmptyListHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr><th>序号</th><th>校区</th><th>课程名称</th><th>考试时间</th><th>考场</th></tr>
        </table>
      </body></html>
    `;
    const { win } = setupSandbox({
      fetchHandler: async (url, init) => {
        if (url.includes('/jsxsd/xsks/xsksap_query')) {
          return { ok: true, status: 200, text: async () => queryHtml };
        }
        if (url.includes('/jsxsd/xsks/xsksap_list')) {
          return { ok: true, status: 200, text: async () => authoritativeEmptyListHtml };
        }
        return { ok: false, status: 404, text: async () => '' };
      }
    });

    const res = await win.fetchExamScheduleAsync('2025-2026-2', [], 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html');
    assert.equal(res.status, 'empty');
    assert.equal(res.exams.length, 0);
    assert.equal(res.error, null);
  });
});

test('7. 一键全量同步脚本登录态前置检测回归测试 (buildSyncAllInjectionScript)', async () => {
  const { assembleScript, syncAllTemplate } = loadSyncScriptTemplates();

  const parserJsPath = path.join(__dirname, '../xaut_app/assets/js/qiangzhi_parser.js');
  const parserJsCode = fs.readFileSync(parserJsPath, 'utf8');
  const loginHtml = fs.readFileSync(path.join(__dirname, 'fixtures/login_page.html'), 'utf8');

  const dom = new JSDOM(loginHtml, {
    url: 'https://ids.xaut.edu.cn/authserver/login',
    runScripts: 'dangerously',
  });
  const win = dom.window;

  let fetchCallCount = 0;
  win.fetch = async () => {
    fetchCallCount++;
    return { ok: false, status: 500, text: async () => '' };
  };

  const bridgedMessages = [];
  win.JinhuaBridge = {
    postMessage(raw) {
      bridgedMessages.push(JSON.parse(raw));
    },
  };

  const script = assembleScript(syncAllTemplate, 'test_req_sync_all', parserJsCode, 30000);

  const rawResult = await win.eval(script);
  const parsed = JSON.parse(rawResult);

  assert.equal(fetchCallCount, 0, 'CAS 登录页触发一键同步时不应发起教务网络请求');
  assert.deepEqual(parsed.status, {
    courses: 'not_logged_in',
    grades: 'not_logged_in',
    exams: 'not_logged_in',
  });
  assert.equal(win.__jinhuaActiveTasks.test_req_sync_all, undefined, '提前返回时也必须清理活动任务注册表');

  const syncAllPacket = bridgedMessages.find((m) => m.type === 'sync_all_result');
  assert.ok(syncAllPacket, '必须通过 JinhuaBridge 发送 sync_all_result 数据包');
  assert.equal(syncAllPacket.success, true);
  assert.deepEqual(syncAllPacket.data.status, {
    courses: 'not_logged_in',
    grades: 'not_logged_in',
    exams: 'not_logged_in',
  });
});

test('8. 教学评价未完成拦截检测回归测试 (detectQiangZhiEvaluationRequired & syncAll)', async (t) => {
  await t.test('西理工真实弹窗场景: script alert("2026-2027-1 评教未完成，不能查询成绩！") 精准识别', () => {
    const html = `
      <!DOCTYPE html><html><body>
        <div id="LeftMenu"><ul><li><a href="/jsxsd/xspj/xspj_find.do">教学评价</a></li></ul></div>
        <div class="main">课程成绩查询</div>
        <script>alert("2026-2027-1 评教未完成，不能查询成绩！");</script>
      </body></html>
    `;
    const dom = new JSDOM(html, { url: 'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list' });
    const res = parser.detectQiangZhiEvaluationRequired(
      dom.window.document,
      html,
      'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list',
      null
    );
    assert.equal(res.required, true);
    assert.ok(res.message.includes('2026-2027-1'));
    assert.ok(res.message.includes('评教未完成'));
  });

  await t.test('成绩表 #dataList 内嵌评教提示行或重定向至 /xspj/ 精准识别', () => {
    const tableHtml = `
      <!DOCTYPE html><html><body>
        <table id="dataList">
          <tr><th>序号</th><th>课程名称</th><th>成绩</th></tr>
          <tr><td colspan="3">您还有未完成的教学评价，请先完成评教后再查看成绩</td></tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(tableHtml, { url: 'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list' });
    const table = dom.window.document.getElementById('dataList');
    const resTable = parser.detectQiangZhiEvaluationRequired(dom.window.document, tableHtml, '', table);
    assert.equal(resTable.required, true);
    assert.ok(resTable.message.includes('教学评价'));

    const resRedirect = parser.detectQiangZhiEvaluationRequired(
      null,
      '',
      'https://jwgl.xaut.edu.cn/jsxsd/xspj/xspj_find.do',
      null
    );
    assert.equal(resRedirect.required, true);
  });

  await t.test('防误判负例: 仅侧边栏存在「教学评价」菜单链接与空表时不误报 evaluation_required', () => {
    const normalEmptyHtml = `
      <!DOCTYPE html><html><body>
        <div id="LeftMenu">
          <ul>
            <li><a href="/jsxsd/kscj/cjcx_list">课程成绩查询</a></li>
            <li><a href="/jsxsd/xspj/xspj_find.do">教学评价</a></li>
          </ul>
        </div>
        <div class="notice">关于开展本学期学生评教工作的通知</div>
        <table id="dataList">
          <tr><th>序号</th><th>开课学期</th><th>课程名称</th><th>成绩</th><th>学分</th></tr>
          <tr><td colspan="5">未查询到数据</td></tr>
        </table>
      </body></html>
    `;
    const dom = new JSDOM(normalEmptyHtml, { url: 'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list' });
    const table = dom.window.document.getElementById('dataList');
    const res = parser.detectQiangZhiEvaluationRequired(
      dom.window.document,
      normalEmptyHtml,
      'https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list',
      table
    );
    assert.equal(res.required, false);
  });

  await t.test('一键全量同步脚本: cjcx_list 返回未评教 alert 时 status.grades 为 evaluation_required 而非 empty', async () => {
    const { assembleScript, syncAllTemplate } = loadSyncScriptTemplates();
    const parserJsPath = path.join(__dirname, '../xaut_app/assets/js/qiangzhi_parser.js');
    const parserJsCode = fs.readFileSync(parserJsPath, 'utf8');
    const timetableHtml = fs.readFileSync(path.join(__dirname, 'fixtures/timetable_full.html'), 'utf8');
    const evalBlockedGradesHtml = `
      <!DOCTYPE html><html><body>
        <div id="LeftMenu"><a href="/jsxsd/xspj/xspj_find.do">教学评价</a></div>
        <script>alert("2026-2027-1 评教未完成，不能查询成绩！");</script>
      </body></html>
    `;

    const dom = new JSDOM('<!DOCTYPE html><html><body><div>第14周</div></body></html>', {
      url: 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain_10700.htmlx',
      runScripts: 'dangerously',
    });
    const win = dom.window;

    win.fetch = async (url) => {
      if (url.includes('/jsxsd/xskb/xskb_list.do')) {
        return { ok: true, status: 200, url, text: async () => timetableHtml };
      }
      if (url.includes('/jsxsd/kscj/cjcx_list')) {
        return { ok: true, status: 200, url, text: async () => evalBlockedGradesHtml };
      }
      return { ok: true, status: 200, url, text: async () => '<table id="dataList"><tr><th>序号</th><th>课程名称</th><th>考试时间</th></tr></table>' };
    };

    const bridgedMessages = [];
    win.JinhuaBridge = {
      postMessage(raw) {
        bridgedMessages.push(JSON.parse(raw));
      },
    };

    const script = assembleScript(syncAllTemplate, 'test_req_eval_block', parserJsCode, 30000);

    const rawResult = await win.eval(script);
    const parsed = JSON.parse(rawResult);

    assert.equal(parsed.status.courses, 'ok');
    assert.equal(parsed.status.grades, 'evaluation_required');
    assert.ok(parsed.errors.grades && parsed.errors.grades.includes('评教未完成'));
  });
});

test('9. fetchHtmlWithMetaAsync 响应体读取超时与外部中止回归测试', async (t) => {
  const { buildHelperJs } = loadSyncScriptTemplates();

  function setupFetchSandbox(requestId, timeoutMs, fetchImpl) {
    const dom = new JSDOM('<!DOCTYPE html><html><body></body></html>', {
      url: 'https://jwgl.xaut.edu.cn/jsxsd/framework/xsMain.html',
      runScripts: 'dangerously',
    });
    const win = dom.window;
    if (typeof win.AbortController === 'undefined') {
      win.AbortController = AbortController;
    }
    win.fetch = fetchImpl;

    const helperJs = buildHelperJs(requestId, timeoutMs)
      + '\nwindow.__testTaskState = taskState;\nwindow.fetchHtmlWithMetaAsync = fetchHtmlWithMetaAsync;';
    win.eval(helperJs);
    return { win };
  }

  await t.test('resp.text() 挂起时单步超时能够中止请求并清空 controllers', async () => {
    let observedSignal = null;
    const { win } = setupFetchSandbox('req_body_timeout', 5000, async (url, init) => {
      observedSignal = init.signal;
      return {
        ok: true,
        status: 200,
        url,
        text: () => new Promise((_, reject) => {
          init.signal.addEventListener('abort', () => {
            reject(new Error('Body read aborted'));
          }, { once: true });
        }),
      };
    });

    const result = await win.fetchHtmlWithMetaAsync('https://jwgl.xaut.edu.cn/jsxsd/xskb/xskb_list.do', 60);
    assert.ok(observedSignal, '必须向 fetch 传递 AbortSignal');
    assert.equal(observedSignal.aborted, true, '单步超时后必须触发 signal.abort()');
    assert.equal(result.html, null);
    assert.equal(result.url, 'https://jwgl.xaut.edu.cn/jsxsd/xskb/xskb_list.do');
    assert.equal(win.__testTaskState.controllers.length, 0, '超时收尾后 controllers 必须清空');
  });

  await t.test('resp.text() 挂起时外部调用 __jinhuaAbortTask 能够中止请求并清空 controllers', async () => {
    let observedSignal = null;
    let markBodyStarted;
    const bodyStarted = new Promise((resolve) => {
      markBodyStarted = resolve;
    });

    const { win } = setupFetchSandbox('req_body_abort', 10000, async (url, init) => {
      observedSignal = init.signal;
      return {
        ok: true,
        status: 200,
        url,
        text: () => new Promise((_, reject) => {
          init.signal.addEventListener('abort', () => {
            reject(new Error('Body read externally aborted'));
          }, { once: true });
          markBodyStarted();
        }),
      };
    });

    const fetchPromise = win.fetchHtmlWithMetaAsync('https://jwgl.xaut.edu.cn/jsxsd/kscj/cjcx_list', 5000);
    await bodyStarted;
    assert.equal(win.__testTaskState.controllers.length, 1, '读取响应体期间 controller 仍应受任务管理');

    win.__jinhuaAbortTask('req_body_abort');

    await assert.rejects(fetchPromise, /请求超时或已取消/);
    assert.equal(observedSignal.aborted, true, '外部中止必须触发 signal.abort()');
    assert.equal(win.__testTaskState.controllers.length, 0, '外部中止后 controllers 必须清空');
    assert.equal(win.__jinhuaActiveTasks.req_body_abort, undefined);
  });
});

test('10. originGuardJs 拦截非受信任域名与 HTTP 降级页时立即回传错误且不污染活动任务', async (t) => {
  const {
    assembleScript,
    syncAllTemplate,
    gradesTemplate,
    weekDetectTemplate,
    courseTemplate,
    examsTemplate,
  } = loadSyncScriptTemplates();

  const cases = [
    { name: 'buildSyncAllInjectionScript', template: syncAllTemplate, expectedType: 'sync_all_result' },
    { name: 'buildGradesInjectionScript', template: gradesTemplate, expectedType: 'sync_grades_result' },
    { name: 'buildCourseInjectionScript', template: courseTemplate, expectedType: 'sync_course_result' },
    { name: 'buildWeekDetectScript', template: weekDetectTemplate, expectedType: 'detect_week_result' },
    { name: 'buildExamsInjectionScript', template: examsTemplate, expectedType: 'sync_exams_result' },
  ];

  const untrustedUrls = [
    'https://evil.example.com/phishing',
    'http://jwgl.xaut.edu.cn/jsxsd/',
  ];

  for (const url of untrustedUrls) {
    for (const c of cases) {
      await t.test(`${c.name} @ ${url}`, async () => {
        const dom = new JSDOM('<!DOCTYPE html><html><body></body></html>', {
          url,
          runScripts: 'dangerously',
        });
        const win = dom.window;

        let parserExecuted = false;
        win.__markParserExecuted = () => {
          parserExecuted = true;
        };

        const bridgedMessages = [];
        win.JinhuaBridge = {
          postMessage(raw) {
            bridgedMessages.push(JSON.parse(raw));
          },
        };

        const reqId = `req_untrusted_${c.expectedType}`;
        const script = assembleScript(c.template, reqId, 'window.__markParserExecuted();', 30000);

        const evalReturn = win.eval(script);
        // postToFlutter 在 catch(e) 中必须同步立即触发，避免 Flutter 端 35s 假卡死
        assert.equal(bridgedMessages.length, 1, 'originGuard 拦截时必须立即同步调用 postMessage');
        assert.equal(bridgedMessages[0].requestId, reqId);
        assert.equal(bridgedMessages[0].type, c.expectedType);
        assert.equal(bridgedMessages[0].success, false);
        assert.ok(
          bridgedMessages[0].error && bridgedMessages[0].error.includes('Blocked script execution on untrusted origin'),
          `预期包含 originGuard 拦截错误文本，实际: ${bridgedMessages[0].error}`
        );
        assert.equal(parserExecuted, false, '未通过受信任校验前严禁执行业务解析脚本');
        assert.equal(win.__jinhuaActiveTasks, undefined, '拦截场景严禁向 window.__jinhuaActiveTasks 残留任务');

        const rawJson = await evalReturn;
        const parsedRet = JSON.parse(rawJson);
        assert.ok(parsedRet.error && parsedRet.error.includes('Blocked script execution on untrusted origin'));
      });
    }
  }
});

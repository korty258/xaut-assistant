import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xaut_app/models/course.dart';
import 'package:xaut_app/models/exam.dart';
import 'package:xaut_app/models/grade.dart';
import 'package:xaut_app/providers/exams_provider.dart';
import 'package:xaut_app/providers/grades_provider.dart';
import 'package:xaut_app/providers/schedule_provider.dart';
import 'package:xaut_app/services/app_crypto_service.dart';
import 'package:xaut_app/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // 固定测试密钥，确保用例具备确定性
    AppCryptoService.setMockMasterKey(enc.Key.fromBase64('MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDE='));
  });

  group('AppCryptoService AES-256-GCM Envelope Encryption Tests', () {
    test('encrypt() returns standard ENC:v2: envelope and obscures plaintext', () async {
      const plain = '高等数学 (线性代数与微积分) - 成绩 98 分';
      final cipher = await AppCryptoService.encrypt(plain);

      expect(cipher.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(cipher.startsWith('ENC:v2:'), isTrue);
      expect(cipher.contains('高等数学'), isFalse);
      expect(cipher.contains('线性代数'), isFalse);
      expect(cipher.contains('成绩 98 分'), isFalse);

      final decrypted = await AppCryptoService.decrypt(cipher);
      expect(decrypted, equals(plain));
    });

    test('Two encrypt() calls on same text generate different nonces (IVs)', () async {
      const plain = '保研绩点 4.25';
      final cipher1 = await AppCryptoService.encrypt(plain);
      final cipher2 = await AppCryptoService.encrypt(plain);

      expect(cipher1, isNot(equals(cipher2)));
      expect(await AppCryptoService.decrypt(cipher1), equals(plain));
      expect(await AppCryptoService.decrypt(cipher2), equals(plain));
    });

    test('Tampering with ciphertext triggers AEAD authentication tag failure', () async {
      const plain = '机密成绩数据';
      final cipher = await AppCryptoService.encrypt(plain);
      final parts = cipher.split(':');
      expect(parts.length, equals(4));

      // 篡改密文最后一位字符
      final tamperedCiphertext = parts[3].replaceRange(
        parts[3].length - 1,
        parts[3].length,
        parts[3].endsWith('A') ? 'B' : 'A',
      );
      final tamperedEnvelope = '${parts[0]}:${parts[1]}:${parts[2]}:$tamperedCiphertext';

      expect(
        () async => await AppCryptoService.decrypt(tamperedEnvelope),
        throwsA(anything),
      );
    });

    test('Legacy unencrypted data is returned directly (transparent migration)', () async {
      const legacyJson = '[{"name":"大学物理","score":"92"}]';
      final result = await AppCryptoService.decrypt(legacyJson);
      expect(result, equals(legacyJson));
    });

    test('saveEncryptedString() writes ciphertext to SharedPreferences and loadEncryptedString() restores it', () async {
      final prefs = await SharedPreferences.getInstance();
      const testKey = 'test_secret_payload';
      const plainPayload = '{"gpa":3.95,"rank":1}';

      await AppCryptoService.saveEncryptedString(prefs, testKey, plainPayload);

      // 验证底层 SharedPreferences 中物理保存的绝非明文
      final rawStored = prefs.getString(testKey);
      expect(rawStored, isNotNull);
      expect(rawStored!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(rawStored.contains('3.95'), isFalse);

      // 通过 loadEncryptedString 读取，成功透明解密还原
      final restored = await AppCryptoService.loadEncryptedString(prefs, testKey);
      expect(restored, equals(plainPayload));
    });

    test('loadEncryptedString() auto-upgrades legacy plaintext JSON to ciphertext on the fly', () async {
      final prefs = await SharedPreferences.getInstance();
      const testKey = 'legacy_courses_key';
      const legacyJson = '[{"name":"马克思主义原理"}]';

      // 预先写入未加密的旧版明文 JSON
      await prefs.setString(testKey, legacyJson);

      // 首次读取：平滑返回明文
      final loaded = await AppCryptoService.loadEncryptedString(prefs, testKey);
      expect(loaded, equals(legacyJson));

      // 等待异步加密保存完成
      await Future.delayed(const Duration(milliseconds: 50));

      // 验证底层已被自动升级转存为 ENC:v2: 密文
      final upgradedRaw = prefs.getString(testKey);
      expect(upgradedRaw!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(upgradedRaw.contains('马克思主义原理'), isFalse);
    });

    test('encrypt/decrypt with AAD succeeds on match and fails on mismatch or missing AAD', () async {
      const plain = '保密课表数据';
      final cipher = await AppCryptoService.encrypt(plain, associatedData: 'scope:courses');

      expect(
        await AppCryptoService.decrypt(cipher, associatedData: 'scope:courses'),
        equals(plain),
      );
      await expectLater(
        AppCryptoService.decrypt(cipher, associatedData: 'scope:grades'),
        throwsA(anything),
      );
      await expectLater(
        AppCryptoService.decrypt(cipher),
        throwsA(anything),
      );
    });

    test('encrypt/decrypt supports empty plaintext with AAD', () async {
      final cipher = await AppCryptoService.encrypt('', associatedData: 'empty_aad');
      expect(cipher.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(
        await AppCryptoService.decrypt(cipher, associatedData: 'empty_aad'),
        equals(''),
      );
    });

    test('Cross-key ciphertext substitution in SharedPreferences fails AAD check', () async {
      final prefs = await SharedPreferences.getInstance();
      await AppCryptoService.saveEncryptedString(prefs, 'xaut_cached_courses', '[{"name":"编译原理"}]');

      final coursesCipher = prefs.getString('xaut_cached_courses')!;
      // 模拟攻击者或程序缺陷把课程密文原样复制到成绩存储键下
      await prefs.setString('xaut_cached_grades', coursesCipher);

      await expectLater(
        AppCryptoService.loadEncryptedString(prefs, 'xaut_cached_grades'),
        throwsA(isA<CryptoException>()),
      );
    });

    test('Legacy ENC:v1: ciphertext decrypts cleanly and auto-upgrades to ENC:v2: with key AAD', () async {
      final prefs = await SharedPreferences.getInstance();
      const keyName = 'xaut_cached_exams';
      const plainJson = '[{"courseName":"数值分析"}]';

      // 使用当前主密钥按旧版 ENC:v1:（无 AAD）格式构造密文
      final key = await AppCryptoService.getMasterKey();
      final iv = enc.IV.fromSecureRandom(12);
      final encryptedV1 = enc.Encrypter(enc.AES(key, mode: enc.AESMode.gcm)).encrypt(plainJson, iv: iv);
      final v1Envelope = '${AppCryptoService.envelopePrefixV1}${iv.base64}:${encryptedV1.base64}';

      await prefs.setString(keyName, v1Envelope);

      final loaded = await AppCryptoService.loadEncryptedString(prefs, keyName);
      expect(loaded, equals(plainJson));

      // 验证读取后底层已被自动升级为 ENC:v2:
      final upgraded = prefs.getString(keyName)!;
      expect(upgraded.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(upgraded, isNot(equals(v1Envelope)));

      // 验证升级后的密文已强绑定 keyName AAD（跨键拷贝将拒绝解密）
      await prefs.setString('xaut_cached_grades', upgraded);
      await expectLater(
        AppCryptoService.loadEncryptedString(prefs, 'xaut_cached_grades'),
        throwsA(isA<CryptoException>()),
      );
    });

    test('Unknown ENC: version prefix is rejected instead of returned as plaintext', () async {
      final prefs = await SharedPreferences.getInstance();
      const unknownPayload = 'ENC:v99:MDEyMzQ1Njc4OTAx:Y2lwaGVydGV4dA==';

      await expectLater(
        AppCryptoService.decrypt(unknownPayload),
        throwsA(isA<FormatException>()),
      );

      await prefs.setString('xaut_cached_courses', unknownPayload);
      await expectLater(
        AppCryptoService.loadEncryptedString(prefs, 'xaut_cached_courses'),
        throwsA(isA<CryptoException>()),
      );
    });

    test('loadEncryptedString() throws CryptoException when envelope decryption fails', () async {
      final prefs = await SharedPreferences.getInstance();
      const testKey = 'tampered_data_key';
      // 写入损坏的信封格式数据
      await prefs.setString(testKey, '${AppCryptoService.envelopePrefix}AAAA:BBBB');

      expect(
        () async => await AppCryptoService.loadEncryptedString(prefs, testKey),
        throwsA(isA<CryptoException>()),
      );
    });

    test('Single-flight getMasterKey() handles concurrent callers cleanly', () async {
      AppCryptoService.setMockMasterKey(null);
      AppCryptoService.allowInMemoryTestKey = true;
      final futures = [
        AppCryptoService.getMasterKey(),
        AppCryptoService.getMasterKey(),
        AppCryptoService.getMasterKey(),
      ];
      final keys = await Future.wait(futures);
      expect(keys[0].bytes, equals(keys[1].bytes));
      expect(keys[1].bytes, equals(keys[2].bytes));
    });
  });

  group('Full Data Layer Encryption Integration Tests', () {
    test('StorageService.saveCourses() encrypts timetable data at rest', () async {
      final courses = [
        const Course(
          name: '数据结构与算法',
          teacher: '张教授',
          room: '教1-302',
          day: 1,
          startSection: 1,
          stepCount: 2,
          weeks: [1, 2, 3, 4, 5],
          rawWeekStr: '1-5(周)[01-02节]',
        ),
      ];

      await StorageService.saveCourses(courses);

      final prefs = await SharedPreferences.getInstance();
      final rawStored = prefs.getString('xaut_cached_courses');

      // 物理落盘必须是密文，无明文残留
      expect(rawStored, isNotNull);
      expect(rawStored!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(rawStored.contains('数据结构与算法'), isFalse);
      expect(rawStored.contains('张教授'), isFalse);

      // 解码读取正常
      final loadedCourses = await StorageService.loadCourses();
      expect(loadedCourses.length, equals(1));
      expect(loadedCourses.first.name, equals('数据结构与算法'));
      expect(loadedCourses.first.room, equals('教1-302'));
    });

    test('GradesProvider encrypts grades and summary at rest', () async {
      final gradesProvider = GradesProvider();
      final testGrades = [
        const GradeItem(
          courseName: '操作系统原理',
          courseCode: 'CS101',
          credit: 4.0,
          score: '96',
          gpa: 4.5,
          semester: '2026-2027-1',
          category: '必修',
          examType: '考试',
        ),
      ];

      await gradesProvider.updateGrades(testGrades);

      final prefs = await SharedPreferences.getInstance();
      final rawGrades = prefs.getString('xaut_cached_grades');
      final rawSummary = prefs.getString('xaut_cached_grade_summary');

      expect(rawGrades, isNotNull);
      expect(rawGrades!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(rawGrades.contains('操作系统原理'), isFalse);

      if (rawSummary != null) {
        expect(rawSummary.startsWith(AppCryptoService.envelopePrefix), isTrue);
      }
    });

    test('ExamsProvider encrypts exams at rest', () async {
      final examsProvider = ExamsProvider();
      final testExams = [
        const ExamItem(
          courseName: '概率论与数理统计',
          courseCode: 'MATH201',
          campus: '金花校区',
          batch: '期末统考',
          teacher: '李老师',
          examTime: '2026-12-25 09:00-11:00 (第16周 星期五)',
          room: '教5-101',
        ),
      ];

      await examsProvider.updateExams(testExams);

      final prefs = await SharedPreferences.getInstance();
      final rawExams = prefs.getString('xaut_cached_exams');

      expect(rawExams, isNotNull);
      expect(rawExams!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(rawExams.contains('概率论与数理统计'), isFalse);
      expect(rawExams.contains('MATH201'), isFalse);
      expect(rawExams.contains('教5-101'), isFalse);
    });

    test('StorageService.loadCourses rethrows CryptoException when ciphertext is corrupted', () async {
      final prefs = await SharedPreferences.getInstance();
      // 写入损坏信封密文
      await prefs.setString('xaut_cached_courses', 'ENC:v1:MDEyMzQ1Njc4OTAx:VEFNUEVSRUQ=');

      expect(() async => await StorageService.loadCourses(), throwsA(isA<CryptoException>()));
    });

    test('Providers expose hasDecryptionError = true on decryption failure and self-heal via resetCorruptedData()', () async {
      final prefs = await SharedPreferences.getInstance();
      // 注入损坏的课表密文
      await prefs.setString('xaut_cached_courses', 'ENC:v1:MDEyMzQ1Njc4OTAx:VEFNUEVSRUQ=');
      await prefs.setString('xaut_cached_grades', 'ENC:v1:MDEyMzQ1Njc4OTAx:VEFNUEVSRUQ=');
      await prefs.setString('xaut_cached_exams', 'ENC:v1:MDEyMzQ1Njc4OTAx:VEFNUEVSRUQ=');

      final scheduleProvider = ScheduleProvider();
      final gradesProvider = GradesProvider();
      final examsProvider = ExamsProvider();

      await Future.delayed(const Duration(milliseconds: 50));

      expect(scheduleProvider.hasDecryptionError, isTrue);
      expect(gradesProvider.hasDecryptionError, isTrue);
      expect(examsProvider.hasDecryptionError, isTrue);

      // 执行自愈重置
      await StorageService.resetCorruptedData();
      await scheduleProvider.clearAll();
      await gradesProvider.clearAll();
      await examsProvider.clearAll();

      expect(scheduleProvider.hasDecryptionError, isFalse);
      expect(gradesProvider.hasDecryptionError, isFalse);
      expect(examsProvider.hasDecryptionError, isFalse);
      expect(scheduleProvider.courses, isEmpty);
      expect(gradesProvider.grades, isEmpty);
      expect(examsProvider.exams, isEmpty);
    });

    test('Provider clearAll clears in-memory data completely', () async {
      final scheduleProvider = ScheduleProvider();
      final gradesProvider = GradesProvider();
      final examsProvider = ExamsProvider();

      await scheduleProvider.updateCourses([
        const Course(
          name: '测试课',
          teacher: '老师',
          room: '101',
          day: 1,
          startSection: 1,
          stepCount: 2,
          weeks: [1],
          rawWeekStr: '1周',
        ),
      ]);
      await gradesProvider.updateGrades([
        const GradeItem(
          courseName: '测试课',
          courseCode: 'CS101',
          credit: 2.0,
          score: '90',
          gpa: 4.0,
          category: '必修',
          examType: '正常考试',
          semester: '2026-2027-1',
        ),
      ]);
      await examsProvider.updateExams([
        const ExamItem(
          campus: '金花',
          batch: '期末',
          courseCode: 'T101',
          courseName: '测试课',
          teacher: '老师',
          examTime: '2026-12-01 09:00-11:00',
          room: '101',
        ),
      ]);

      expect(scheduleProvider.courses, isNotEmpty);
      expect(gradesProvider.grades, isNotEmpty);
      expect(examsProvider.exams, isNotEmpty);

      await scheduleProvider.clearAll();
      await gradesProvider.clearAll();
      await examsProvider.clearAll();

      expect(scheduleProvider.courses, isEmpty);
      expect(gradesProvider.grades, isEmpty);
      expect(examsProvider.exams, isEmpty);
      expect(scheduleProvider.hasDecryptionError, isFalse);
      expect(gradesProvider.hasDecryptionError, isFalse);
      expect(examsProvider.hasDecryptionError, isFalse);
    });
  });

  group('AppCryptoService Master Key Read-Back Strong Verification Tests', () {
    tearDown(() {
      AppCryptoService.resetForTesting();
    });

    test('read initial null -> write ok -> re-read null throws CryptoKeyException', () async {
      AppCryptoService.resetForTesting();
      int readCount = 0;
      AppCryptoService.debugStorageReader = (key) async {
        readCount++;
        // 第一次读取为 null（未初始化），第二次回读校验仍返回 null
        return null;
      };
      AppCryptoService.debugStorageWriter = (key, val) async {};

      await expectLater(
        AppCryptoService.getMasterKey(),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('回读的主密钥为空或不一致'),
        )),
      );
      expect(readCount, equals(2));
    });

    test('read initial null -> write ok -> re-read inconsistent hex throws CryptoKeyException', () async {
      AppCryptoService.resetForTesting();
      int readCount = 0;
      AppCryptoService.debugStorageReader = (key) async {
        readCount++;
        if (readCount == 1) return null;
        return '00' * 32; // 返回不一致的 64 位十六进制
      };
      AppCryptoService.debugStorageWriter = (key, val) async {};

      await expectLater(
        AppCryptoService.getMasterKey(),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('回读的主密钥为空或不一致'),
        )),
      );
    });

    test('write throws platform exception -> throws CryptoKeyException without caching master key and allows recovery', () async {
      AppCryptoService.resetForTesting();
      bool shouldFailWrite = true;
      String? persistedKey;

      AppCryptoService.debugStorageReader = (key) async => persistedKey;
      AppCryptoService.debugStorageWriter = (key, val) async {
        if (shouldFailWrite) {
          throw Exception('Platform secure storage I/O disk failure');
        }
        persistedKey = val;
      };

      // 首次尝试：写操作抛出异常
      await expectLater(
        () => AppCryptoService.getMasterKey(),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('安全存储写入主密钥失败'),
        )),
      );

      // 验证未产生污染内存的密钥，后续重试能够正常派生并持久化
      shouldFailWrite = false;
      final key = await AppCryptoService.getMasterKey();
      expect(key.bytes.length, equals(32));
      expect(persistedKey, isNotNull);
      expect(persistedKey!.length, equals(64));

      // 验证恢复正常后加解密功能完备
      const secret = '机密测试文本';
      final cipher = await AppCryptoService.encrypt(secret);
      final plain = await AppCryptoService.decrypt(cipher);
      expect(plain, equals(secret));
    });
  });

  group('Production Mode Fail-Closed Security & Storage Verification Tests', () {
    const testCourse = Course(
      name: '物理实验',
      teacher: '李老师',
      room: '曲江实验楼',
      day: 1,
      startSection: 1,
      stepCount: 2,
      weeks: [1],
      rawWeekStr: '1(周)[01-02节]',
    );

    test('MissingPluginException on read in production mode throws CryptoKeyException and saveCourses aborts', () async {
      AppCryptoService.resetForTesting();
      AppCryptoService.allowInMemoryTestKey = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      AppCryptoService.debugStorageReader = (key) async => throw MissingPluginException('No secure storage channel');

      await expectLater(
        () => AppCryptoService.getMasterKey(),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('安全存储插件通道不可用 (MissingPluginException)'),
        )),
      );

      // 验证通过 StorageService.saveCourses 间接调用时，阻断落盘且严禁写时间戳
      await expectLater(
        () => StorageService.saveCourses([testCourse]),
        throwsA(isA<CryptoKeyException>()),
      );
      expect(prefs.getString('xaut_cached_courses'), isNull);
      expect(prefs.getString('xaut_last_sync'), isNull);
    });

    test('MissingPluginException on write in production mode throws CryptoKeyException and saveCourses aborts', () async {
      AppCryptoService.resetForTesting();
      AppCryptoService.allowInMemoryTestKey = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      AppCryptoService.debugStorageReader = (key) async => null; // 首次安装冷启动无历史密钥
      AppCryptoService.debugStorageWriter = (key, val) async => throw MissingPluginException('No write channel');

      await expectLater(
        () => StorageService.saveCourses([testCourse]),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('安全存储插件通道不可用 (MissingPluginException)'),
        )),
      );
      expect(prefs.getString('xaut_cached_courses'), isNull);
      expect(prefs.getString('xaut_last_sync'), isNull);
    });

    test('Read-back verification mismatch throws CryptoKeyException and subsequent retry recovers cleanly', () async {
      AppCryptoService.resetForTesting();
      AppCryptoService.allowInMemoryTestKey = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      int readCount = 0;
      String? storedHex;
      AppCryptoService.debugStorageWriter = (key, val) async {
        storedHex = val;
      };
      AppCryptoService.debugStorageReader = (key) async {
        readCount++;
        if (readCount == 1) {
          return null; // 首次读取：无现有密钥，进入派生与写入分支
        }
        if (readCount == 2) {
          return '0000000000000000000000000000000000000000000000000000000000000000'; // 写入后立即回读校验：不一致
        }
        return storedHex;
      };

      await expectLater(
        () => AppCryptoService.saveEncryptedString(prefs, 'test_key', 'plain text'),
        throwsA(isA<CryptoKeyException>().having(
          (e) => e.message,
          'message',
          contains('安全存储写入校验失败：回读的主密钥为空或不一致'),
        )),
      );
      expect(prefs.getString('test_key'), isNull);

      // 消除异常后重试，恢复正常持久化与加解密
      final ok = await AppCryptoService.saveEncryptedString(prefs, 'test_key', 'plain text');
      expect(ok, isTrue);
      final restored = await AppCryptoService.loadEncryptedString(prefs, 'test_key');
      expect(restored, equals('plain text'));
    });

    test('destroyMasterKey() returns true on success and false on storage error', () async {
      AppCryptoService.resetForTesting();
      AppCryptoService.debugStorageDeleter = (key) async {};
      expect(await AppCryptoService.destroyMasterKey(), isTrue);

      AppCryptoService.debugStorageDeleter = (key) async => throw Exception('Disk lock');
      expect(await AppCryptoService.destroyMasterKey(), isFalse);
    });

    test('Legacy plaintext migration fails closed when master key is unavailable (CryptoKeyException)', () async {
      AppCryptoService.resetForTesting();
      AppCryptoService.allowInMemoryTestKey = false;
      AppCryptoService.debugStorageReader =
          (key) async => throw MissingPluginException('No secure storage');

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await prefs.setString('legacy_courses', '[{"name":"高等数学"}]');

      await expectLater(
        () => AppCryptoService.loadEncryptedString(prefs, 'legacy_courses'),
        throwsA(isA<CryptoKeyException>()),
      );
      expect(prefs.getString('legacy_courses'), equals('[{"name":"高等数学"}]'));
    });

    test('Legacy plaintext and ENC:v1 upgrade write failure records pendingMigrationKeys and recovers via retryPendingMigrations()', () async {
      AppCryptoService.resetForTesting();
      final mockKey = enc.Key.fromBase64('MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDE=');
      AppCryptoService.setMockMasterKey(mockKey);
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      const legacyKey = 'legacy_plain_key';
      const v1Key = 'legacy_v1_key';
      const legacyPlainJson = '[{"name":"高等数学"}]';
      await prefs.setString(legacyKey, legacyPlainJson);
      final iv = enc.IV.fromSecureRandom(12);
      final encryptedV1 = enc.Encrypter(enc.AES(mockKey, mode: enc.AESMode.gcm))
          .encrypt('v1-payload', iv: iv);
      final v1Cipher = '${AppCryptoService.envelopePrefixV1}${iv.base64}:${encryptedV1.base64}';
      await prefs.setString(v1Key, v1Cipher);

      // 模拟密文升级写盘阶段返回 false
      AppCryptoService.debugPrefsStringWriter = (_, _, _) async => false;

      final legacyRes =
          await AppCryptoService.loadEncryptedStringWithStatus(prefs, legacyKey);
      expect(legacyRes.value, equals(legacyPlainJson));
      expect(legacyRes.migrationFailed, isTrue);

      final v1Res =
          await AppCryptoService.loadEncryptedStringWithStatus(prefs, v1Key);
      expect(v1Res.value, equals('v1-payload'));
      expect(v1Res.migrationFailed, isTrue);

      expect(AppCryptoService.hasPendingMigrationFailure, isTrue);
      expect(AppCryptoService.pendingMigrationKeys, containsAll([legacyKey, v1Key]));
      // 原持久化内容未被篡改，仍保留旧格式
      expect(prefs.getString(legacyKey), equals(legacyPlainJson));
      expect(prefs.getString(v1Key), equals(v1Cipher));

      // 恢复写盘能力并执行补偿重试 -> 全部升级至 ENC:v2 且清空失败集合
      AppCryptoService.debugPrefsStringWriter = null;
      final retried = await AppCryptoService.retryPendingMigrations(prefs);
      expect(retried, isTrue);
      expect(AppCryptoService.hasPendingMigrationFailure, isFalse);
      expect(AppCryptoService.pendingMigrationKeys, isEmpty);
      expect(prefs.getString(legacyKey)!.startsWith(AppCryptoService.envelopePrefix), isTrue);
      expect(prefs.getString(v1Key)!.startsWith(AppCryptoService.envelopePrefix), isTrue);

      final reloadedLegacy =
          await AppCryptoService.loadEncryptedStringWithStatus(prefs, legacyKey);
      final reloadedV1 =
          await AppCryptoService.loadEncryptedStringWithStatus(prefs, v1Key);
      expect(reloadedLegacy.value, equals(legacyPlainJson));
      expect(reloadedLegacy.migrationFailed, isFalse);
      expect(reloadedV1.value, equals('v1-payload'));
      expect(reloadedV1.migrationFailed, isFalse);
    });

    test('retryPendingMigrationsWithReport isolates CryptoKeyException per key and preserves key unavailability flag', () async {
      AppCryptoService.resetForTesting();
      final mockKey = enc.Key.fromBase64('MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDE=');
      AppCryptoService.setMockMasterKey(mockKey);
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      const keyBlocked = 'legacy_key_blocked';
      const keyRecoverable = 'legacy_key_recoverable';
      await prefs.setString(keyBlocked, '[{"name":"高数"}]');
      await prefs.setString(keyRecoverable, '[{"name":"线代"}]');

      // 模拟首轮升级写盘失败 -> 两键均进入待重试集合
      AppCryptoService.debugPrefsStringWriter = (_, _, _) async => false;
      await AppCryptoService.loadEncryptedStringWithStatus(prefs, keyBlocked);
      await AppCryptoService.loadEncryptedStringWithStatus(prefs, keyRecoverable);
      expect(
        AppCryptoService.pendingMigrationKeys,
        containsAll([keyBlocked, keyRecoverable]),
      );

      // 第二轮重试：读第一个 key 时抛出 CryptoKeyException，但写盘能力恢复后第二个 key 应继续完成升级
      AppCryptoService.debugPrefsStringWriter = null;
      AppCryptoService.allowInMemoryTestKey = false;
      int keyReadAttempts = 0;
      const keyHex64 =
          '3031323334353637383930313233343536373839303132333435363738393031';
      AppCryptoService.setMockMasterKey(null);
      AppCryptoService.debugStorageReader = (storageKey) async {
        keyReadAttempts++;
        if (keyReadAttempts == 1) {
          throw MissingPluginException('Temporary keystore lock');
        }
        return keyHex64;
      };

      final report = await AppCryptoService.retryPendingMigrationsWithReport(prefs);
      expect(report.total, equals(2));
      expect(report.succeeded, equals(1));
      expect(report.failed, equals(1));
      expect(report.hadKeyError, isTrue);
      expect(AppCryptoService.hasKeyBlockedMigrationFailure, isTrue);
      expect(AppCryptoService.pendingMigrationKeys, contains(keyBlocked));
      expect(AppCryptoService.pendingMigrationKeys, isNot(contains(keyRecoverable)));
      expect(
        prefs.getString(keyRecoverable)!.startsWith(AppCryptoService.envelopePrefix),
        isTrue,
      );

      // 恢复密钥读取后再次重试 -> 剩余键也应完成升级且阻塞标记归零
      AppCryptoService.debugStorageReader = (_) async => keyHex64;
      final report2 = await AppCryptoService.retryPendingMigrationsWithReport(prefs);
      expect(report2.failed, equals(0));
      expect(report2.hadKeyError, isFalse);
      expect(AppCryptoService.hasKeyBlockedMigrationFailure, isFalse);
      expect(AppCryptoService.pendingMigrationKeys, isEmpty);
    });

    test('StorageService.resetCorruptedDataWithReport stops at first failed module, protects subsequent healthy modules and master key', () async {
      AppCryptoService.resetForTesting();
      StorageService.resetForTesting();
      final mockKey = enc.Key.fromBase64('MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDE=');
      AppCryptoService.setMockMasterKey(mockKey);

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      for (final k in const [
        'xaut_cached_courses',
        'xaut_last_sync',
        'xaut_semester_start_date',
        'xaut_semester_name',
        'xaut_cached_grades',
        'xaut_cached_grade_summary',
        'xaut_last_grades_sync',
        'xaut_cached_exams',
        'xaut_last_exams_sync',
      ]) {
        await prefs.setString(k, 'payload_$k');
      }

      final ops = <String>[];
      AppCryptoService.debugStorageDeleter = (key) async {
        ops.add('destroy_master_key:$key');
      };

      // 注入成绩模块主密文键删除失败：
      // 1) 必须中止后续考试模块清理（xaut_cached_exams / xaut_last_exams_sync 绝不可被触碰）
      // 2) 成绩模块已删的附属元数据（summary / last_grades_sync）必须回滚恢复
      // 3) 绝不调用 destroyMasterKey
      StorageService.debugPrefsRemover = (p, key) async {
        ops.add('remove_pref:$key');
        if (key == 'xaut_cached_grades') return false;
        return p.remove(key);
      };

      final failReport = await StorageService.resetCorruptedDataWithReport();
      expect(failReport.success, isFalse);
      expect(failReport.prefsCleared, isFalse);
      expect(failReport.keyDestroyed, isFalse);
      expect(failReport.clearedModules, equals(['课表']));
      expect(failReport.failedModule, equals('成绩'));
      expect(ops.any((e) => e.startsWith('destroy_master_key:')), isFalse);
      expect(ops.any((e) => e.contains('exams')), isFalse);
      expect(prefs.getString('xaut_cached_grades'), isNotNull);
      expect(prefs.getString('xaut_cached_grade_summary'), isNotNull);
      expect(prefs.getString('xaut_last_grades_sync'), isNotNull);
      expect(prefs.getString('xaut_cached_exams'), equals('payload_xaut_cached_exams'));
      expect(prefs.getString('xaut_last_exams_sync'), equals('payload_xaut_last_exams_sync'));

      // 解除删除失败后再次执行：剩余键全部在 destroy_master_key 之前清除且主密钥随后销毁
      ops.clear();
      StorageService.debugPrefsRemover = (p, key) async {
        ops.add('remove_pref:$key');
        return p.remove(key);
      };
      final okReport = await StorageService.resetCorruptedDataWithReport();
      expect(okReport.success, isTrue);
      expect(okReport.prefsCleared, isTrue);
      expect(okReport.keyDestroyed, isTrue);
      expect(okReport.clearedModules, equals(['课表', '成绩', '考试']));
      expect(okReport.failedModule, isNull);

      final destroyIdx = ops.indexWhere((e) => e.startsWith('destroy_master_key:'));
      expect(destroyIdx, equals(9));
      expect(
        ops.sublist(0, 9).every((e) => e.startsWith('remove_pref:')),
        isTrue,
      );
      StorageService.resetForTesting();
    });
  });

  group('P0-1 & P1-3 Master Key CryptoKeyException & Instance Isolation', () {
    test('Isolated AppCryptoService throws CryptoKeyException on read failure, bad length, and bad hex', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('legacy_plain_key', '[{"name":"编译原理"}]');

      // 1) 安全存储读取失败时，加密/解密/迁移均抛出 CryptoKeyException（非 StateError）
      final failReadCrypto = AppCryptoService(
        storageReader: (_) async => throw MissingPluginException('No secure storage'),
      );
      await expectLater(
        () => failReadCrypto.encryptInstance('hello'),
        throwsA(isA<CryptoKeyException>()),
      );
      await expectLater(
        () => failReadCrypto.loadEncryptedStringWithStatusInstance(prefs, 'legacy_plain_key'),
        throwsA(isA<CryptoKeyException>()),
      );
      await expectLater(
        () => failReadCrypto.saveEncryptedStringInstance(prefs, 'new_key', 'secret'),
        throwsA(isA<CryptoKeyException>()),
      );
      expect(prefs.getString('new_key'), isNull);

      // 2) 安全存储主密钥长度异常（非 64 位 Hex）抛出 CryptoKeyException
      final badLenCrypto = AppCryptoService(
        storageReader: (_) async => 'abcd',
      );
      await expectLater(
        () => badLenCrypto.encryptInstance('hello'),
        throwsA(isA<CryptoKeyException>()),
      );

      // 3) 64 位但含非法十六进制字符抛出 CryptoKeyException，而非 FormatException
      final badHexCrypto = AppCryptoService(
        storageReader: (_) async => 'z' * 64,
      );
      final validEnvelope = await AppCryptoService.encrypt('sensitive');
      await expectLater(
        () => badHexCrypto.decryptInstance(validEnvelope),
        throwsA(isA<CryptoKeyException>()),
      );
      await expectLater(
        () => badHexCrypto.loadEncryptedStringWithStatusInstance(prefs, 'legacy_plain_key'),
        throwsA(isA<CryptoKeyException>()),
      );
    });

    test('AppCryptoService instances isolate master keys from global singleton', () async {
      final keyA = AppCryptoService(
        storageReader: (_) async => List.filled(32, '41').join(),
      );
      final keyB = AppCryptoService(
        storageReader: (_) async => List.filled(32, '42').join(),
      );

      final cipherA = await keyA.encryptInstance('isolated_payload');
      expect(await keyA.decryptInstance(cipherA), equals('isolated_payload'));
      await expectLater(
        () => keyB.decryptInstance(cipherA),
        throwsA(anything),
      );
      // 全局单例 setUp 密钥仍应正常加密解密自身密文，不受隔离实例影响
      final globalCipher = await AppCryptoService.encrypt('global_payload');
      expect(await AppCryptoService.decrypt(globalCipher), equals('global_payload'));
    });
  });
}

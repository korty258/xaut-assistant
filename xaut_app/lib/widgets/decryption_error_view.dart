// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/exams_provider.dart';
import '../providers/grades_provider.dart';
import '../providers/schedule_provider.dart';
import '../screens/webview_login_screen.dart';
import '../services/storage_service.dart';
import 'glass/liquid_glass_chrome.dart';

class DecryptionErrorView extends StatelessWidget {
  final String moduleName;
  final bool isFormatError;
  final VoidCallback onReset;
  final EdgeInsetsGeometry? contentPadding;

  const DecryptionErrorView({
    super.key,
    required this.moduleName,
    this.isFormatError = false,
    required this.onReset,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = isFormatError ? '本地$moduleName数据格式损坏' : '本地$moduleName解密失败';
    final description = isFormatError
        ? '本地缓存的$moduleName数据 JSON 结构异常或版本不兼容，已阻止按空数据静默展示。\n'
            '您的教务隐私数据不会被上传泄露。可通过重新同步教务恢复，或重置损坏的本地缓存。'
        : '由于主安全密钥变更或本地缓存数据损坏，无法解密既有$moduleName数据。\n'
            '您的教务隐私数据不会被上传泄露。可通过重新同步教务恢复，或重置损坏的本地密文。';

    return Center(
      child: SingleChildScrollView(
        padding: contentPadding ??
            const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: LiquidGlassSurfaceCard(
            borderRadius: 28,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isFormatError
                    ? Icons.broken_image_outlined
                    : Icons.lock_reset_rounded,
                size: 72,
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const WebViewLoginScreen()),
                );
              },
              icon: const Icon(Icons.cloud_sync_rounded, size: 22),
              label: const Text(
                '登录强智教务重新同步',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => LiquidGlassDialog(
                    title: const Text('重置损坏的本地数据'),
                    content: const Text(
                      '确定要重置本地密文缓存吗？\n\n'
                      '重置后将清除损坏的加密缓存并安全重新生成本地主密钥，无需重新签署法律协议。',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('取消'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('确定重置'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  ScheduleProvider? sp;
                  GradesProvider? gp;
                  ExamsProvider? ep;
                  if (context.mounted) {
                    try { sp = context.read<ScheduleProvider>(); } on Object catch (_) {}
                    try { gp = context.read<GradesProvider>(); } on Object catch (_) {}
                    try { ep = context.read<ExamsProvider>(); } on Object catch (_) {}
                  }
                  final resetReport =
                      await StorageService.resetCorruptedDataWithReport();
                  if (resetReport.clearedModules.contains('课表')) {
                    sp?.resetInMemoryAfterCorruptReset();
                  }
                  if (resetReport.clearedModules.contains('成绩')) {
                    gp?.resetInMemoryAfterCorruptReset();
                  }
                  if (resetReport.clearedModules.contains('考试')) {
                    ep?.resetInMemoryAfterCorruptReset();
                  }
                  if (!resetReport.success) {
                    if (context.mounted) {
                      final detail = resetReport.failedModule != null
                          ? '清空“${resetReport.failedModule}”损坏缓存失败，已中止后续清理并保留未受损数据，请重试'
                          : '销毁损坏密钥失败，请重试或检查安全存储状态';
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(detail),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                    }
                    return;
                  }
                  if (context.mounted) {
                    onReset();
                  }
                }
              },
              icon: const Icon(Icons.delete_sweep_rounded),
              label: const Text('重置并清空损坏数据'),
            ),
          ],
        ),
          ),
        ),
      ),
    );
  }
}

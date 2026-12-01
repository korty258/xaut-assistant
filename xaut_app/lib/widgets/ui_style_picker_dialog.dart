import 'dart:async' show unawaited;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../providers/appearance_provider.dart';
import 'glass/liquid_glass_chrome.dart';

/// 首次安装 / 版本更新后及「更多操作」菜单共用的界面风格选择弹窗。
///
/// 支持用户在「液态玻璃（新）」与「经典样式（Material 3 原 UI）」之间自由选择与随时切换。
class UiStylePickerDialog extends StatefulWidget {
  final bool isOnboarding;
  final AppUiStyle initialStyle;

  const UiStylePickerDialog({
    super.key,
    required this.isOnboarding,
    required this.initialStyle,
  });

  /// 打开界面风格选择弹窗。
  static Future<AppUiStyle?> show(
    BuildContext context, {
    bool isOnboarding = false,
  }) {
    final appearance = AppearanceProvider.maybeRead(context);
    final initial = appearance?.uiStyle ?? AppUiStyle.liquidGlass;
    return showDialog<AppUiStyle>(
      context: context,
      barrierDismissible: !isOnboarding,
      builder: (_) => UiStylePickerDialog(
        isOnboarding: isOnboarding,
        initialStyle: initial,
      ),
    );
  }

  @override
  State<UiStylePickerDialog> createState() => _UiStylePickerDialogState();
}

class _UiStylePickerDialogState extends State<UiStylePickerDialog> {
  late AppUiStyle _selectedStyle;

  @override
  void initState() {
    super.initState();
    _selectedStyle = widget.initialStyle;
  }

  Future<void> _applyAndClose() async {
    final appearance = AppearanceProvider.maybeRead(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    final style = _selectedStyle;
    final hasBottomTabBar = LiquidGlassChromeScope.hasBottomTabBarOf(context);

    await appearance?.setUiStyle(style);
    if (!mounted) return;
    navigator.pop(style);

    if (!widget.isOnboarding && messenger != null) {
      final isClassic = style == AppUiStyle.classicMaterial;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isClassic
                  ? '已切换为「经典样式（Material 3 原 UI）」'
                  : '已切换为「液态玻璃（Liquid Glass）」',
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            margin: (!isClassic && hasBottomTabBar)
                ? const EdgeInsets.fromLTRB(16, 0, 16, 92)
                : null,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !widget.isOnboarding,
      child: LiquidGlassDialog(
        maxWidth: 460,
        icon: Icon(
          Icons.palette_outlined,
          size: 32,
          color: theme.colorScheme.primary,
        ),
        title: Text(widget.isOnboarding ? '选择你喜欢的界面风格' : '切换界面风格'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.isOnboarding
                  ? '金花助手现已支持全新液态玻璃与经典 Material 3 双界面风格，后续随时可在右上角「更多操作」菜单中切换。'
                  : '切换后立即生效，不会影响本地课表、成绩、考试数据或当前浏览状态。',
              style: TextStyle(
                fontSize: 12.5,
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            _StyleOptionCard(
              style: AppUiStyle.liquidGlass,
              selected: _selectedStyle == AppUiStyle.liquidGlass,
              title: '液态玻璃（新）',
              badge: '推荐',
              description: '柔和光幕背景、通透磨砂卡片与悬浮胶囊导航栏，并支持「减弱透明与动态模糊」。',
              onTap: () => setState(() => _selectedStyle = AppUiStyle.liquidGlass),
            ),
            const SizedBox(height: 10),
            _StyleOptionCard(
              style: AppUiStyle.classicMaterial,
              selected: _selectedStyle == AppUiStyle.classicMaterial,
              title: '经典样式（原 UI）',
              description: '回归原生 Material 3 顶栏、贴底导航栏与清爽卡片布局，低渲染负载且紧凑高效。',
              onTap: () =>
                  setState(() => _selectedStyle = AppUiStyle.classicMaterial),
            ),
          ],
        ),
        actions: [
          if (!widget.isOnboarding)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
          FilledButton.icon(
            onPressed: () => unawaited(_applyAndClose()),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: Text(widget.isOnboarding ? '开始使用' : '应用风格'),
          ),
        ],
      ),
    );
  }
}

class _StyleOptionCard extends StatelessWidget {
  final AppUiStyle style;
  final bool selected;
  final String title;
  final String? badge;
  final String description;
  final VoidCallback onTap;

  const _StyleOptionCard({
    required this.style,
    required this.selected,
    required this.title,
    this.badge,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final borderColor = selected
        ? primary
        : theme.colorScheme.outlineVariant.withValues(alpha: 0.75);
    final bgColor = selected
        ? primary.withValues(alpha: isDark ? 0.16 : 0.08)
        : theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: isDark ? 0.35 : 0.45,
          );

    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: borderColor,
                width: selected ? 1.8 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MiniStylePreview(style: style, theme: theme),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          if (badge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: primary.withValues(
                                  alpha: isDark ? 0.28 : 0.14,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                badge!,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  color: primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? primary : theme.colorScheme.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 轻量迷你视觉示意图：直观区分液态玻璃悬浮胶囊与经典 Material 3 贴底导航布局。
class _MiniStylePreview extends StatelessWidget {
  final AppUiStyle style;
  final ThemeData theme;

  const _MiniStylePreview({
    required this.style,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = theme.brightness == Brightness.dark;
    final isGlass = style == AppUiStyle.liquidGlass;
    final primary = theme.colorScheme.primary;

    return Container(
      width: 48,
      height: 64,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        gradient: isGlass
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF102040), Color(0xFF1A2948)]
                    : const [Color(0xFFDCEBFF), Color(0xFFF3ECFF)],
              )
            : null,
        color: isGlass ? null : theme.colorScheme.surface,
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          // 顶栏示意
          Container(
            height: 13,
            margin: isGlass
                ? const EdgeInsets.fromLTRB(4, 4, 4, 0)
                : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: isGlass
                  ? Colors.white.withValues(alpha: isDark ? 0.16 : 0.72)
                  : theme.colorScheme.surfaceContainerHighest,
              borderRadius:
                  isGlass ? BorderRadius.circular(6) : BorderRadius.zero,
            ),
          ),
          // 内容卡片示意
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 5, 5, 4),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isGlass
                            ? Colors.white.withValues(alpha: isDark ? 0.14 : 0.76)
                            : theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(isGlass ? 6 : 4),
                        border: Border.all(
                          color: isGlass
                              ? Colors.white.withValues(alpha: isDark ? 0.2 : 0.85)
                              : theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.5),
                          width: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 底部导航栏示意（悬浮胶囊 vs 贴底 NavigationBar）
          Container(
            height: isGlass ? 11 : 13,
            margin: isGlass
                ? const EdgeInsets.fromLTRB(6, 0, 6, 4)
                : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: isGlass
                  ? Colors.white.withValues(alpha: isDark ? 0.20 : 0.82)
                  : theme.colorScheme.surfaceContainer,
              borderRadius:
                  isGlass ? BorderRadius.circular(8) : BorderRadius.zero,
              border: isGlass
                  ? Border.all(
                      color: primary.withValues(alpha: 0.45),
                      width: 0.7,
                    )
                  : Border(
                      top: BorderSide(
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.5),
                        width: 0.6,
                      ),
                    ),
            ),
            child: Center(
              child: Container(
                width: 14,
                height: 4,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

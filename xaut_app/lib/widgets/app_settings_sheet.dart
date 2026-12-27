import 'dart:async' show unawaited;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:provider/provider.dart';
import '../providers/appearance_provider.dart';
import '../providers/schedule_provider.dart';
import '../screens/legal_gate_screen.dart';
import 'diagnostics_dialog.dart';
import 'ui_style_picker_dialog.dart';
import 'glass/liquid_glass_chrome.dart';

/// 独立「设置与关于」底部抽屉，分层收纳低频/全局偏好与合规诊断入口。
///
/// 双风格自适应：液态玻璃模式使用超椭圆毛玻璃/减弱透明实心容器，经典 Material 3 模式使用原生圆角底板。
class AppSettingsSheet extends StatelessWidget {
  final BuildContext hostContext;
  final bool hasBottomTabBar;

  const AppSettingsSheet({
    super.key,
    required this.hostContext,
    required this.hasBottomTabBar,
  });

  /// 打开「设置与关于」底部抽屉。
  static Future<void> show(BuildContext context) {
    final hostHasBottomTabBar = LiquidGlassChromeScope.hasBottomTabBarOf(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppSettingsSheet(
        hostContext: context,
        hasBottomTabBar: hostHasBottomTabBar,
      ),
    );
  }

  static ScheduleProvider? _maybeWatchSchedule(BuildContext context) {
    try {
      return context.watch<ScheduleProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  void _showReduceTransparencySnackBar(bool next) {
    if (!hostContext.mounted) return;
    showAdaptiveSnackBar(
      hostContext,
      content: Text(
        next
            ? '已开启「减弱透明与动态模糊」（高对比实心表面模式）'
            : '已恢复标准液态玻璃透明效果',
      ),
      duration: const Duration(seconds: 2),
      avoidBottomTabBar: hasBottomTabBar,
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.primary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildSectionCard(
    ThemeData theme, {
    required bool isClassic,
    required bool reduceTransparency,
    required List<Widget> children,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isClassic
        ? theme.colorScheme.surfaceContainerLow
        : (reduceTransparency
            ? (isDark ? const Color(0xFF1A243A) : Colors.white)
            : (isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.white.withValues(alpha: 0.68)));
    final borderColor = isClassic
        ? theme.colorScheme.outlineVariant.withValues(alpha: 0.6)
        : (isDark
            ? Colors.white.withValues(alpha: reduceTransparency ? 0.16 : 0.12)
            : (reduceTransparency
                ? theme.colorScheme.outlineVariant.withValues(alpha: 0.72)
                : Colors.white.withValues(alpha: 0.90)));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(isClassic ? 14 : 18),
          side: BorderSide(color: borderColor, width: 0.9),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }

  Widget _buildDivider(ThemeData theme) {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final appearance = AppearanceProvider.maybeWatch(context);
    final schedule = _maybeWatchSchedule(context);
    final isClassic = appearance?.isClassicUi ?? false;
    final reduceTransparency =
        GlassAccessibilityData.of(context).reduceTransparency;
    final showHapticToggle = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    final bodyContent = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '设置与关于',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      tooltip: '关闭',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              if (appearance != null) ...[
                _buildSectionHeader(theme, '外观与交互'),
                _buildSectionCard(
                  theme,
                  isClassic: isClassic,
                  reduceTransparency: reduceTransparency,
                  children: [
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      leading: Icon(
                        isClassic
                            ? Icons.auto_awesome_outlined
                            : Icons.layers_outlined,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        '切换界面风格',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isClassic ? '经典样式' : '液态玻璃',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      onTap: () {
                        AppearanceProvider.triggerSelectionHaptic(context);
                        Navigator.of(context).pop();
                        if (hostContext.mounted) {
                          unawaited(UiStylePickerDialog.show(hostContext));
                        }
                      },
                    ),
                    if (!isClassic) ...[
                      _buildDivider(theme),
                      SwitchListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        secondary: Icon(
                          appearance.reduceTransparency
                              ? Icons.blur_off_rounded
                              : Icons.blur_on_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        title: const Text(
                          '减弱透明与动态模糊',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        value: appearance.reduceTransparency,
                        onChanged: (next) {
                          AppearanceProvider.triggerSelectionHaptic(context);
                          unawaited(appearance.setReduceTransparency(next));
                          _showReduceTransparencySnackBar(next);
                        },
                      ),
                    ],
                    if (showHapticToggle) ...[
                      _buildDivider(theme),
                      SwitchListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        secondary: Icon(
                          Icons.vibration_rounded,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        title: const Text(
                          '触觉反馈',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          '切换页面、滑动翻周与控件点击时提供轻微震动反馈',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        value: appearance.hapticFeedbackEnabled,
                        onChanged: (next) {
                          unawaited(appearance.setHapticFeedbackEnabled(next));
                          if (next) {
                            AppearanceProvider.triggerSelectionHaptic(context);
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ],

              if (schedule != null) ...[
                _buildSectionHeader(theme, '课表显示'),
                _buildSectionCard(
                  theme,
                  isClassic: isClassic,
                  reduceTransparency: reduceTransparency,
                  children: [
                    SwitchListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      secondary: Icon(
                        Icons.view_week_outlined,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        '无课周末自动收起',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      subtitle: Text(
                        '周六、周日无课时自动隐藏空白列，拓宽工作日课程卡片',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      value: schedule.autoHideEmptyWeekend,
                      onChanged: (next) {
                        AppearanceProvider.triggerSelectionHaptic(context);
                        unawaited(schedule.setAutoHideEmptyWeekend(next));
                      },
                    ),
                  ],
                ),
              ],

              _buildSectionHeader(theme, '诊断与合规'),
              _buildSectionCard(
                theme,
                isClassic: isClassic,
                reduceTransparency: reduceTransparency,
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: Icon(
                      Icons.bug_report_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text(
                      '查看诊断摘要',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () {
                      AppearanceProvider.triggerSelectionHaptic(context);
                      Navigator.of(context).pop();
                      if (hostContext.mounted) {
                        unawaited(DiagnosticsDialog.show(hostContext));
                      }
                    },
                  ),
                  _buildDivider(theme),
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: Icon(
                      Icons.policy_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    title: const Text(
                      '关于与法律条款',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () {
                      AppearanceProvider.triggerSelectionHaptic(context);
                      Navigator.of(context).pop();
                      if (hostContext.mounted) {
                        unawaited(
                          Navigator.of(hostContext).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LegalGateScreen(isGate: false),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (isClassic) {
      return Material(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: bodyContent,
      );
    }

    if (reduceTransparency) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: isDark ? const Color(0xFF151E32) : const Color(0xFFF8FBFF),
          shape: const ContinuousRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(56)),
          ),
          shadows: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.14),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: ClipPath(
          clipper: const ShapeBorderClipper(
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(56)),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: bodyContent,
          ),
        ),
      );
    }

    return GlassContainer.card(
      padding: EdgeInsets.zero,
      useOwnLayer: true,
      clipBehavior: Clip.antiAlias,
      shape: const LiquidRoundedSuperellipse(borderRadius: 28),
      color: isDark
          ? const Color(0xFF141C2E).withValues(alpha: 0.84)
          : Colors.white.withValues(alpha: 0.88),
      child: InheritedGlassSurfaceStyle(
        surfaceStyle: GlassSurfaceStyle.solid,
        child: Material(
          type: MaterialType.transparency,
          child: bodyContent,
        ),
      ),
    );
  }
}

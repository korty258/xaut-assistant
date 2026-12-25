import 'dart:async' show unawaited;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 应用界面视觉风格枚举。
enum AppUiStyle {
  /// 新版液态玻璃风格（v3.0 默认）
  liquidGlass,

  /// 经典原生 Material 3 风格（v2.4.x 原 UI）
  classicMaterial,
}

/// 启动前一次性并行读取的外观状态快照。
typedef AppearanceStartupState = ({
  bool reduceTransparency,
  AppUiStyle uiStyle,
  bool hasChosenUiStyle,
  bool hapticFeedbackEnabled,
});

/// 应用外观与无障碍视觉偏好管理（本地 SharedPreferences 持久化，撤回授权时同步清空）。
class AppearanceProvider extends ChangeNotifier {
  static const String reduceTransparencyKey = 'jinhua_reduce_transparency_v1';
  static const String uiStyleKey = 'jinhua_ui_style_v1';
  static const String hapticFeedbackKey = 'jinhua_haptic_feedback_v1';
  static const String _liquidGlassValue = 'liquid_glass';
  static const String _classicMaterialValue = 'classic_material';

  bool _reduceTransparency;
  AppUiStyle _uiStyle;
  bool _hasChosenUiStyle;
  bool _hapticFeedbackEnabled;

  static bool _liquidGlassShadersWarmed = false;
  static Future<void>? _liquidGlassShaderWarmupInFlight;

  @visibleForTesting
  static Future<void> Function()? debugShaderWarmupAction;

  @visibleForTesting
  static bool get debugLiquidGlassShadersWarmed => _liquidGlassShadersWarmed;

  @visibleForTesting
  static void resetShaderWarmupForTesting() {
    _liquidGlassShadersWarmed = false;
    _liquidGlassShaderWarmupInFlight = null;
    debugShaderWarmupAction = null;
  }

  /// Windows / Linux 桌面端走 Skia + ANGLE，跳过重型 GLSL->HLSL 片段着色器编译，
  /// 直接采用零着色器的硬件 `BackdropFilter` 磨砂玻璃（`GlassThemeData.minimal()`）以保证秒级冷启动。
  static bool get isDesktopShaderFreePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  /// 在非 Web、非 Windows/Linux 桌面端幂等单飞预热 Liquid Glass 着色器。
  /// 成功后缓存已完成状态避免重复预热；失败时清除在途标记以便后续重试，不向上抛出异常。
  static Future<void> ensureLiquidGlassShadersWarmed() {
    if (kIsWeb || isDesktopShaderFreePlatform || _liquidGlassShadersWarmed) {
      return Future<void>.value();
    }
    final existing = _liquidGlassShaderWarmupInFlight;
    if (existing != null) {
      return existing;
    }
    final action = debugShaderWarmupAction ?? LiquidGlassWidgets.initialize;
    late final Future<void> future;
    future = Future<void>.sync(action).then(
      (_) {
        _liquidGlassShadersWarmed = true;
        if (identical(_liquidGlassShaderWarmupInFlight, future)) {
          _liquidGlassShaderWarmupInFlight = null;
        }
      },
      onError: (Object e) {
        if (identical(_liquidGlassShaderWarmupInFlight, future)) {
          _liquidGlassShaderWarmupInFlight = null;
        }
        debugPrint('LiquidGlassWidgets.initialize error: $e');
      },
    );
    _liquidGlassShaderWarmupInFlight = future;
    return future;
  }

  AppearanceProvider({
    bool initialReduceTransparency = false,
    AppUiStyle initialUiStyle = AppUiStyle.liquidGlass,
    bool initialHasChosenUiStyle = true,
    bool initialHapticFeedbackEnabled = true,
  })  : _reduceTransparency = initialReduceTransparency,
        _uiStyle = initialUiStyle,
        _hasChosenUiStyle = initialHasChosenUiStyle,
        _hapticFeedbackEnabled = initialHapticFeedbackEnabled;

  /// 是否开启「减弱界面透明与动态模糊」（高对比实心表面 + 零自定义片段着色器模式）。
  bool get reduceTransparency => _reduceTransparency;

  /// 当前选用的界面视觉风格。
  AppUiStyle get uiStyle => _uiStyle;

  /// 是否处于经典原生 Material 3（原 UI）风格。
  bool get isClassicUi => _uiStyle == AppUiStyle.classicMaterial;

  /// 用户是否已在首次安装或大版本更新后完成界面风格选择。
  bool get hasChosenUiStyle => _hasChosenUiStyle;

  /// 是否开启轻微触觉反馈（默认开启，仅移动端生效）。
  bool get hapticFeedbackEnabled => _hapticFeedbackEnabled;

  /// 将持久化字符串解码为 [AppUiStyle]，未记录或异常值返回 `null`。
  static AppUiStyle? decodeUiStyle(String? raw) {
    switch (raw) {
      case _liquidGlassValue:
        return AppUiStyle.liquidGlass;
      case _classicMaterialValue:
        return AppUiStyle.classicMaterial;
      default:
        return null;
    }
  }

  /// 将 [AppUiStyle] 编码为持久化字符串。
  static String encodeUiStyle(AppUiStyle style) {
    switch (style) {
      case AppUiStyle.liquidGlass:
        return _liquidGlassValue;
      case AppUiStyle.classicMaterial:
        return _classicMaterialValue;
    }
  }

  /// 冷启动前同步读取用户持久化配置，避免首帧闪烁。
  static Future<bool> loadReduceTransparency() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(reduceTransparencyKey) ?? false;
    } on Object catch (_) {
      return false;
    }
  }

  /// 冷启动前同步读取用户已保存的界面风格（若未选择则返回 `null`）。
  static Future<AppUiStyle?> loadSavedUiStyle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return decodeUiStyle(prefs.getString(uiStyleKey));
    } on Object catch (_) {
      return null;
    }
  }

  /// 冷启动前同步读取用户已保存的触觉反馈开关（默认开启）。
  static Future<bool> loadHapticFeedbackEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(hapticFeedbackKey) ?? true;
    } on Object catch (_) {
      return true;
    }
  }

  /// 冷启动前一次性读取完整外观偏好与引导完成态。
  static Future<AppearanceStartupState> loadStartupState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final reduce = prefs.getBool(reduceTransparencyKey) ?? false;
      final savedStyle = decodeUiStyle(prefs.getString(uiStyleKey));
      final haptic = prefs.getBool(hapticFeedbackKey) ?? true;
      return (
        reduceTransparency: reduce,
        uiStyle: savedStyle ?? AppUiStyle.liquidGlass,
        hasChosenUiStyle: savedStyle != null,
        hapticFeedbackEnabled: haptic,
      );
    } on Object catch (_) {
      return (
        reduceTransparency: false,
        uiStyle: AppUiStyle.liquidGlass,
        hasChosenUiStyle: false,
        hapticFeedbackEnabled: true,
      );
    }
  }

  /// 在可能未挂载 [AppearanceProvider] 的隔离单测树中安全订阅状态。
  static AppearanceProvider? maybeWatch(BuildContext context) {
    try {
      return context.watch<AppearanceProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  /// 在可能未挂载 [AppearanceProvider] 的隔离单测树中安全读取实例。
  static AppearanceProvider? maybeRead(BuildContext context) {
    try {
      return context.read<AppearanceProvider>();
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  /// 订阅当前是否启用经典 Material 3（原 UI）模式（无 Provider 时默认液态玻璃）。
  static bool isClassicUiOf(BuildContext context) {
    return maybeWatch(context)?.isClassicUi ?? false;
  }

  /// 非订阅读取当前是否启用经典 Material 3（原 UI）模式（供回调/弹窗弹出使用）。
  static bool readIsClassicUi(BuildContext context) {
    return maybeRead(context)?.isClassicUi ?? false;
  }

  Future<void> setReduceTransparency(bool value) async {
    if (_reduceTransparency == value) return;
    _reduceTransparency = value;
    if (!value && _uiStyle == AppUiStyle.liquidGlass) {
      unawaited(ensureLiquidGlassShadersWarmed());
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(reduceTransparencyKey, value);
    } on Object catch (_) {
      // 偏好写入异常不影响内存态即时生效
    }
  }

  Future<void> toggleReduceTransparency() =>
      setReduceTransparency(!_reduceTransparency);

  /// 设置并持久化界面风格，同时标记已完成首次/更新后风格选择。
  Future<void> setUiStyle(AppUiStyle style) async {
    final changed = _uiStyle != style || !_hasChosenUiStyle;
    _uiStyle = style;
    _hasChosenUiStyle = true;
    if (style == AppUiStyle.liquidGlass && !_reduceTransparency) {
      unawaited(ensureLiquidGlassShadersWarmed());
    }
    if (changed) {
      notifyListeners();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(uiStyleKey, encodeUiStyle(style));
    } on Object catch (_) {
      // 偏好写入异常不影响内存态即时生效
    }
  }

  static bool _canTriggerHaptic(BuildContext context) {
    if (kIsWeb) return false;
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobile) return false;
    return maybeRead(context)?.hapticFeedbackEnabled ?? true;
  }

  /// 仅在 Android / iOS 且启用触觉反馈时触发轻微选择反馈；桌面端与 Web 静默跳过。
  static void triggerSelectionHaptic(BuildContext context) {
    if (!_canTriggerHaptic(context)) return;
    unawaited(HapticFeedback.selectionClick().catchError((_) {}));
  }

  /// 仅在 Android / iOS 且启用触觉反馈时触发轻触碰撞反馈；桌面端与 Web 静默跳过。
  static void triggerLightImpact(BuildContext context) {
    if (!_canTriggerHaptic(context)) return;
    unawaited(HapticFeedback.lightImpact().catchError((_) {}));
  }

  /// 设置并持久化触觉反馈开关。
  Future<void> setHapticFeedbackEnabled(bool value) async {
    if (_hapticFeedbackEnabled == value) return;
    _hapticFeedbackEnabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(hapticFeedbackKey, value);
    } on Object catch (_) {
      // 偏好写入异常不影响内存态即时生效
    }
  }

  /// 撤回法律授权后重置内存态偏好为默认值（并恢复未选择态）。
  void resetToDefault() {
    if (!_reduceTransparency &&
        _uiStyle == AppUiStyle.liquidGlass &&
        !_hasChosenUiStyle &&
        _hapticFeedbackEnabled) {
      return;
    }
    _reduceTransparency = false;
    _uiStyle = AppUiStyle.liquidGlass;
    _hasChosenUiStyle = false;
    _hapticFeedbackEnabled = true;
    notifyListeners();
  }
}

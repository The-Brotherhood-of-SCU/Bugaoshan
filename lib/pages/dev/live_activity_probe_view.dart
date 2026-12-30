import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/services/reminder/live_activity_service.dart';

/// 探针文案所属的实时通知平台。
///
/// 仅 vivo OriginOS 使用「原子岛」；荣耀 MagicOS 使用「灵动胶囊」；其他原生
/// Android 使用通用的「实时通知」；iOS / macOS 保留「灵动岛」。
enum _LiveUpdateProbeFlavor { ios, origin, magic, nativeAndroid }

/// 课程实时活动探针视图。
///
/// 用于在课表数据不可用、或当前不在上课时段时验证原子岛 / 灵动胶囊 / 灵动岛与锁屏的渲染形态：
/// 直接经原生通道启动一条示例会话，跳过「当前必须有课」这一业务前提。
///
/// 与业务链路的分工：本探针不经过 [LiveActivityCoordinator]，验证范围是原生投递
/// 与系统渲染，不含课程判定与生命周期编排。
///
/// 并发说明：若调用时确实处于上课时段，协调器会在下一次前台恢复时按真实课程
/// 覆盖当前会话：它只比对自身记录的会话标识，不感知探针启动的会话。这是预期
/// 行为：探针用于单次界面验证，不与业务链路并行维护同一条会话。
///
/// 仅提供内容本体，由 [ProbePage] 与本地提醒探针同页渲染。
class LiveActivityProbeView extends StatefulWidget {
  const LiveActivityProbeView({super.key, this.service});

  /// 注入用服务实例，缺省时使用默认通道实现。
  final LiveActivityService? service;

  /// 输入项的 Key，供 widget 测试定位。
  static const courseNameFieldKey = Key('liveActivityProbeCourseNameField');
  static const locationFieldKey = Key('liveActivityProbeLocationField');
  static const nextCourseNameFieldKey = Key(
    'liveActivityProbeNextCourseNameField',
  );
  static const durationFieldKey = Key('liveActivityProbeDurationField');

  @override
  State<LiveActivityProbeView> createState() => _LiveActivityProbeViewState();
}

class _LiveActivityProbeViewState extends State<LiveActivityProbeView> {
  /// 默认示例时长。取值较短，便于快速走完「启动 → 倒计时 → 自动结束」全流程，
  /// 同时留出切至主屏、点击胶囊展开大卡的操作时间。
  static const int _defaultDurationMinutes = 30;

  /// 示例时长上限（10 小时）。正常课程不会这么长，这里主要用于避免
  /// 极端输入导致倒计时溢出，同时保证紧凑态倒计时宽度可控。
  static const int _maxDurationMinutes = 600;

  late final LiveActivityService _service =
      widget.service ?? LiveActivityService();
  final TextEditingController _courseNameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _nextCourseNameController =
      TextEditingController();
  final TextEditingController _durationController = TextEditingController(
    text: '$_defaultDurationMinutes',
  );

  bool _sampleFieldsInitialized = false;
  bool _busy = false;
  bool? _supported;
  String? _platformFlavor;
  String? _error;

  /// 当前输入的示例时长（分钟）；为空或非正整数时返回 null。
  int? get _durationMinutes {
    final minutes = int.tryParse(_durationController.text.trim());
    if (minutes == null || minutes <= 0 || minutes > _maxDurationMinutes) {
      return null;
    }
    return minutes;
  }

  @override
  void initState() {
    super.initState();
    _refreshSupport();
    _refreshPlatformFlavor();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sampleFieldsInitialized) return;
    final l10n = AppLocalizations.of(context)!;
    _courseNameController.text = l10n.liveActivityProbeSampleCourse;
    _locationController.text = l10n.liveActivityProbeSampleLocation;
    _nextCourseNameController.text = l10n.liveActivityProbeSampleNext;
    _sampleFieldsInitialized = true;
  }

  @override
  void dispose() {
    _courseNameController.dispose();
    _locationController.dispose();
    _nextCourseNameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _refreshSupport() async {
    final supported = await _service.isSupported();
    if (mounted) setState(() => _supported = supported);
  }

  Future<void> _refreshPlatformFlavor() async {
    final flavor = await _service.platformFlavor();
    if (mounted) setState(() => _platformFlavor = flavor);
  }

  _LiveUpdateProbeFlavor get _flavor {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return _LiveUpdateProbeFlavor.ios;
    }
    return switch (_platformFlavor) {
      'origin' => _LiveUpdateProbeFlavor.origin,
      'magic' => _LiveUpdateProbeFlavor.magic,
      _ => _LiveUpdateProbeFlavor.nativeAndroid,
    };
  }

  /// 将平台异常映射为可操作的提示文案。
  ///
  /// 三种前置条件不满足时（不支持、未授权、非前台）在系统层面均表现为「无任何反应」，
  /// 若直接把 PlatformException 原文交给使用者则无法定位原因，故逐一给出对应处置方式。
  String _describe(Object error, AppLocalizations l10n) {
    if (error is LiveActivityUnsupportedException) {
      return _flavor == _LiveUpdateProbeFlavor.ios
          ? l10n.liveActivityProbeUnsupported
          : l10n.liveActivityProbeUnsupportedAndroid;
    }
    if (error is LiveActivityNotAuthorizedException) {
      return l10n.liveActivityProbeNotAuthorized;
    }
    if (error is LiveActivityForegroundRequiredException) {
      return l10n.liveActivityProbeForegroundRequired;
    }
    return '${l10n.liveActivityProbeFailed}: $error';
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final minutes = _durationMinutes;
    final courseName = _courseNameController.text.trim();
    final location = _locationController.text.trim();
    final nextCourseName = _nextCourseNameController.text.trim();
    if (minutes == null || courseName.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.startSample(
        courseName: courseName,
        location: location,
        nextCourseName: nextCourseName.isEmpty ? null : nextCourseName,
        duration: Duration(minutes: minutes),
      );
      messenger.showSnackBar(
        SnackBar(content: Text(_probeStartedMessage(l10n))),
      );
    } catch (e) {
      setState(() => _error = _describe(e, l10n));
    } finally {
      await _refreshSupport();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _end() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await _service.end();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.liveActivityProbeEnded)),
      );
    } catch (e) {
      setState(() => _error = _describe(e, l10n));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _probeTitle(AppLocalizations l10n) => switch (_flavor) {
    _LiveUpdateProbeFlavor.ios => l10n.liveActivityProbeTitle,
    _LiveUpdateProbeFlavor.origin => l10n.liveActivityProbeOriginTitle,
    _LiveUpdateProbeFlavor.magic => l10n.liveActivityProbeMagicTitle,
    _LiveUpdateProbeFlavor.nativeAndroid => l10n.liveActivityProbeNativeTitle,
  };

  String _probeActionLabel(AppLocalizations l10n) => switch (_flavor) {
    _LiveUpdateProbeFlavor.ios => l10n.liveActivityProbeAction,
    _LiveUpdateProbeFlavor.origin => l10n.liveActivityProbeOriginAction,
    _LiveUpdateProbeFlavor.magic => l10n.liveActivityProbeMagicAction,
    _LiveUpdateProbeFlavor.nativeAndroid => l10n.liveActivityProbeNativeAction,
  };

  String _probeStartedMessage(AppLocalizations l10n) => switch (_flavor) {
    _LiveUpdateProbeFlavor.ios => l10n.liveActivityProbeStarted,
    _LiveUpdateProbeFlavor.origin => l10n.liveActivityProbeOriginStarted,
    _LiveUpdateProbeFlavor.magic => l10n.liveActivityProbeMagicStarted,
    _LiveUpdateProbeFlavor.nativeAndroid => l10n.liveActivityProbeNativeStarted,
  };

  /// 构建系统实时活动可用性状态行。
  ///
  /// 保持 ListTile 默认 contentPadding，使左侧图标列与同级列表项对齐。
  Widget _buildStatusRow(AppLocalizations l10n, ThemeData theme) {
    final supported = _supported;
    final ok = supported == true;
    return ListTile(
      leading: Icon(
        ok ? Icons.sensors : Icons.sensors_off,
        color: ok ? theme.colorScheme.primary : theme.colorScheme.error,
      ),
      title: Text(l10n.liveActivityProbeStatusTitle),
      subtitle: Text(
        supported == null
            ? l10n.liveActivityProbeRunning
            : (ok
                  ? l10n.liveActivityProbeStatusSupported
                  : l10n.liveActivityProbeStatusUnsupported),
        style: theme.textTheme.bodySmall,
      ),
    );
  }

  /// 构建单个可编辑测试字段行，保持与同级 ListTile 的图标列对齐。
  Widget _buildTextFieldTile({
    required Key fieldKey,
    required IconData icon,
    required TextEditingController controller,
    required String label,
    String? errorText,
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: TextField(
        key: fieldKey,
        controller: controller,
        textInputAction: textInputAction,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          errorText: errorText,
          errorMaxLines: 2,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() => _error = null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final minutes = _durationMinutes;
    final courseName = _courseNameController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusRow(l10n, theme),
        const Divider(height: 24),
        _buildTextFieldTile(
          fieldKey: LiveActivityProbeView.courseNameFieldKey,
          icon: Icons.menu_book_outlined,
          controller: _courseNameController,
          label: l10n.liveActivityProbeCourseNameLabel,
          errorText: courseName.isEmpty
              ? l10n.liveActivityProbeCourseNameRequired
              : null,
        ),
        _buildTextFieldTile(
          fieldKey: LiveActivityProbeView.locationFieldKey,
          icon: Icons.place_outlined,
          controller: _locationController,
          label: l10n.liveActivityProbeLocationLabel,
        ),
        _buildTextFieldTile(
          fieldKey: LiveActivityProbeView.nextCourseNameFieldKey,
          icon: Icons.skip_next_outlined,
          controller: _nextCourseNameController,
          label: l10n.liveActivityProbeNextCourseNameLabel,
          textInputAction: TextInputAction.done,
        ),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: Text(l10n.liveActivityProbeDurationLabel),
          trailing: SizedBox(
            width: 112,
            child: TextField(
              key: LiveActivityProbeView.durationFieldKey,
              controller: _durationController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                isDense: true,
                suffixText: l10n.liveActivityProbeDurationUnit,
                errorText: minutes == null
                    ? l10n.liveActivityProbeDurationInvalid
                    : null,
                errorMaxLines: 2,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.punch_clock_outlined),
          title: Text(_probeTitle(l10n)),
          // 平台化按钮文案较长，放到副标题下方独占一行，避免把标题挤成多行。
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (minutes != null)
                Text(
                  l10n.liveActivityProbeSubtitle(minutes),
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                FilledButton.tonal(
                  onPressed:
                      _supported == false ||
                          minutes == null ||
                          courseName.isEmpty
                      ? null
                      : _start,
                  child: Text(_probeActionLabel(l10n)),
                ),
            ],
          ),
        ),
        // 启动后即可回到主屏查看胶囊 / 实时通知；如需立即收尾，用这里的结束入口。
        if (_supported == true)
          ListTile(
            leading: const Icon(Icons.stop_circle_outlined),
            title: Text(l10n.liveActivityProbeEndAction),
            trailing: TextButton(
              onPressed: _busy ? null : _end,
              child: Text(l10n.liveActivityProbeEndNowAction),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

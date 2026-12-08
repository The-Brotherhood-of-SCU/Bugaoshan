import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_detail_page.dart';
import 'package:bugaoshan/providers/app_config_provider.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/providers/classroom_provider.dart';
import 'package:bugaoshan/providers/course_provider.dart';
import 'package:bugaoshan/providers/scu_auth_provider.dart';
import 'package:bugaoshan/widgets/common/loading_widgets.dart';
import 'package:bugaoshan/widgets/common/login_required_widget.dart';
import 'package:bugaoshan/widgets/common/retryable_error_widget.dart';
import 'package:bugaoshan/widgets/common/styled_card.dart';
import 'package:bugaoshan/theme_shape.dart';
import 'package:bugaoshan/utils/system_insets.dart';

enum _ViewMode { campus, building, room }

class ClassroomPage extends StatefulWidget {
  const ClassroomPage({super.key});

  @override
  State<ClassroomPage> createState() => _ClassroomPageState();
}

class _ClassroomPageState extends State<ClassroomPage> {
  late final ClassroomProvider _provider;
  late final AppConfigProvider _appConfig = getIt<AppConfigProvider>();
  Timer? _clockTimer;

  ClassroomCampus? _selectedCampus;
  ClassroomBuilding? _selectedBuilding;

  _ViewMode _viewMode = _ViewMode.campus;
  DateTime _selectedDate = DateTime.now();
  int? _filterPeriodStart; // 筛选起始节次 1-12, null=不过滤
  int? _filterPeriodEnd; // 筛选结束节次 1-12, null=不过滤
  String? _search;
  bool _searchExpanded = false;
  final _searchTextController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _provider = getIt<ClassroomProvider>();
    getIt<ScuAuthProvider>().addListener(_onAuthChanged);
    _startClockTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onAuthChanged();
    });
  }

  void _startClockTimer() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    getIt<ScuAuthProvider>().removeListener(_onAuthChanged);
    _clockTimer?.cancel();
    _debounce?.cancel();
    _searchTextController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    final auth = getIt<ScuAuthProvider>();
    if (auth.isLoggedIn) _provider.ensureIndex();
  }

  Future<void> _queryBuilding(ClassroomBuilding building) async {
    _debounce?.cancel();
    _searchFocusNode.unfocus();
    _searchTextController.clear();
    setState(() {
      _search = null;
      _searchExpanded = false;
      _selectedBuilding = building;
      _viewMode = _ViewMode.room;
    });
    await _provider.queryAvailability(
      building: building,
      searchDate: _apiDate(_selectedDate),
    );
  }

  List<ClassroomBuilding> get _filteredBuildings {
    if (_selectedCampus == null) return [];
    return _provider.buildingsForCampus(_selectedCampus!.campusNumber);
  }

  String _apiDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _formatDate(DateTime date) {
    return '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      if (_selectedBuilding != null) {
        unawaited(_queryBuilding(_selectedBuilding!));
      }
    }
  }

  void _goToToday() {
    final today = DateTime.now();
    setState(() {
      _selectedDate = today;
    });
    if (_selectedBuilding != null) {
      _queryBuilding(_selectedBuilding!);
    }
  }

  int? _currentPeriod() {
    // 优先使用当前查询校区的时间表，各校区上课时间不同
    final campusName = _selectedCampus?.campusName;
    final campusSlots = campusName != null
        ? ScheduleConfig.timeSlotsForCampusName(campusName)
        : null;
    final timeSlots =
        campusSlots ??
        getIt<CourseProvider>().scheduleConfig.value?.timeSlots ??
        const [];
    if (timeSlots.isEmpty) return null;

    final now = DateTime.now();
    final currentMinutes = now.hour * 60 + now.minute;

    const preClassLeadMinutes = 15;

    for (var index = 0; index < timeSlots.length; index++) {
      final slot = timeSlots[index];
      final startMinutes = slot.startTime.hour * 60 + slot.startTime.minute;
      final endMinutes = slot.endTime.hour * 60 + slot.endTime.minute;
      if (currentMinutes >= startMinutes && currentMinutes < endMinutes) {
        return index + 1;
      }

      if (index == 0 &&
          currentMinutes >= startMinutes - preClassLeadMinutes &&
          currentMinutes < startMinutes) {
        return 1;
      }

      if (index + 1 < timeSlots.length) {
        final nextSlot = timeSlots[index + 1];
        final nextStartMinutes =
            nextSlot.startTime.hour * 60 + nextSlot.startTime.minute;
        if (currentMinutes >= endMinutes && currentMinutes < nextStartMinutes) {
          return index + 2;
        }
      }
    }
    return null;
  }

  List<ClassroomInfo> _visibleRooms() {
    final result = _provider.queryResult;
    if (result == null) return [];

    final start = _filterPeriodStart;
    final end = _filterPeriodEnd;
    if (start == null || end == null || !_isToday) {
      return result.classrooms;
    }

    return result.classrooms.where((room) {
      final statusMap = result.periodStatusMap(room.classroomNumber);
      for (int p = start; p <= end; p++) {
        final status = statusMap[p];
        if (status != null && status != ClassroomPeriodStatus.free) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _runSearch(String? v, {bool delay = false, bool force = false}) {
    _debounce?.cancel();
    setState(() => _search = v);
    final ok = ClassroomProvider.normalizeSearch(v ?? '').length >= 2;
    if (!ok || _selectedCampus == null) return _provider.clearSearch();
    _debounce = Timer(Duration(milliseconds: delay ? 400 : 0), () {
      _provider.searchClassrooms(
        v!,
        _selectedCampus!,
        _apiDate(_selectedDate),
        force: force,
      );
    });
  }

  void _startSearch() {
    setState(() {
      _searchExpanded = true;
      _search ??= '';
    });
    _searchFocusNode.requestFocus();
  }

  void _stopSearch() {
    _searchFocusNode.unfocus();
    _debounce?.cancel();
    setState(() {
      _searchExpanded = false;
      _search = null;
      _searchTextController.clear();
    });
    _provider.clearSearch();
  }

  void _clearSearchInput() {
    _searchTextController.clear();
    setState(() => _search = '');
    _provider.clearSearch();
    _searchFocusNode.requestFocus();
  }

  void _goBack() {
    if (_viewMode == _ViewMode.building &&
        (_searchExpanded || _search != null)) {
      return _stopSearch();
    }
    setState(() {
      switch (_viewMode) {
        case _ViewMode.room:
          _viewMode = _ViewMode.building;
          _selectedBuilding = null;
          _provider.clearCurrentQuery();
          break;
        case _ViewMode.building:
          _viewMode = _ViewMode.campus;
          _selectedCampus = null;
          break;
        case _ViewMode.campus:
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return PopScope(
      canPop: _viewMode == _ViewMode.campus,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _goBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.classroomQuery),
          leading: _viewMode != _ViewMode.campus
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _goBack,
                )
              : null,
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([_provider, getIt<ScuAuthProvider>()]),
          builder: (context, _) => _buildContent(l10n),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n) {
    final auth = getIt<ScuAuthProvider>();
    if (!auth.isLoggedIn) {
      return auth.isAutoLoggingIn
          ? const AutoLoginLoadingWidget()
          : const LoginRequiredWidget();
    }
    if (_provider.indexState == ClassroomLoadState.loading &&
        _provider.campuses.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_provider.indexError != null && _provider.campuses.isEmpty) {
      return _buildErrorWidget(
        _provider.indexError!,
        () => _provider.loadIndex(forceRefresh: true),
      );
    }

    switch (_viewMode) {
      case _ViewMode.campus:
        return _buildCampusView(l10n);
      case _ViewMode.building:
        return _buildBuildingView(l10n);
      case _ViewMode.room:
        return _buildRoomView(l10n);
    }
  }

  Widget _buildCampusView(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            l10n.selectCampus,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: withSystemBottomInset(
              context,
              EdgeInsets.fromLTRB(16, 0, 16, 16),
            ),
            itemCount: _provider.campuses.length,
            itemBuilder: (context, index) {
              final campus = _provider.campuses[index];
              return StyledCard(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.location_city_outlined),
                  title: Text(l10n.campusSuffix(campus.campusName)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    _stopSearch();
                    setState(() {
                      _selectedCampus = campus;
                      _viewMode = _ViewMode.building;
                    });
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBuildingView(AppLocalizations l10n) {
    final searching =
        ClassroomProvider.normalizeSearch(_search ?? '').length >= 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: _buildSearchArea(l10n),
        ),
        Expanded(
          child: searching
              ? _buildSearchResults(l10n)
              : _buildBuildingList(l10n),
        ),
      ],
    );
  }

  /// 顶部搜索区：收起时与「选择楼栋」标题同行显示圆形角标，
  /// 点击后展开为搜索框——与校园页搜索动画保持一致。
  Widget _buildSearchArea(AppLocalizations l10n) {
    return AnimatedSize(
      duration: _appConfig.cardSizeAnimationDuration.value,
      curve: AppCurves.ease,
      alignment: Alignment.topCenter,
      child: _searchExpanded
          ? _buildSearchField(l10n)
          : _buildSearchBadgeRow(l10n),
    );
  }

  Widget _buildSearchBadgeRow(AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.selectBuilding,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _buildSearchBadge(l10n),
      ],
    );
  }

  Widget _buildSearchBadge(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: l10n.classroomSearchHint,
      child: StyledCard(
        onTap: _startSearch,
        borderRadius: AppShapes.full,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.search, color: colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    return StyledCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: l10n.close,
              onPressed: _stopSearch,
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: TextField(
                controller: _searchTextController,
                focusNode: _searchFocusNode,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: l10n.classroomSearchHint,
                  border: InputBorder.none,
                  isDense: true,
                ),
                onChanged: (value) => _runSearch(value, delay: true),
                onSubmitted: (_) => _searchFocusNode.unfocus(),
              ),
            ),
            if ((_search ?? '').isNotEmpty)
              IconButton(
                tooltip: l10n.clear,
                onPressed: _clearSearchInput,
                icon: const Icon(Icons.close),
              ),
            TextButton(onPressed: _stopSearch, child: Text(l10n.cancel)),
          ],
        ),
      ),
    );
  }

  Widget _buildBuildingList(AppLocalizations l10n) {
    final buildings = _filteredBuildings;

    if (buildings.isEmpty) {
      return Center(
        child: Text(
          l10n.noData,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    return ListView.builder(
      padding: withSystemBottomInset(
        context,
        EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      itemCount: buildings.length,
      itemBuilder: (context, index) {
        final building = buildings[index];
        return StyledCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.apartment_outlined),
            title: Text(building.teachingBuildingName),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _queryBuilding(building),
          ),
        );
      },
    );
  }

  Widget _buildRoomView(AppLocalizations l10n) {
    if (_provider.queryState == ClassroomLoadState.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_provider.queryError != null) {
      return _buildErrorWidget(
        _provider.queryError!,
        () => _provider.queryAvailability(
          building: _selectedBuilding!,
          searchDate: _apiDate(_selectedDate),
          forceRefresh: true,
        ),
      );
    }

    final queryResult = _provider.queryResult;
    if (queryResult == null) return const SizedBox.shrink();

    final currentPeriod = _currentPeriod();
    final hasFilter = _filterPeriodStart != null;
    final rooms = _visibleRooms();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedBuilding!.teachingBuildingName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (queryResult.jxzc > 0 && _isToday)
                      Text(
                        l10n.classroomTeachingWeek(queryResult.jxzc),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                l10n.roomCount(rooms.length),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        // ── 紧凑筛选栏 ─────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.calendar_today, size: 16),
                  label: Text(_formatDate(_selectedDate)),
                  onPressed: _pickDate,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 6),
                if (!_isToday)
                  ActionChip(
                    label: Text(l10n.today),
                    onPressed: _goToToday,
                    visualDensity: VisualDensity.compact,
                  ),
                if (!_isToday) const SizedBox(width: 6),
                if (_isToday)
                  FilterChip(
                    avatar: const Icon(Icons.access_time, size: 16),
                    label: Text(l10n.currentlyFree),
                    selected:
                        _filterPeriodStart == currentPeriod &&
                        _filterPeriodEnd == currentPeriod,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: currentPeriod != null
                        ? (selected) {
                            setState(() {
                              if (selected) {
                                _filterPeriodStart = currentPeriod;
                                _filterPeriodEnd = currentPeriod;
                              } else {
                                _clearPeriodFilter();
                              }
                            });
                          }
                        : null,
                  ),
                if (_isToday) const SizedBox(width: 6),
                if (_isToday)
                  ActionChip(
                    avatar: const Icon(Icons.format_list_numbered, size: 16),
                    label: Text(_periodRangeLabel(l10n)),
                    onPressed: () => _showPeriodRangeDialog(l10n),
                    visualDensity: VisualDensity.compact,
                  ),
                if (hasFilter) ...[
                  const SizedBox(width: 6),
                  ActionChip(
                    label: Text(l10n.clear),
                    onPressed: _clearPeriodFilter,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: rooms.isEmpty
              ? Center(
                  child: Text(
                    hasFilter ? l10n.noFreeClassrooms : l10n.noData,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: withSystemBottomInset(
                    context,
                    EdgeInsets.fromLTRB(16, 0, 16, 16),
                  ),
                  itemCount: rooms.length,
                  itemBuilder: (context, index) {
                    final room = rooms[index];
                    return _buildRoomCard(room, l10n);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSearchResults(AppLocalizations l10n) {
    if ((_debounce?.isActive ?? false) ||
        _provider.searchState == ClassroomLoadState.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final searchError = _provider.searchError;
    if (searchError != null) {
      return _buildErrorWidget(
        searchError,
        () => _runSearch(_search, force: true),
      );
    }
    final groups = _provider.searchGroups;
    if (groups.isEmpty) {
      return Center(
        child: Text(
          l10n.noData,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }
    return ListView(
      padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
      children: [
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              '${group.building.teachingBuildingName}'
              '${group.state == ClassroomLoadState.loaded ? ' (${group.rooms.length})' : ''}',
            ),
          ),
          if (group.state == ClassroomLoadState.error)
            StyledCard(
              margin: const EdgeInsets.only(bottom: 6),
              onTap: () => _provider.retrySearchGroup(group.building),
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(l10n.classroomSearchGroupFailed),
                trailing: const Icon(Icons.refresh, size: 20),
              ),
            )
          else
            for (final room in group.rooms)
              _buildRoomCard(room, l10n, group.building, group.result!),
        ],
      ],
    );
  }

  Widget _buildRoomCard(
    ClassroomInfo room,
    AppLocalizations l10n, [
    ClassroomBuilding? building,
    ClassroomQueryResult? groupResult,
  ]) {
    final queryResult = groupResult ?? _provider.queryResult!;
    final statusMap = queryResult.periodStatusMap(room.classroomNumber);

    return StyledCard(
      margin: const EdgeInsets.only(bottom: 6),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ClassroomDetailPage(
              campus: _selectedCampus!,
              building: building ?? _selectedBuilding!,
              room: room,
              timeSlots: queryResult.slotsFor(room.classroomNumber),
              queryDate: queryResult.date,
              teachingWeek: queryResult.jxzc,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.classroomName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${room.placeNum} ${l10n.seats}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(12, (i) {
                  final period = i + 1;
                  final status =
                      statusMap[period] ?? ClassroomPeriodStatus.free;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Tooltip(
                      message: _periodTooltip(period, status, l10n),
                      child: Icon(
                        _getPeriodIcon(status),
                        color: _getPeriodColor(status),
                        size: 18,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorWidget(LoadErrorType error, VoidCallback onRetry) {
    if (error == LoadErrorType.notLoggedIn) {
      if (getIt<ScuAuthProvider>().isAutoLoggingIn) {
        return const AutoLoginLoadingWidget();
      }
      return const LoginRequiredWidget();
    }
    return RetryableErrorWidget(errorType: error, onRetry: onRetry);
  }

  String _periodTooltip(
    int period,
    ClassroomPeriodStatus status,
    AppLocalizations l10n,
  ) {
    final label = _getPeriodStatusText(status, l10n);
    return '$period - $label';
  }

  String _getPeriodStatusText(
    ClassroomPeriodStatus status,
    AppLocalizations l10n,
  ) {
    switch (status) {
      case ClassroomPeriodStatus.free:
        return l10n.free;
      case ClassroomPeriodStatus.inClass:
        return l10n.inClass;
      case ClassroomPeriodStatus.exam:
        return l10n.classroomPeriodExam;
      case ClassroomPeriodStatus.experiment:
        return l10n.classroomPeriodExperiment;
      case ClassroomPeriodStatus.borrowed:
        return l10n.borrowed;
    }
  }

  IconData _getPeriodIcon(ClassroomPeriodStatus status) {
    switch (status) {
      case ClassroomPeriodStatus.free:
        return Icons.check_circle_outline;
      case ClassroomPeriodStatus.inClass:
        return Icons.school;
      case ClassroomPeriodStatus.exam:
        return Icons.assignment;
      case ClassroomPeriodStatus.experiment:
        return Icons.science;
      case ClassroomPeriodStatus.borrowed:
        return Icons.lock_outline;
    }
  }

  Color _getPeriodColor(ClassroomPeriodStatus status) {
    switch (status) {
      case ClassroomPeriodStatus.free:
        return Colors.green;
      case ClassroomPeriodStatus.inClass:
        return Colors.red;
      case ClassroomPeriodStatus.exam:
        return Colors.orange;
      case ClassroomPeriodStatus.experiment:
        return Colors.purple;
      case ClassroomPeriodStatus.borrowed:
        return Colors.amber;
    }
  }

  void _clearPeriodFilter() {
    setState(() {
      _filterPeriodStart = null;
      _filterPeriodEnd = null;
    });
  }

  String _periodRangeLabel(AppLocalizations l10n) {
    if (_filterPeriodStart == null || _filterPeriodEnd == null) {
      return l10n.periodUnlimited;
    }
    if (_filterPeriodStart == _filterPeriodEnd) {
      return l10n.periodN(_filterPeriodStart!);
    }
    return '${l10n.periodN(_filterPeriodStart!)}-${l10n.periodN(_filterPeriodEnd!)}';
  }

  Future<void> _showPeriodRangeDialog(AppLocalizations l10n) async {
    int start = _filterPeriodStart ?? 1;
    int end = _filterPeriodEnd ?? 12;
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (context) {
        final dialogL10n = AppLocalizations.of(context)!;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(dialogL10n.period),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text('${dialogL10n.periodStart}: '),
                    DropdownButton<int>(
                      value: start,
                      focusColor: Colors.transparent,
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(dialogL10n.periodN(i + 1)),
                        ),
                      ),
                      onChanged: (v) {
                        setDialogState(() {
                          start = v!;
                          if (start > end) end = start;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('${dialogL10n.periodEnd}: '),
                    DropdownButton<int>(
                      value: end,
                      focusColor: Colors.transparent,
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(dialogL10n.periodN(i + 1)),
                        ),
                      ),
                      onChanged: (v) {
                        setDialogState(() {
                          end = v!;
                          if (end < start) start = end;
                        });
                      },
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(dialogL10n.cancel),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(context, {'start': start, 'end': end}),
                child: Text(dialogL10n.confirm),
              ),
            ],
          ),
        );
      },
    );
    if (result != null) {
      setState(() {
        _filterPeriodStart = result['start']!;
        _filterPeriodEnd = result['end']!;
      });
    }
  }
}

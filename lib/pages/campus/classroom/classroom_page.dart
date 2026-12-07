import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bugaoshan/injection/injector.dart';
import 'package:bugaoshan/l10n/app_localizations.dart';
import 'package:bugaoshan/models/course.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_detail_page.dart';
import 'package:bugaoshan/pages/campus/classroom/classroom_search_results.dart';
import 'package:bugaoshan/scu_backend/zhjw/models/classroom_model.dart';
import 'package:bugaoshan/services/classroom/classroom_search_models.dart';
import 'package:bugaoshan/utils/classroom_search_parser.dart';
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
  late final ScuAuthProvider _auth;
  Timer? _clockTimer;

  ClassroomCampus? _selectedCampus;
  ClassroomBuilding? _selectedBuilding;

  _ViewMode _viewMode = _ViewMode.campus;
  DateTime _selectedDate = DateTime.now();
  int? _filterPeriodStart; // 筛选起始节次 1-12, null=不过滤
  int? _filterPeriodEnd; // 筛选结束节次 1-12, null=不过滤

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchText = '';
  bool _searchExpanded = false;

  @override
  void initState() {
    super.initState();
    _provider = getIt<ClassroomProvider>();
    _auth = getIt<ScuAuthProvider>();
    _auth.addListener(_onAuthChanged);
    _startClockTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onAuthChanged();
    });
  }

  void _startClockTimer() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {});
      // 跨零点后页面常驻时也能触发当天预热；控制器对同一天幂等。
      if (_auth.isLoggedIn) _provider.ensureWarmupForToday();
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _clockTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!_auth.isLoggedIn) return;
    _provider.ensureIndex();
    // 每天首次进入（post-frame 与登录恢复都走这里）触发当天预热；控制器幂等。
    _provider.ensureWarmupForToday();
  }

  bool get _searchActive => _searchText.trim().isNotEmpty;

  void _startSearch() {
    setState(() => _searchExpanded = true);
    _searchFocusNode.requestFocus();
  }

  void _stopSearch() {
    _searchFocusNode.unfocus();
    _provider.clearSearch();
    setState(() {
      _searchExpanded = false;
      _searchText = '';
      _searchController.clear();
    });
  }

  bool get _searchIsTooShort =>
      _searchActive &&
      ClassroomSearchParser.normalize(_searchText).length <
          ClassroomSearchParser.minEffectiveLength;

  void _onSearchChanged(String value) {
    setState(() => _searchText = value);
    final campus = _selectedCampus;
    if (campus == null) return;
    if (value.trim().isEmpty) {
      _provider.clearSearch();
      return;
    }
    _provider.updateSearch(
      rawQuery: value,
      campusNumber: campus.campusNumber,
      searchDate: _apiDate(_selectedDate),
    );
  }

  void _submitSearch() {
    final campus = _selectedCampus;
    if (campus == null) return;
    final raw = _searchController.text;
    if (raw.trim().isEmpty) {
      _provider.clearSearch();
      return;
    }
    // 服务层自带 400ms 防抖；回车只是立刻重新提交同一个入口，保持简单。
    _provider.updateSearch(
      rawQuery: raw,
      campusNumber: campus.campusNumber,
      searchDate: _apiDate(_selectedDate),
    );
  }

  void _clearSearchInput() {
    _searchController.clear();
    setState(() => _searchText = '');
    _provider.clearSearch();
  }

  void _applyCandidate(String buildingName) {
    if (!_searchExpanded) _searchExpanded = true;
    _searchController.text = buildingName;
    _searchController.selection = TextSelection.collapsed(
      offset: buildingName.length,
    );
    _onSearchChanged(buildingName);
  }

  /// 日期变化后：有关键词则用新日期重搜，无关键词保持。
  void _resyncSearch() {
    final campus = _selectedCampus;
    if (campus == null) return;
    final raw = _searchController.text;
    if (raw.trim().isEmpty) return;
    _provider.updateSearch(
      rawQuery: raw,
      campusNumber: campus.campusNumber,
      searchDate: _apiDate(_selectedDate),
    );
  }

  void _openSearchRoom(ClassroomSearchGroup group, ClassroomInfo room) {
    final result = group.result;
    final campus = _selectedCampus;
    if (result == null || campus == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ClassroomDetailPage(
          campus: campus,
          building: group.building,
          room: room,
          timeSlots: result.slotsFor(room.classroomNumber),
          queryDate: result.date,
          teachingWeek: result.jxzc,
        ),
      ),
    );
  }

  Future<void> _queryBuilding(ClassroomBuilding building) async {
    setState(() {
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
      _resyncSearch();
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
    _resyncSearch();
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

  void _goBack() {
    if (_viewMode == _ViewMode.building && _searchExpanded) {
      _stopSearch();
      return;
    }
    final leavingBuilding = _viewMode == _ViewMode.building;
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
          _searchText = '';
          _searchController.clear();
          break;
        case _ViewMode.campus:
          break;
      }
    });
    if (leavingBuilding) _provider.clearSearch();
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
          listenable: Listenable.merge([_provider, _auth]),
          builder: (context, _) => _buildContent(l10n),
        ),
      ),
    );
  }

  Widget _buildContent(AppLocalizations l10n) {
    final auth = _auth;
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
        return _buildBuildingList(l10n);
      case _ViewMode.room:
        return _buildRoomView(l10n);
    }
  }

  Widget _buildCampusView(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildWarmupBanner(),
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
                    setState(() {
                      _selectedCampus = campus;
                      _viewMode = _ViewMode.building;
                      _searchText = '';
                      _searchController.clear();
                    });
                    _provider.clearSearch();
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBuildingList(AppLocalizations l10n) {
    final buildings = _filteredBuildings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildWarmupBanner(),
        if (_searchExpanded)
          _buildSearchField(l10n)
        else
          _buildBuildingHeaderRow(l10n),
        if (_searchActive)
          Expanded(child: _buildSearchBody())
        else if (buildings.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                l10n.noData,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else ...[
          if (_searchExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: _buildSelectBuildingLabel(l10n),
            ),
          Expanded(
            child: ListView.builder(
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
            ),
          ),
        ],
      ],
    );
  }

  /// 收起态：分区标题在左、圆形搜索角标在右，与 Campus 页保持同一形态。
  Widget _buildBuildingHeaderRow(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(child: _buildSelectBuildingLabel(l10n)),
          const SizedBox(width: 8),
          _buildSearchBadge(l10n),
        ],
      ),
    );
  }

  Widget _buildSelectBuildingLabel(AppLocalizations l10n) {
    return Text(
      l10n.selectBuilding,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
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

  /// 楼栋房间视图展示过期缓存时的轻提示（不遮挡列表）。
  Widget _buildRoomStaleHint(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Icon(
            Icons.cloud_outlined,
            size: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            l10n.classroomRoomStaleHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// 页面顶部的预热进度（轻量、不阻塞，未在预热时完全隐藏）。
  Widget _buildWarmupBanner() {
    return ValueListenableBuilder(
      valueListenable: _provider.warmupProgress,
      builder: (context, progress, _) =>
          ClassroomWarmupBanner(progress: progress),
    );
  }

  /// 展开态：与 Campus 页同款的 StyledCard 搜索卡（返回、输入、清空、取消）。
  Widget _buildSearchField(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: StyledCard(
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
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  style: Theme.of(context).textTheme.bodyLarge,
                  decoration: InputDecoration(
                    hintText: l10n.classroomSearchHint,
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: _onSearchChanged,
                  onSubmitted: (_) {
                    _submitSearch();
                    _searchFocusNode.unfocus();
                  },
                ),
              ),
              if (_searchText.isNotEmpty)
                IconButton(
                  tooltip: l10n.classroomSearchClear,
                  onPressed: _clearSearchInput,
                  icon: const Icon(Icons.close),
                ),
              TextButton(onPressed: _stopSearch, child: Text(l10n.cancel)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBody() {
    return ValueListenableBuilder(
      valueListenable: _provider.searchState,
      builder: (context, state, _) => ClassroomSearchResults(
        state: state,
        isTooShort: _searchIsTooShort,
        onRetryGroup: _provider.retrySearchGroup,
        onRefresh: _provider.refreshSearch,
        onRoomTap: _openSearchRoom,
        onCandidateTap: _applyCandidate,
      ),
    );
  }

  Widget _buildRoomView(AppLocalizations l10n) {
    if (_provider.queryState == ClassroomLoadState.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_provider.queryError != null && _provider.queryResult == null) {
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
        if (_provider.queryIsStale) _buildRoomStaleHint(l10n),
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

  Widget _buildRoomCard(ClassroomInfo room, AppLocalizations l10n) {
    final queryResult = _provider.queryResult!;
    final statusMap = queryResult.periodStatusMap(room.classroomNumber);

    return StyledCard(
      margin: const EdgeInsets.only(bottom: 6),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ClassroomDetailPage(
              campus: _selectedCampus!,
              building: _selectedBuilding!,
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
      if (_auth.isAutoLoggingIn) {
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

  // 节次图标/颜色/文案与搜索结果共用同一套（见 classroom_search_results.dart）。
  String _getPeriodStatusText(
    ClassroomPeriodStatus status,
    AppLocalizations l10n,
  ) => classroomPeriodStatusText(status, l10n);

  IconData _getPeriodIcon(ClassroomPeriodStatus status) =>
      classroomPeriodIcon(status);

  Color _getPeriodColor(ClassroomPeriodStatus status) =>
      classroomPeriodColor(status);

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

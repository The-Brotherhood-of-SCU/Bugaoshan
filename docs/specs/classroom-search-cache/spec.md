# 教室全量缓存与课表驱动预热（issue #458）

Status: approved (2026-12-07) · 真实目录已核对

关联：issue [#458](https://github.com/The-Brotherhood-of-SCU/Bugaoshan/issues/458)、
`lib/pages/campus/classroom/classroom_page.dart`、
`lib/providers/classroom_provider.dart`、
`lib/scu_backend/zhjw/zhjw_api_service.dart`、
`lib/utils/calendar_location_mapper.dart`。

> 说明：issue 原文把「持久化缓存 + 全量预热」列为不做；本规格按后续确认的范围
> **升级为完整方案**（SQLite 缓存 + 课表驱动预热 + 搜索），issue 中「不做跨校区、
> 不改 jasInfo、不做预约」等边界继续有效。交付仍拆成可独立合并的多步，禁止一次性
> 重写 `ClassroomProvider` 或页面。

## 1. 目标与边界

### 1.1 目标

在现有「校区 → 楼栋 → 房间」三级查询上加一层搜索与后台预热：

1. 关键词归一化（全角/半角、大小写、空格、连接符、无意义标点）；
2. 楼栋别名（`一教A` / `第一教学楼A` / `启明楼A`）按最长别名优先解析，并映射到
   **当前 `classroomUseStatus/index` 返回的** `ClassroomBuilding`（`teachingBuildingNumber`）；
3. 教室结果按 `(校区, 楼栋, 日期)` 持久化到 SQLite，读取时复用 `ClassroomQueryResult.fromJson`；
4. 内存 LRU + SQLite 两级缓存，`stale-while-revalidate`；
5. **每天首次进入教室查询页**时，在后台按课表分布预热当天教学楼（课表楼栋 → 课表校区 → 剩余楼栋）；
6. 限流、single-flight、代际取消、单栋退避重试、搜索抢占预热；
7. 带楼栋精确搜索（一次请求）与纯房号跨楼栋搜索（按楼栋分组、部分失败可单独重试）；
8. 进度、空结果、部分失败、网络错误、缓存过期提示等完整页面状态。

### 1.2 明确不做（Not Doing）

- 不做跨校区搜索：用户必须先选校区，搜索只在该校区楼栋内进行。
- 不修改 `jasInfo` 的请求参数与语义，不改 `ClassroomDetailPage` 的外部行为。
- 不在启动关键路径（首帧前）`await` 索引加载或预热；**不做登录时预热**，只在用户每天首次进入教室页后触发。
- 不永久缓存所有日期：只保留最近日期窗口，过期清理。
- 不把全部楼栋结果长期放 Dart 内存（内存上限 48 条，LRU）。
- 不引入模糊搜索/拼音/编辑距离第三方库。
- 不做教室预约、占座、提交类操作。
- 不做跨账号缓存共享（见 6.3）。
- 不新增任何第三方依赖（见第 3 节结论）。

### 1.3 验收标准

与任务书 AC-1..AC-12 一一对应，映射到模块与测试见第 9 节。

## 2. 现状核对（2026-12-07，`preview` 分支；真实目录已核对）

必须先读、且本规格全部接口都以此为前提：

| 现状 | 位置 | 对本方案的影响 |
| --- | --- | --- |
| `jasInfo` 一次返回整栋楼当天全部教室 + 节次占用，详情页不再请求 | `zhjw_api_service.dart:336`、`classroom_detail_page.dart` | 单栋楼搜索是纯本地过滤，零额外请求 |
| `ClassroomProvider` 已有 `(campusNumber, teachingBuildingNumber, searchDate)` 内存缓存，上限 30 条 | `classroom_provider.dart:20-27` | 升级为两级缓存；保留 `_currentQuery` 语义 |
| `queryAvailability()` 会覆盖 `_currentQuery` | `classroom_provider.dart:88-156` | 搜索必须走独立入口，禁止复用该方法写结果 |
| `ClassroomDetailPage` 入参：campus / building / room / timeSlots / queryDate / teachingWeek | `classroom_detail_page.dart:8-24` | 搜索结果点按直接 push 该页，不复制节次逻辑 |
| `CalendarLocationMapper` 覆盖 3 校区 57 栋楼的 `matchPatterns`，但只返回拼好的标题串，表和 `_BuildingGeoReference` 都是私有 | `calendar_location_mapper.dart:108-403`、`405-500` | 复用别名资产，但需新增「结构化只读入口」；**不能把 OSM 楼名当教务楼栋 ID** |
| `DatabaseService` 单连接、schema v3、`onOpen` 只在 `version < _schemaVersion` 时补表补列 | `database_service.dart:18-107` | 新增表必须 bump 到 v4 并纳入同一个修复事务 |
| `ZhjwApiService` 统一 `_request()` 重试模板；`fetchClassroomAvailability` 直接返回模型 | `zhjw_api_service.dart:33-40, 336-377` | 新增返回原始 JSON 的方法，既有方法改为其薄包装 |
| `CourseProvider.courses`（`ValueNotifier<List<Course>>`）+ `courseChanged` Hook；`ScheduleConfig.getCurrentWeek()`；`ScheduleConfig.campusKeywordOfCourse` | `course_provider.dart`、`schedule_config.dart:288-334` | 预热优先级与校区/楼栋归属的现成口径 |
| 登出统一在 `injector.dart` 的 `ScuAuth` listener 中调用各 Provider `clear()` | `injector.dart:550-611` | 缓存清理、调度取消挂到这里，不新增登出链路 |
| `ScuAuth.principal` 即学号；`ScuAuth` 在 DI 中早于 `ZhjwApiService` | `scu_auth.dart:117`、`injector.dart:151-226` | 账号隔离的 owner key 来源；DI 顺序约束 |
| 仓库已依赖 `async`、`crypto`、`sqflite`、`intl` | `pubspec.yaml`、`pubspec.lock` | 不新增依赖 |
| l10n：ARB 源 + 已提交生成物；已有 `classroomQuery` / `classroomTeachingWeek` / `roomCount` / `noFreeClassrooms` 等 key | `lib/l10n/app_en.arb`、`app_zh.arb` | 新文案必须同时改 en/zh 并 `flutter gen-l10n` |
| 单文件拆分约定：`classroom_page.dart` **有意不拆**（单一内聚 State） | `AGENTS.md` | 页面状态机留在原文件；只新增无状态展示 widget |
| 分层守卫：`lib/utils` 不得 import `scu_backend`；`scu_backend` 不得 import `pages/providers/widgets` | `.github/scripts/check_layering.py` | 纯解析器放 `lib/utils`；依赖教室模型的部分放 `lib/services/classroom` |

### 2.1 楼栋名称口径（已用真实数据核对）

2026-12-07 用 SCU-CLI v0.6.0 的 `scu zhjw classroom index` 实际拉取了当前教务目录：

- 3 个校区、共 **113** 栋楼：望江 50、华西 22、江安 41；
- 已保存为 `test/data/classroom_index_sample.json`（只含 `campusName/campusNumber`、
  `teachingBuildingNumber/teachingBuildingName`，无个人信息；`test/fixtures/` 被
  `.gitignore` 排除，故公共 fixture 放 `test/data/`）；
- 真实楼名与 OSM 别名**并不完全一致**，因此映射必须由运行时目录驱动，不能硬编码 ID。

已确认可命中的口径（fixture 实测）：

| 输入 | 校区 | 命中楼栋（真实 ID） |
| --- | --- | --- |
| `一教A101` / `第一教学楼A101` / `启明楼A101` | 江安 | 一教A座（301） |
| `综C407` / `综合楼C407` / `易明楼C407` | 江安 | 综合楼C座（306） |
| `二基楼B203` | 江安 | 二基楼B座（334） |
| `灾后C101` / `灾后重建与管理学院C101` | 江安 | 灾后重建与管理学院C区（350） |
| `基A101` / `基教楼A101` / `启秀楼A101` | 望江 | 基教楼A座（104） |
| `八教101` / `第九教学楼101` | 华西 | 八教（208）/ 九教（209） |
| `一教101` | 江安 | 命中多栋：一教A/B/C/D 座（301-304），**全部作为目标并分组显示** |

解析算法（DP-1 必须按此实现，顺序不可颠倒）：

1. **校区作用域**：只在该校区目录内匹配，绝不跨校区猜。
2. **最长别名**：在 `CalendarLocationMapper` 别名表（按校区过滤）中找归一化后最长的命中 pattern。
3. **用整条别名条目映射真实楼栋**：命中 `启明楼A` 后不能只拿 `canonicalName` 去比；
   必须用该条目的**全部** `matchPatterns`（如 `一教A`、`第一教学楼A`）与 `canonicalName`
   一起，对 `teachingBuildingName` 做「归一化相等 → 核心归一化相等 → 包含」逐级匹配。
4. **核心归一化**：去掉 `校区` 以及 `础/学/楼/座/栋/区/院`，解决
   `基础教学楼A座` ↔ `基教楼A座`、`江安校区体育馆` ↔ `江安体育馆`。
5. **直接楼名兜底**：无别名命中时，用楼名变体（原名、去尾 `座/栋/区`、去尾 `楼座`、
   核心归一化）在输入中做最长包含；`基教楼A101` 走这条命中 104。
6. **座号消歧**：候选多于一个、且输入剩余部分以 `A/B/C…` 开头时，用楼名尾部座号过滤
   （`灾后C101` → C 区）。
7. **多栋命中**：返回全部命中楼栋（`ambiguous`），搜索服务把它们**全部**作为目标、
   逐个查缓存/请求并按楼栋分组展示；这是正常结果，不显示「暂不支持」。
8. **零命中**：返回 `none` + 候选，不发任何请求；UI 显示「暂不支持该楼栋名称」+ 候选。

当前真实目录中不存在或无法对上的别名（属于「无命中」而非 bug）：

- 江安：`二教`、`综合楼A座`、`法学院`、`制造工程实验楼`、`水利水电实验基地`；
- 望江：`第二理科楼`、`水电大楼`、`机电科技楼`；
- 华西：`七教`、`华西一教`、`怀德堂`、`法医楼`、`逸夫基础医学楼`、`体育馆`。

这些地点即使出现在课表里，也只跳过预热、不阻塞其他楼栋；后续若教务处补上楼栋或需要
兜底，只补别名数据，不改算法。

## 3. 开源选型结论

调研方式：阅读本地 `pubspec.yaml` / `pubspec.lock`、本地现有实现；通过 `pub.dev` API
与包主页核对候选包的版本、发布时间与许可证（2026-12-07）。

| 能力 | 候选 | 版本 / 许可 / 最近发布 | 结论 |
| --- | --- | --- | --- |
| 全角→半角、大小写、去空格/标点 | 手写；`diacritic` 0.1.6（BSD-3-Clause，2024-09） | 只处理拉丁重音，不解决全角与 CJK | **手写 ≤30 行**，零依赖 |
| 楼栋别名 / 关键词匹配 | 手写（复用 `CalendarLocationMapper` 数据） | `fuzzy` 0.5.2（MIT，2026-09）是 Fuse.js 子集，评分不确定，且需求是最长别名精确优先 | **手写**；不引入 `fuzzy`，避免打分不可测、与 AC 冲突 |
| 并发上限 | `async` 2.13.1 的 `Pool`（BSD-3-Clause，仓库已有依赖） | 只有 FIFO，无优先级、无抢占、无按 key 合并 | **评估后不采用**；自写 ~120 行严格优先级调度器（仅此一处自写复杂逻辑） |
| 单次请求合并 / 取消 | `async` 的 `CancelableOperation` | HTTP 已发出无法真正取消；需求要的是「忽略过期结果」，不是中断 socket | **不引入**；用 generation + future 共享实现 |
| 持久化 | 既有 `sqflite` / `sqflite_common_ffi` + `DatabaseService` | 仓库已用，桌面/移动均覆盖 | **复用**；不引入 `drift`/`sqlite3` 新栈 |
| 防抖 | 手写 `Timer` | 仓库已有相同模式（`widget_update_service.dart`、`reminder_service.dart`） | **手写** |
| 账号 owner hash | 既有 `crypto`（`pubspec.yaml`） | 已依赖 | **复用** `sha256` |

**最终结论：零新增第三方依赖。** 唯一自写复杂逻辑是优先级调度器；它被包在
`ClassroomFetchScheduler` 的窄接口后，搜索/预热/Provider 只依赖接口，不依赖队列实现。

## 4. 模块依赖表与共享文件清单

### 4.1 功能需求（FR）

- `FR-1` 关键词归一化、楼栋别名解析、教务楼栋映射与失败候选。
- `FR-2` 教室结果本地持久化缓存（两级读取、TTL、清理、账号/日期隔离）。
- `FR-3` 后台抓取调度（并发 ≤3、搜索抢占、single-flight、代际取消、单栋退避重试）。
- `FR-4` 每天首次进入教室页触发的当天预热（课表楼栋 → 课表校区 → 剩余楼栋、去重、进度、失败隔离、登出取消）。
- `FR-5` 搜索编排（400ms 防抖、最少 2 字符、精确楼栋/纯房号、分组、部分失败）。
- `FR-6` 统一状态与依赖装配（Provider 对外状态、既有 API 保持、DI 顺序、退出清理）。
- `FR-7` 页面交互与本地化（搜索框、分组结果、空/部分失败/进度、复用详情页）。

### 4.2 交付模块（DP）与独占文件

| DP | 模块 | 独占/主要文件 | 说明 |
| --- | --- | --- | --- |
| DP-1 | 解析与映射 | `lib/utils/classroom_search_parser.dart`（新）<br>`lib/services/classroom/classroom_building_resolver.dart`（新）<br>`lib/utils/calendar_location_mapper.dart`（改，只加只读入口）<br>`test/classroom_search_parser_test.dart`（新）<br>`test/classroom_building_resolver_test.dart`（新）<br>`test/data/classroom_index_sample.json`（新，真实采样）<br>`test/calendar_location_mapper_test.dart`（只加用例） | 纯函数；解析器不 import `scu_backend`（分层守卫），resolver 可以 |
| DP-2 | 数据访问 | `lib/services/classroom/classroom_catalog_service.dart`（新）<br>`lib/services/classroom/classroom_cache_repository.dart`（新）<br>`lib/services/database_service.dart`（改 schema v4）<br>`lib/scu_backend/zhjw/zhjw_api_service.dart`（加 raw JSON 方法）<br>`test/classroom_catalog_service_test.dart`、`test/classroom_cache_repository_test.dart`（新）<br>`test/database_migration_test.dart`（改版本断言） | 索引目录 + 两级缓存；DB 唯一写入者 |
| DP-3 | 抓取调度 | `lib/services/classroom/classroom_fetch_scheduler.dart`（新）<br>`test/classroom_fetch_scheduler_test.dart`（新） | 优先级队列、并发、single-flight、generation、重试 |
| DP-4 | 预热编排 | `lib/services/classroom/classroom_warmup_planner.dart`（新）<br>`lib/services/classroom/classroom_warmup_controller.dart`（新）<br>`test/classroom_warmup_planner_test.dart`、`test/classroom_warmup_controller_test.dart`（新） | 三阶段计划 + 页面触发/进度 |
| DP-5 | 搜索编排 | `lib/services/classroom/classroom_search_models.dart`（新）<br>`lib/services/classroom/classroom_search_service.dart`（新）<br>`test/classroom_search_service_test.dart`（新） | 防抖、分组、部分失败、缓存命中 |
| DP-6 | 统一状态与 DI | `lib/providers/classroom_provider.dart`（改）<br>`lib/injection/injector.dart`（改）<br>`test/classroom_provider_test.dart`（新） | 保持既有 API；聚合服务；登出清理 |
| DP-7 | 页面与本地化 | `lib/pages/campus/classroom/classroom_page.dart`（改）<br>`lib/pages/campus/classroom/classroom_search_results.dart`（新，无状态展示）<br>`lib/l10n/app_en.arb`、`app_zh.arb` + 生成物（改）<br>`test/classroom_search_page_test.dart`（新） | 状态机留在原页面文件；只新增展示 widget；首次显示时触发预热 |

### 4.3 FR × DP 依赖表

`X` = 改动该 DP 会影响该 FR；`0` = 不影响。右上角必须全为 `0`（无反向/循环依赖）。

| FR \ DP | 1 解析映射 | 2 数据访问 | 3 调度 | 4 预热 | 5 搜索 | 6 Provider | 7 UI |
| --- | --- | --- | --- | --- | --- | --- | --- |
| FR-1 解析映射 | X | 0 | 0 | 0 | 0 | 0 | 0 |
| FR-2 缓存 | 0 | X | 0 | 0 | 0 | 0 | 0 |
| FR-3 调度 | 0 | X | X | 0 | 0 | 0 | 0 |
| FR-4 预热 | X | X | X | X | 0 | 0 | 0 |
| FR-5 搜索 | X | X | X | 0 | X | 0 | 0 |
| FR-6 统一状态 | 0 | X | X | X | X | X | 0 |
| FR-7 页面 | 0 | 0 | 0 | 0 | X | X | X |

**推荐开发顺序（可直接并行）**：

1. Phase A：DP-1 与 DP-2 并行（文件零交集）。
2. Phase B：DP-3（依赖 DP-2 的缓存接口）。
3. Phase C：DP-4 与 DP-5 并行（两者都只依赖 1–3；预热不依赖搜索）。
4. Phase D：DP-6（装配 + Provider 兼容层）。
5. Phase E：DP-7（页面 + l10n + widget test）。

> 每个 DP 完成时都必须让 `flutter analyze`、本 DP 的测试、`check_layering.py` 通过；
> DP-2 之后 `flutter test test/database_migration_test.dart` 必须绿。

### 4.4 不能并行修改的共享文件

| 文件 | 唯一修改者 | 原因/约束 |
| --- | --- | --- |
| `lib/utils/calendar_location_mapper.dart` | DP-1 | 只允许新增结构化只读入口；`resolve()` 行为与既有测试不得改变 |
| `lib/services/database_service.dart` | DP-2 | 唯一 DB 连接/schema 所有者；只加表、加方法，不改既有方法语义 |
| `lib/scu_backend/zhjw/zhjw_api_service.dart` | DP-2 | 只加 raw JSON 方法，既有 `fetchClassroomAvailability` 变薄包装，参数不变 |
| `lib/injection/injector.dart` | DP-6 | 注册顺序是契约；其他 DP 只定义构造函数，不碰 DI |
| `lib/providers/classroom_provider.dart` | DP-6 | 页面只认 Provider；DP-1..5 不修改 |
| `lib/pages/campus/classroom/classroom_page.dart` | DP-7 | 只有页面可改；DP-6 不改 UI |
| `lib/l10n/app_en.arb` / `app_zh.arb` / 生成物 | DP-7 | 文案与生成必须同一提交；`app_zh_Hans_CN.arb` 不加条目 |
| `lib/utils/load_error_type.dart` / `lib/widgets/common/retryable_error_widget.dart` | DP-5 | `LoadErrorType` 迁为纯枚举、widget 用 `export` 保持既有 import 兼容 |
| `test/database_migration_test.dart` | DP-2 | 版本断言随 schema 升级同步改，其他 DP 不动 |
| `CHANGELOG.md` | 交付收尾（ff-update） | 本规格不写 changelog |

## 5. 总体架构与数据流

```
输入关键词 ──► ClassroomSearchParser（纯函数，utils）
                    │
                    ▼
        ClassroomBuildingResolver ──► 只读别名资产（CalendarLocationMapper）
                    │
                    ▼
         ClassroomSearchService ──► ClassroomCacheRepository（内存 LRU + SQLite）
                    │                            ▲
                    │ 缺失/过期                  │ 写入
                    ▼                            │
         ClassroomFetchScheduler（优先级/并发/重试/代际）
                    │
                    ▼
             ZhjwApiService.jasInfo（未改动参数）

课表课程 ──► ClassroomWarmupPlanner（纯函数）──► ClassroomWarmupController
                                                      │
                                                      ▼
                                             ClassroomFetchScheduler
```

单向依赖：`utils（无 backend）` ← `services/classroom`（可依赖 backend 模型/服务）←
`providers` ← `pages`。`services` 不 import `pages/providers/widgets`（新增代码必须
满足 `check_layering.py` 的精神）。

### 5.1 每天首次进入教室页的预热数据流

1. 页面首次显示（`initState` post-frame）且已登录时，调用
   `provider.ensureWarmupForToday()`；登录状态恢复时若页面仍在，同样补调一次。
2. 该入口是**幂等**的：同一进程内同一天只真正开始一次；已在运行/已完成则直接返回。
   应用当天重启后再次进入会重新规划，但新鲜缓存会跳过，实际只补过期/缺失楼栋。
3. 条件满足（已登录 && 目录已加载 && 课表已加载）后生成三阶段计划：
   - **阶段 1**：当天有课课程涉及的楼栋（按当天课程数降序，同楼去重）；
   - **阶段 2**：阶段 1 楼栋所属校区的**其余全部楼栋**（按校区课程数降序）；
   - **阶段 3**：剩余校区/剩余楼栋（目录顺序）。
4. 跳过新鲜缓存；过期缓存按阶段落到 `staleRefresh` 最低优先级刷新。
5. 每栋完成即写 SQLite + 更新内存 LRU，并用节流后的 `ValueNotifier` 广播进度；
   不触发页面整体刷新、不进入全局错误态。
6. 课表变化 / 日期跨天：取消未执行的旧计划并重建；登出：取消全部、清缓存。
7. 预热全程不 `await` 在页面 build/首帧路径上；进度条可收起，不影响搜索与点按。

### 5.2 搜索数据流

1. 页面选定校区；输入变化 → `provider.updateSearch(raw, campus, date)`。
2. 搜索服务 400ms 防抖；有效字符 <2 → `tooShort`，不发请求。
3. 解析 + 解析楼栋：
   - 命中唯一楼栋 → 目标集合 = 该楼栋（一个缓存键，最多一次请求）；
   - 命中多栋（如 `一教101` → A/B/C/D 座）→ 目标集合 = **全部命中楼栋**，仍只查这些楼，
     不扩到全校区的无关楼栋；结果按楼栋分组；
   - 纯房号 → 目标集合 = 当前校区全部楼栋缓存；
   - 零命中 → `unsupportedBuilding` + 候选；不发请求。
4. `readMany` 批量读缓存：新鲜 → 直接分组；过期 → 先展示 + 低优先级刷新；
   缺失 → 分组 `loading` + `search` 优先级入队。
5. 本地过滤：归一化 `classroomName` / `classroomNumber` 包含 `roomQuery`；按楼栋分组，
   组内按教室名排序。
6. 调度事件到达：重算该组；失败只标记该组；全部结束时收敛为
   `ready` / `empty` / `partialFailure` / `failure`。
7. 分组卡片点按房间 → 直接 push 现有 `ClassroomDetailPage`，不改变 `_currentQuery`。

## 6. 缓存、调度、预热、搜索策略

### 6.1 缓存键与表结构

键：`(campusNumber, buildingNumber, searchDate, ownerKey)`。
日期字符串统一 `yyyy-MM-dd`（复用页面现有 `_apiDate` 逻辑，抽成
`ClassroomCacheKey.formatDate(DateTime)`，禁止各层各写一份）。

SQLite（`DatabaseService._schemaVersion` 3 → 4）：

```sql
CREATE TABLE IF NOT EXISTS classroom_cache (
  campus_number   TEXT NOT NULL,
  building_number TEXT NOT NULL,
  search_date     TEXT NOT NULL,
  owner_key       TEXT NOT NULL DEFAULT '',
  payload_json    TEXT NOT NULL,   -- jasInfo 原始 JSON，读取后 ClassroomQueryResult.fromJson
  fetched_at      INTEGER NOT NULL,
  expires_at      INTEGER NOT NULL,
  last_accessed_at INTEGER NOT NULL,
  PRIMARY KEY (campus_number, building_number, search_date, owner_key)
);
CREATE INDEX IF NOT EXISTS idx_classroom_cache_date
  ON classroom_cache(search_date);
CREATE INDEX IF NOT EXISTS idx_classroom_cache_access
  ON classroom_cache(last_accessed_at);
```

迁移：bump `_schemaVersion = 4`；`openDatabaseAtPath` 的 `onOpen` 修复事务内调用
`_createClassroomCacheTable(txn)`；现有 v3 库升级、v4 库跳过、更高版本只告警。
`test/database_migration_test.dart` 中所有「当前版本 = 3/4」的断言同步更新。

### 6.2 TTL 与 stale-while-revalidate

| 日期 | 新鲜期 | 可展示的过期上限 | 行为 |
| --- | --- | --- | --- |
| 当天 | 5 分钟 | 2 小时 | 新鲜：直接返回；过期：先返回旧数据 + 后台刷新；超过上限：视为缺失 |
| 非当天 | 6 小时 | 24 小时 | 同上；仅按需加载，不预热 |

- 数据状态不单独落库：fresh / stale / expired 由 `expires_at` 与当前时间推导；
  `state` 只作为内存调试统计（hit/miss/stale/write/evict），不参与持久化。
- 缓存统计：仓库维护内存计数器（命中数、网络写入数、过期命中数、淘汰数），
  供 debug 日志与第 10 节性能验证使用；不在 SQLite 里维护计数行。
- 用户手动刷新 / 强制刷新：跳过新鲜判断，直接请求，成功后覆盖；失败保留旧数据。
  - 写入时校验 `payload_json` 可被 `ClassroomQueryResult.fromJson` 解析，且
  `result.date` 为空或等于 `search_date`；不合法则不写缓存、记 `AppLog.w`，抛
  `FormatException` 交给调度器按**非瞬态**失败处理（不重试）。
- 内存：`LinkedHashMap` LRU，容量 48；命中后移到队尾；整表读取时顺带 hydrate。
- 清理：
  - `search_date < 今天 - 1 天` 删除（保留昨天用于跨零点查看）；
  - 总行数 > 600 时按 `last_accessed_at` 升序删到 600；
  - 每次写入计数达到 20 的倍数、以及仓库 `init()` 时后台执行一次；
  - 不阻塞 UI，失败只记日志。

### 6.3 账号隔离

- `owner_key = sha256('classroom:$principal').substring(0,16)`；`principal` 来自
  `ScuAuth.principal`，由 DI 注入回调（缓存仓库本身不 import 认证层）。
- 所有读写都带当前 `owner_key`；未登录（空串）不会命中任何真实账号的行。
- 登出（`ScuAuth.state == unknown`）时由 Provider 统一 `clear()`：内存清空 +
  `DELETE FROM classroom_cache` + 调度 `bumpGeneration()` + 预热取消。
- 因此换账号（含未正常登出、直接覆盖凭据的边界）不会串用缓存。

### 6.4 抓取调度（FR-3）

```dart
enum ClassroomFetchPriority {
  search,          // 用户当前搜索，最高
  currentBuilding, // 用户点进某栋楼
  warmupHigh,      // 阶段 1：当天有课的楼栋
  warmupNormal,    // 阶段 2：有课校区的其余楼栋
  warmupLow,       // 阶段 3：剩余楼栋
  staleRefresh,    // 过期刷新，最低
}
```

- 并发上限默认 **3**；任意两次请求发出间隔 ≥ **150ms**。
- 队列按 `(priority, enqueueSeq)` 排序；同 key 已在队列中时**升级优先级**而不是重复入队。
- single-flight：同 key 在飞行中直接共享同一个 `Future`；`forceRefresh` 也不重复发。
- 全局 `generation`：`request` 时快照；完成时若已 `bumpGeneration()`，不写缓存、不发完成事件。
- 退避：瞬态错误最多 **3 次尝试**（初始 + 2 次重试），延迟 `800ms / 1600ms` + ±20% 抖动；
  `UnauthenticatedException`、undergradOnly、明确非瞬态的 `ServiceException` 不重试。
- 预热熔断：连续 3 次瞬态失败 → 暂停预热派发 60s（搜索仍可尝试），进度状态 `paused`。
- 取消：`cancelQueued(where)` 只清队列；在飞请求靠 generation 丢弃结果，不强杀 socket。
- 事件：`Stream<ClassroomFetchEvent>`（started/completed/failed），搜索与预热各自过滤 key。
- 禁止 `Future.wait` 全量并发；禁止在 provider 内直接起网络请求。

### 6.5 预热计划与生命周期（FR-4）

```dart
enum ClassroomWarmupPhase { courseBuildings, courseCampuses, remaining }

class ClassroomWarmupTarget {
  final ClassroomBuilding building;
  final ClassroomWarmupPhase phase;
  final int courseCount;       // 当天、当前周、同楼去重课程数（阶段 1/2 排序用）
  final int campusCourseCount; // 该楼所属校区的当天课程数（阶段 2 排序用）
}
class ClassroomWarmupPlan {
  final String searchDate; // yyyy-MM-dd
  final DateTime generatedAt;
  final int currentWeek;
  final List<ClassroomWarmupTarget> targets; // 阶段→课程数→目录顺序，已稳定排序
}
```

触发与生命周期：

- **唯一触发点**：`ClassroomPage` 每次首次显示（post-frame）且已登录时调用
  `provider.ensureWarmupForToday()`；不在登录、DI 启动或首页首帧触发。
- **每天首次进入触发**：控制器记录 `_lastStartedDate`（本地日期）+ 当前状态；同一天
  重复调用直接返回。跨零点后日期不同可再次触发；应用重启属于新进程，会重新规划，
  但新鲜缓存全部跳过，只补过期/缺失楼栋（因此不是严格「每天只发一轮请求」）。
- **不持久化「今天已预热」标记**：避免为了省几次请求引入 SharedPreferences 迁移；
  缓存新鲜度本身就是去重依据。
- **登出/切账号**：`cancel()` 并清除 `_lastStartedDate`（重新登录后同一天仍可再次触发）；
  进度清空；缓存清理由 Provider 统一执行。
- **页面退出**：不强制取消；阶段 3 任务在应用退到后台（由 DI 转发 `resumed`）或页面关闭时
  可暂停/降级，避免无意义耗电（可选项，不阻塞验收）。

计划规则：

- 只预热**当天**；其他日期按需加载，不预热。
- 课程筛选：`dayOfWeek == date.weekday` 且 `course.isActiveInWeek(currentWeek)`；
  `currentWeek` 取 `ScheduleConfig.getCurrentWeek()`，非法/假期时视为「当天无课」。
- 校区归属：`ScheduleConfig.campusKeywordOfCourse(course)`，再在目录中找
  `campusName.contains(keyword)`；找不到则跳过（不猜）。
- 楼栋归属：`ClassroomBuildingResolver.resolveCourseLocation(...)`；真实课表的
  `teachingBuildingName`（如 `一教A座`、`综合楼C座`）走直接楼名匹配，解析失败只累计
  `unresolved`，记一次汇总日志。
- 阶段 1 去重：同一栋楼多门课只产生一个任务，`courseCount` 决定顺序；阶段 1 的楼栋在
  阶段 2 中不再重复。
- 阶段 2：取阶段 1 命中楼栋所属校区，加入该校区其余楼栋；校区按当天课程数降序。
- 跳过名称含「虚拟」的楼栋（在线考试虚拟考场/虚拟教学楼），不浪费请求；
- 阶段 3：目录中其余全部楼栋；优先级排在阶段 1/2 之后，由队列按优先级派发
  （不强制等待阶段 1/2 全部完成），并受熔断/网络状态约束。
- 进度：`idle / planning / running / paused / done / cancelled` +
  `total / completed / failed / unresolved / phase`；通知节流 ≥200ms。
- 派发优先级映射：阶段 1 → `warmupHigh`，阶段 2 → `warmupNormal`，阶段 3 → `warmupLow`。
- 失败隔离：单栋失败只累加 `failed`，绝不把 `ClassroomProvider.indexState` 或页面置为错误。
- 日期变化：计划日期与当前日期不同则取消旧计划重来；跨零点由每分钟运行期定时检查触发。
- 页面切换日期不取消当天预热；若未来把预热扩展到其他日期，必须按计划日期取消旧日期任务。

### 6.6 搜索（FR-5）

状态机：

```dart
enum ClassroomSearchStatus {
  idle,                // 无关键词
  tooShort,            // <2 个有效字符
  unsupportedBuilding, // 楼栋零命中（多栋命中是正常结果，走 loading/ready）
  loading,             // 至少一组在加载
  ready,               // 有结果且无错误
  empty,               // 目标楼栋全部命中 0 间
  partialFailure,      // 有结果 + 有失败组
  failure,             // 全部目标失败
}
enum ClassroomSearchGroupStatus { loading, ready, stale, error }
```

- 防抖 400ms；`TextInputAction.search` 立即触发（取消防抖）。
- 有效字符 = 归一化后 ASCII 字母/数字 + CJK 字符数；标点/空白不计。
- 目标楼栋顺序：唯一楼栋 → 单组；多栋命中 → 全部命中楼栋（目录顺序）；纯房号 → 当前校区目录顺序。
- 多栋命中不是错误：所有命中楼栋都进入目标集合并分组展示；只有零命中才是 `unsupportedBuilding`。
- 房间匹配：`normalizeRoom(classroomName)` 或 `normalizeRoom(classroomNumber)` 包含
  `roomQuery`；`roomQuery` 为空（只输入楼栋）时返回该栋全部房间。
- 组排序：`ready/stale` 在前，`rooms.length desc`，再按楼名；`loading/error` 组置后。
- 缓存命中时**零网络请求**（AC-4）；同一关键词重复搜索不发请求（AC-7）。
- 缺失组入队 `search` 优先级；已在预热队列中的同 key 自动升级优先级（AC-5）。
- 部分失败：成功组照常展示，失败组显示错误 + 单独重试（AC-6）。
- 重试：`retryGroup(buildingNumber)` 对该 key 以 `search` 优先级 + `forceRefresh` 重发。
- `refresh()`：对当前展示组强制刷新，保留旧数据直到新数据到达（`isRefreshing`）。
- 关键词/校区/日期变化：`_generation++`；旧防抖 Timer 与旧事件回调全部失效（AC-8）。
- 搜索不写 `_currentQuery`，不影响楼栋房间视图。

### 6.7 页面语义（FR-7）

| 状态 | UI |
| --- | --- |
| 等待 index | 沿用现有加载/错误 + 重试 |
| 楼栋列表（无关键词） | 「Select Building」标题行 + 右侧 44×44 圆形搜索角标 + 原楼栋列表 |
| 首次进入教室页（当天第一次） | post-frame 触发预热，不阻塞首帧、不弹窗、不遮挡 |
| 输入 <2 字符 | 提示「至少输入 2 个字符」，不发请求 |
| 搜索中 | 已完成分组 + 每组 loading；搜索框下细进度条 |
| 有结果 | 按楼栋分组：楼名 + 命中数量 + 房间卡片（复用现有 12 节次图标） |
| 无结果 | 「未找到匹配教室」（与既有 `noData` 区分） |
| 命中多栋 | 所有命中楼栋按组全部显示（如 `一教101` 的 A/B/C/D 座），不折叠、不报错 |
| 楼栋无法识别（零命中） | 「暂不支持该楼栋名称」+ 候选楼栋 chips（点按填入搜索） |
| 部分失败 | 成功组正常；失败组「该楼栋加载失败，点此重试」 |
| 全部失败 | 统一错误 + 重试全部（`RetryableErrorWidget`） |
| 缓存过期（楼栋房间视图） | 顶部「显示缓存数据，正在刷新」轻提示 + 保留旧房间列表；刷新成功原地替换 |
| 缓存过期（搜索结果） | 组内「缓存」标记 + 顶部「正在刷新」轻提示，不遮挡内容 |
| 预热中 | 校区/楼栋页顶部的轻量进度条 + 「正在缓存教室信息 x/y」，标注阶段（课表楼栋/校区/剩余），可收起/不阻塞 |

- 点按房间 → `ClassroomDetailPage`（campus/building/room/timeSlots/queryDate/jxzc 均来自
  该组缓存结果）。
- 搜索入口与 Campus 页统一：收起态是 44×44 `StyledCard` 圆形角标（`AppShapes.full`），点击展开为同款 `StyledCard` 搜索卡（返回 / 输入 / 清空 / 取消），不引入新依赖；输入框 `TextInputAction.search`，回车提交并收起键盘。
- 校区切换：清空搜索并回楼栋页；日期切换：有关键词则用新日期重搜，无关键词则保持。
- 预热触发：`initState` post-frame 与 `_onAuthChanged`（已登录）都调用
  `provider.ensureWarmupForToday()`；同一天重复调用由控制器幂等吞掉。
- `classroom_page.dart` 只新增搜索相关状态与入口；分组展示抽到无状态
  `classroom_search_results.dart`，不拆原 State。

## 7. 核心接口与异常边界

以下签名是跨模块契约；实现可加私有细节，但不得改变语义。

```dart
// ── DP-1 解析与映射 ────────────────────────────────────────────────
class ClassroomSearchQuery {
  final String raw;
  final String normalized;         // 半角、大写、去空白/连接符/无意义标点
  final String? buildingAlias;     // 命中的别名（归一化后）
  final String? buildingCanonical; // 别名资产的规范楼名
  final String? campusKeyword;     // 江安/望江/华西
  final String roomQuery;          // 归一化房间关键词，可为空
  bool get isRoomOnly;
  bool get isTooShort;
}

abstract final class ClassroomSearchParser {
  static const int minEffectiveLength = 2;
  static String normalize(String raw);
  static String normalizeRoom(String raw);
  static ClassroomSearchQuery parse(String raw, {String? campusKeyword});
}

class CalendarBuildingAlias {          // 由 mapper 暴露的只读资产
  final String campusFullName;         // 四川大学江安校区
  final String campusKeyword;          // 江安
  final String canonicalName;          // 第一教学楼A座
  final List<String> matchPatterns;    // 原样保留（含空格变体）
}
// CalendarLocationMapper.buildingAliases => List<CalendarBuildingAlias>

enum ClassroomBuildingMatchKind { exact, alias, ambiguous, none }
class ClassroomBuildingMatch {
  final ClassroomSearchQuery query;
  final List<ClassroomBuilding> matches;    // 唯一命中或多栋命中的全部楼栋
  final List<ClassroomBuilding> candidates; // 仅 none：当前校区候选
  final String roomQuery;                   // 直接楼名兜底后修正过的房间关键词
  final ClassroomBuildingMatchKind kind;
  ClassroomBuilding? get building;          // matches.length == 1 时非空
}
class ClassroomBuildingResolver {
  const ClassroomBuildingResolver();
  ClassroomBuildingMatch resolve({
    required ClassroomSearchQuery query,
    required String campusNumber,
    required List<ClassroomBuilding> campusBuildings,
  });
  ClassroomBuilding? resolveCourseLocation({
    required String location,
    String? courseCampus,
    required List<ClassroomCampus> campuses,
    required List<ClassroomBuilding> buildings,
  });
}

// ── DP-2 目录与缓存 ────────────────────────────────────────────────
enum ClassroomCatalogState { idle, loading, loaded, error }
class ClassroomCatalog {
  final List<ClassroomCampus> campuses;
  final List<ClassroomBuilding> buildings;
  final bool loaded;
  List<ClassroomBuilding> forCampus(String campusNumber);
  ClassroomCampus? campusForKeyword(String keyword); // campusName.contains
}
class ClassroomCatalogService extends ChangeNotifier {
  ClassroomCatalogService(Future<CatalogResult> Function() loader); // DI 传 api.fetchClassroomIndex
  ValueListenable<ClassroomCatalog> get catalog;
  ClassroomCatalogState get state;
  Object? get lastError;          // Provider 负责映射成 LoadErrorType
  Future<void> ensure();
  Future<void> refresh();
  void clear();
}

class ClassroomCacheKey {
  final String campusNumber;
  final String buildingNumber;
  final String searchDate; // yyyy-MM-dd
  static String formatDate(DateTime date);
}
class ClassroomCacheEntry {
  final ClassroomCacheKey key;
  final ClassroomQueryResult result;
  final DateTime fetchedAt;
  final DateTime expiresAt;
  final String ownerKey;
  bool isFresh(DateTime now);
}
typedef ClassroomAvailabilityFetcher = Future<Map<String, dynamic>> Function({
  required String campusNumber,
  required String buildingNumber,
  required String searchDate,
});

class ClassroomCacheRepository {
  ClassroomCacheRepository(
    DatabaseService db, {
    required ClassroomAvailabilityFetcher fetch, // DI 传 jasInfo raw 方法
    String Function()? ownerKey,  // 默认 () => ''；DI 注入 ScuAuth.principal
    DateTime Function()? clock,   // 默认 DateTime.now；测试注入
  });
  Future<void> init();
  ClassroomCacheEntry? readMemory(ClassroomCacheKey key);
  Future<ClassroomCacheEntry?> read(ClassroomCacheKey key);
  Future<Map<ClassroomCacheKey, ClassroomCacheEntry>> readMany(
    Iterable<ClassroomCacheKey> keys,
  );
  Future<ClassroomCacheEntry> fetchAndStore(
    ClassroomCacheKey key, {
    bool forceRefresh = false,
    bool Function()? shouldStore, // 代际/账号变化时拒绝落库
  });
  Future<void> clear();
  Future<void> prune();
  Future<int> rowCount();
  void dispose();
}

// ── DP-3 调度 ─────────────────────────────────────────────────────
sealed class ClassroomFetchEvent { final ClassroomCacheKey key; }
final class ClassroomFetchStarted extends ClassroomFetchEvent {}
final class ClassroomFetchCompleted extends ClassroomFetchEvent { final ClassroomCacheEntry entry; }
final class ClassroomFetchFailed extends ClassroomFetchEvent { final Object error; final bool retryable; }

class ClassroomFetchScheduler {
  ClassroomFetchScheduler(
    ClassroomCacheRepository repository, {
    int maxConcurrent = 3,
    Duration minDispatchGap = const Duration(milliseconds: 150),
    int maxAttempts = 3,
  });
  int get generation;
  int get activeCount;
  int get queuedCount;
  Stream<ClassroomFetchEvent> get events;
  Future<ClassroomCacheEntry?> request(
    ClassroomCacheKey key, {
    required ClassroomFetchPriority priority,
    bool forceRefresh = false,
  });
  void cancelQueued({bool Function(ClassroomCacheKey key, ClassroomFetchPriority p)? where});
  void bumpGeneration();
  void dispose();
}

// ── DP-4 预热 ─────────────────────────────────────────────────────
enum ClassroomWarmupPhase { courseBuildings, courseCampuses, remaining }
enum ClassroomWarmupStatus { idle, planning, running, paused, done, cancelled }
class ClassroomWarmupProgress {
  final ClassroomWarmupStatus status;
  final ClassroomWarmupPhase? phase; // 未开始/已结束时为 null
  final String searchDate;
  final int total;
  final int completed;
  final int failed;
  final int unresolved;
}
class ClassroomWarmupPlanner {
  ClassroomWarmupPlan build({
    required List<Course> courses,
    required ClassroomCatalog catalog,
    required DateTime date,
    required int currentWeek,
    ClassroomBuildingResolver resolver,
    DateTime? generatedAt,
  });
}
class ClassroomWarmupController {
  ClassroomWarmupController({
    required ClassroomCatalogService catalog,
    required ValueListenable<List<Course>> courses,
    required ValueListenable<ScheduleConfig?> scheduleConfig,
    required Listenable auth,
    required bool Function() isLoggedIn,
    required ClassroomFetchScheduler scheduler,
    ClassroomBuildingResolver resolver = const ClassroomBuildingResolver(),
  });
  ValueListenable<ClassroomWarmupProgress> get progress;
  bool get hasStartedToday;
  void startForToday(); // 幂等：同一天/运行中直接返回
  void cancel();
  void dispose();
}

// ── DP-5 搜索 ─────────────────────────────────────────────────────
class ClassroomSearchScope { final String campusNumber; final String searchDate; }
class ClassroomSearchGroup {
  final ClassroomBuilding building;
  final ClassroomQueryResult? result;
  final List<ClassroomInfo> rooms;
  final ClassroomSearchGroupStatus status;
  final bool isStale;
  final LoadErrorType? error; // 仅 error 组
}
class ClassroomSearchState {
  final ClassroomSearchQuery? query;
  final ClassroomSearchScope? scope;
  final ClassroomSearchStatus status;
  final List<ClassroomSearchGroup> groups;
  final List<ClassroomBuilding> candidates; // 仅 unsupportedBuilding（零命中）时用于展示候选
  final int pendingGroups;
  final bool isRefreshing;
  final LoadErrorType? error;
}
class ClassroomSearchService {
  ClassroomSearchService({
    required ClassroomSearchCache cache,
    required ClassroomFetchScheduler scheduler,
    required ClassroomCatalogService catalog,
    ClassroomBuildingResolver resolver = const ClassroomBuildingResolver(),
    Duration debounce = const Duration(milliseconds: 400),
  });
  ValueListenable<ClassroomSearchState> get state;
  void search(String raw, {required String campusNumber, required String searchDate});
  void refresh();
  void retryGroup(String buildingNumber);
  void clear();
  void dispose();
}

// ── DP-6 Provider（既有 API 全部保留）──────────────────────────────
class ClassroomProvider extends ChangeNotifier {
  ClassroomProvider({
    required ClassroomCatalogService catalog,
    required ClassroomCacheRepository cache,
    required ClassroomFetchScheduler scheduler,
    required ClassroomSearchService search,
    required ClassroomWarmupController warmup,
  });

  // 保留：campuses / buildings / indexState / indexError / buildingsForCampus /
  // ensureIndex / loadIndex(forceRefresh) / queryState / queryError / queryResult /
  // queryAvailability(building, searchDate, forceRefresh) / clearCurrentQuery / clear
  bool get queryIsStale; // 当前楼栋展示的是过期缓存、后台正在刷新
  ValueListenable<ClassroomSearchState> get searchState;
  ValueListenable<ClassroomWarmupProgress> get warmupProgress;
  void ensureWarmupForToday(); // 页面首次显示时调用；幂等、不阻塞帧
  void updateSearch({required String rawQuery, required String campusNumber, required String searchDate});
  void clearSearch();
  void retrySearchGroup(String buildingNumber);
  void refreshSearch();
}
```

### 7.1 状态归属

| 状态 | 唯一拥有者 | UI 消费方式 |
| --- | --- | --- |
| 校区/楼栋目录、index 错误 | `ClassroomCatalogService` | Provider 委托 + 合并通知 |
| 当前楼栋房间查询（`_currentQuery`） | `ClassroomProvider` | 原 `ListenableBuilder` |
| 搜索结果/分组/候选 | `ClassroomSearchService` | Provider 暴露 `ValueListenable` |
| 预热进度 | `ClassroomWarmupController` | Provider 暴露 `ValueListenable` |
| 预热触发时机（每天首次页面进入） | `ClassroomPage` State 调用 Provider | 幂等入口，控制器去重 |
| 队列/并发/在飞 | `ClassroomFetchScheduler` | 不直接暴露给 UI |
| 缓存行/内存 LRU | `ClassroomCacheRepository` | 不直接暴露给 UI |
| 视图模式/日期/输入框 | `ClassroomPage` State | 页面内部 |

### 7.2 异常边界

| 场景 | 处理 |
| --- | --- |
| 目录加载失败 | 页面既有错误态 + 重试；搜索置 `idle` 等待目录；预热记日志不报 UI |
| 楼栋无法映射/歧义 | 不发 `jasInfo`；`unsupportedBuilding` + 候选；`AppLog.d` 记录归一化输入 |
| 单栋请求失败 | 仅该组 `error`；其他组不受影响；可单组重试 |
| 全部组失败 | 整页错误 + 重试全部；认证类错误走 `RetryableErrorWidget`（含 undergradOnly 指引） |
| 缓存 JSON 损坏/日期不匹配 | 删除该行、按缺失处理、`AppLog.w`；不影响其他行 |
| DB 打开/读写失败（含 Web 无 sqflite） | 降级为纯内存缓存，`AppLog.e` 一次；搜索与预热继续 |
| 预热失败/熔断 | 只更新进度与日志；不改变 Provider 全局状态 |
| 代际过期结果 | 丢弃，不写缓存、不通知 UI |
| 登出 | 取消任务、清内存与 SQLite、重置状态 |

## 8. 测试入口与验证命令

### 8.1 测试清单

| 层 | 文件（新/改） | 关键断言 |
| --- | --- | --- |
| 解析 | `test/classroom_search_parser_test.dart` | `Ａ１０１`→`A101`；`一教 A 101`、`第一教学楼A101`、`启明楼A101` 得到同一 canonical；纯房号 `isRoomOnly`；`<2` 字符；课程地点带校区前缀 |
| 映射 | `test/classroom_building_resolver_test.dart` | 真实 fixture 113 栋：`一教A101`/`第一教学楼A101`/`启明楼A101`→301；`综C407`→306；`基A101`/`基教楼A101`→104；`灾后C101`→350；`八教101`→208；江安 `一教101`→多栋 A-D；`二教101`→`none` 且不发请求 |
| 别名资产 | `test/calendar_location_mapper_test.dart` | 既有 `resolve()` 断言全绿；新增结构化入口数量/最长匹配 |
| 缓存 | `test/classroom_cache_repository_test.dart` | 键含日期/账号；新鲜/过期；`stale` 可读；损坏 JSON 视为缺失；prune 日期与行数；raw payload 往返 `fromJson` |
| 迁移 | `test/database_migration_test.dart` | v3→v4 补表；v4 跳过；更高版本告警不降级 |
| 调度 | `test/classroom_fetch_scheduler_test.dart` | 并发 ≤3；`search` 先于 warmup；同 key 合并；generation 丢弃旧结果；瞬态重试 3 次；认证错误不重试；`cancelQueued` |
| 计划 | `test/classroom_warmup_planner_test.dart` | 阶段顺序：课表楼栋 → 课表校区其余楼栋 → 剩余楼栋；同楼多课去重且阶段 1 不在阶段 2 重复；解析失败跳过；当前周/星期过滤；真实地点 `一教A座`/`综合楼C座` 可解析 |
| 预热 | `test/classroom_warmup_controller_test.dart` | 页面首次显示只启动一次；同日重复调用 no-op；应用重启后新鲜缓存跳过；登出取消；失败不置全局错误；进度节流；熔断暂停；跨天重规划 |
| 搜索 | `test/classroom_search_service_test.dart`（`fake_async`） | 400ms 防抖合并；<2 字符零请求；缓存命中零请求；纯房号分组；多栋命中全部分组；部分失败；单组重试；过期先展示后刷新；旧查询结果被丢弃；校区/日期不串缓存 |
| Provider | `test/classroom_provider_test.dart` | 既有 API 行为保持；`queryAvailability` 命中缓存不发请求；搜索不影响 `_currentQuery`；`clear()` 全清 |
| 页面 | `test/classroom_search_page_test.dart` | 搜索框 → 分组；空结果文案；失败组重试；点房间进详情；首次显示 post-frame 触发预热且不阻塞首帧；预热进度不遮挡；`getIt` 假实现 + `SharedPreferences.setMockInitialValues({})` |

Widget 测试沿用仓内 `add_widget_picker_test.dart` 的 `getIt.reset()` + 假服务模式；
DB 测试用 `databaseFactoryFfi` / `DatabaseService.forTesting`。

### 8.2 命令

```bash
flutter pub get
flutter gen-l10n                      # DP-7 修改 ARB 后必须执行
dart format lib test

# 分模块快速反馈
flutter test test/classroom_search_parser_test.dart \
             test/classroom_building_resolver_test.dart \
             test/classroom_catalog_service_test.dart \
             test/classroom_cache_repository_test.dart \
             test/classroom_fetch_scheduler_test.dart \
             test/classroom_warmup_planner_test.dart \
             test/classroom_warmup_controller_test.dart \
             test/classroom_search_service_test.dart \
             test/classroom_provider_test.dart \
             test/classroom_search_page_test.dart

# 全量门禁
flutter analyze
flutter test
python .github/scripts/check_layering.py
```

本规格不新增注解/代码生成，**不需要** `build_runner`。

## 9. 验收标准映射

| AC | 验证方式 |
| --- | --- |
| AC-1 `一教A101` 定位正确楼栋并显示房间 | resolver 单测 + 真实账号人工复核；搜索服务集成测试 |
| AC-2 `第一教学楼A101`/`启明楼A101` 与 AC-1 一致 | 解析/映射单测断言三种写法都得到 301；canonical 只用于匹配、不作 ID |
| AC-3 `A101` 跨楼栋按楼栋分组；`一教101` 多栋命中全部显示 | 搜索服务单测 + widget test |
| AC-4 缓存命中不发网络请求 | 搜索服务单测（fake API 计数为 0） |
| AC-5 搜索可提升楼栋优先级 | 调度器单测：同 key 低优先级入队后升级 |
| AC-6 单栋失败不影响其他组 | 搜索服务单测 + widget test |
| AC-7 已搜索楼栋不重复请求 | 同一 scope 二次搜索 API 计数不变 |
| AC-8 换日期/校区/账号不串缓存 | 缓存键/owner key 单测 + Provider clear 单测 |
| AC-9 预热不阻塞首页/首帧 | 页面 post-frame 调 `ensureWarmupForToday()`；`startForToday()` 不 await 网络；profile 测量首次进入教室页首帧与滚动 |
| AC-10 预热并发不超过上限 | 调度器单测断言峰值 ≤3 |
| AC-11 课表楼栋优先，其次课表校区，最后剩余楼栋 | planner 单测顺序断言 + 真实课表地点集成测试 |
| AC-12 登出停止未完成预热 | controller 单测：登出后 queued == 0、无新请求 |

## 10. 性能验证（ff-perf）

固定条件：同一设备、`flutter run --profile`、同一网络、同一账号与课表；对比 `preview`
基线（旧版）与实现版。不得只用估算。

| 指标 | 采集方式 | 目标/回滚线 |
| --- | --- | --- |
| 冷启动首帧 | `--trace-startup` / DevTools 首帧时间，3 次取中位数 | 本方案不在启动触发预热，应无变化；回退 >20ms 则排查 DP-6 单例构造 |
| 首次进入教室页 → 预热完成 | 预热控制器 `AppLog.i` 汇总（阶段/总栋数/耗时/请求数/失败数） | 记录即可；吞吐 <1 栋/秒或阶段 1 >5s 视为异常排查 |
| 搜索缓存命中 P50/P95 | debug 下 `Stopwatch` 汇总（仅内存过滤 + 分组） | P95 ≤100ms（校区 ≤20 栋、≤800 教室量级） |
| 内存占用 | DevTools memory / `adb dumpsys meminfo`，预热前后 | 增量 ≤8MB；LRU 上限生效 |
| SQLite 读写 | 仓库 debug 计时汇总（单次读/写均值） | 单次写 ≤20ms；超线则合并写/延迟写 |
| 首次进入教室页首帧/滚动 | DevTools 帧耗时；触发预热前后各 10 次滚动 | 无新增 >16ms 的 jank；阶段 1 不阻塞交互 |
| 网络请求数与失败率 | 调度器计数 + `AppLog` | 预热请求数 = 未缓存楼栋数；搜索命中时新增 0 |

模拟器初测（2026-12-07）记录见 `perf.md`；该数据不作为固定设备验收。
测量结果写入 PR 描述；没有数据不得声称「更快」。若阶段 3 全量预热影响滚动或耗电，
可把阶段 3 延后到页面空闲/下次进入再执行；阶段 1/2 已覆盖常见使用场景。

## 11. 实施顺序与写作用域（供团队任务拆分）

| 顺序 | 任务 | 依赖 | 写入范围（workspace 相对） |
| --- | --- | --- | --- |
| A1 | DP-1 解析/映射 | 无 | `lib/utils/classroom_search_parser.dart`、`lib/utils/calendar_location_mapper.dart`、`lib/services/classroom/classroom_building_resolver.dart`、`test/data/`、对应测试 |
| A2 | DP-2 数据访问 | 无（可与 A1 并行） | `lib/services/classroom/classroom_catalog_service.dart`、`classroom_cache_repository.dart`、`lib/services/database_service.dart`、`lib/scu_backend/zhjw/zhjw_api_service.dart`、对应测试 |
| B | DP-3 调度 | A2 | `lib/services/classroom/classroom_fetch_scheduler.dart` + test |
| C1 | DP-4 预热 | A1、A2、B | `classroom_warmup_planner.dart`、`classroom_warmup_controller.dart` + tests |
| C2 | DP-5 搜索 | A1、A2、B | `classroom_search_models.dart`、`classroom_search_service.dart` + test |
| D | DP-6 Provider/DI | C1、C2 | `lib/providers/classroom_provider.dart`、`lib/injection/injector.dart` + test |
| E | DP-7 页面/l10n | D | `lib/pages/campus/classroom/classroom_page.dart`、`classroom_search_results.dart`、`lib/l10n/*.arb` 与生成物 + widget test |

> A1 与 A2 必须并行；C1 与 C2 必须并行。任何任务不得越界修改上表之外的共享文件；
> DP-6 是唯一允许碰 `injector.dart` 的任务，DP-7 是唯一允许碰页面与 ARB 的任务。
> DP-6 只注册单例并提供 `ensureWarmupForToday()`，**不在 DI 里启动预热**；DP-7 在页面
> 首次显示 post-frame 与登录恢复时调用它；控制器内部对「同一天」幂等。

## 12. 风险与验证边界

1. **楼栋口径（已核对，残留下述）**：真实目录 113 栋，AC-1/2/主要课表地点已验证（见 2.1）。
   仍无命中的 OSM 别名见 2.1 末尾；它们只影响对应地点的预热，不阻塞其他楼栋。上线前
   仍需在真机用真实课表复核一次（fixture 单测已覆盖 ID 断言）。
2. **教务限流**：阶段 3 会请求约 113 栋，可能触发「请勿频繁刷新」。已用并发 3、
   150ms 间隔、退避与熔断；若实测仍触发，把并发降到 2、间隔加到 300ms。
3. **Web 端**：sqflite 在 Web 无实现；缓存仓库必须 catch 并降级内存，不能影响页面。
4. **纯房号识别启发式**：搜索服务用 `^[A-Z]?\d{1,4}$` 判断无楼栋关键词的纯房号；`101A` 这类尾字母写法会落到「暂不支持楼栋」，如真实出现需放宽正则并补用例。
5. **页面触发与首帧**：预热只能由页面 post-frame 调用，`startForToday()` 同步返回；
   服务层不依赖 WidgetsBinding，生命周期事件由 DI/页面转发，保持可单测。
6. **页面文件 748 行**：只新增搜索/预热触发入口，分组展示抽无状态 widget；未拆既有
   三级下钻状态机。
7. **目录状态映射**：`ClassroomCatalogState` 与页面使用的 `ClassroomLoadState` 由
   Provider 单向映射；未把枚举搬进 catalog service，避免页面 import 变更。
8. **阶段 3 成本**：约 110 栋 × 1 次 `jasInfo`（跳过 3 栋虚拟楼），3 并发 / 150ms 约
   1–2 分钟；仅当教室页仍存活且网络正常时执行，连续失败熔断 60s；用户离开/后台可暂停。
9. **fixture 与隐私**：fixture 来自 2026-12-07 真实目录，仅楼名/编号/校区名，不含学号、
   姓名、cookie；课表原始数据只用于本地分析，未入库、已删除临时目录。

## 13. 回滚

- 关闭预热：页面不调用 `ensureWarmupForToday()`（或加一个内部开关），搜索与缓存不受影响。
- 关闭持久化：缓存仓库降级为内存（DB 读写 try/catch 已具备），页面无感。
- 关闭搜索入口：页面隐藏 `SearchBar`，`ClassroomProvider.updateSearch` 不被调用；
  新模块保留但不参与启动。
- DB schema 只增表，不回滚列；若必须回退版本，保留 `classroom_cache` 表不影响旧代码。

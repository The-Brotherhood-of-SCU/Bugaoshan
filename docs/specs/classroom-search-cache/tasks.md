# 教室全量缓存与课表驱动预热 — 实施任务

Status: in-progress (2026-12-07)
Spec: `docs/specs/classroom-search-cache/spec.md`（Status: approved）

依赖顺序：T-1 / T-2 并行 → T-3 → T-4 / T-5 并行 → T-6 → T-7 → T-8。
共享文件（`database_service.dart`、`zhjw_api_service.dart`、`calendar_location_mapper.dart`、
`classroom_provider.dart`、`injector.dart`、`classroom_page.dart`、ARB）严格按任务归属，不并行。

## T-1 DP-1 解析与映射

- [x] 先写失败测试：全角/空格/大小写归一化；`一教A101`/`第一教学楼A101`/`启明楼A101` 同规范；
      纯房号；`<2` 字符；真实 fixture 下 `301/306/334/350/104/208` 命中；
      江安 `一教101` → A-D 多栋；`二教101` → none。
- [x] 实现 `lib/utils/classroom_search_parser.dart`、mapper 只读别名入口、
      `lib/services/classroom/classroom_building_resolver.dart`。
- 依赖：无。
- Owned Files：`lib/utils/classroom_search_parser.dart`、`lib/utils/calendar_location_mapper.dart`、
  `lib/services/classroom/classroom_building_resolver.dart`、`test/classroom_search_parser_test.dart`、
  `test/classroom_building_resolver_test.dart`、`test/calendar_location_mapper_test.dart`、`test/data/`。
- 验证：`flutter test test/classroom_search_parser_test.dart test/classroom_building_resolver_test.dart test/calendar_location_mapper_test.dart`。

## T-2 DP-2 目录与缓存

- [x] 先写失败测试：DB v3→v4 补表；键含日期/owner；fresh/stale；损坏 payload 视为缺失；
      prune；目录服务单飞与 error。
- [x] 实现 `classroom_catalog_service.dart`、`classroom_cache_repository.dart`；DB schema v4；
      `fetchClassroomAvailabilityJson` raw 方法薄包装。
- 依赖：无（可与 T-1 并行）。
- Owned Files：`lib/services/classroom/classroom_catalog_service.dart`、
  `lib/services/classroom/classroom_cache_repository.dart`、`lib/services/database_service.dart`、
  `lib/scu_backend/zhjw/zhjw_api_service.dart`、`test/classroom_catalog_service_test.dart`、
  `test/classroom_cache_repository_test.dart`、`test/database_migration_test.dart`。
- 验证：`flutter test test/classroom_cache_repository_test.dart test/classroom_catalog_service_test.dart test/database_migration_test.dart`。

## T-3 DP-3 抓取调度

- [x] 先写失败测试：并发 ≤3、search 抢占、同 key 合并、generation 丢弃、瞬态重试、认证不重试、
      cancelQueued。
- [x] 实现 `classroom_fetch_scheduler.dart`。
- 依赖：T-2。
- Owned Files：`lib/services/classroom/classroom_fetch_scheduler.dart`、
  `test/classroom_fetch_scheduler_test.dart`。
- 验证：`flutter test test/classroom_fetch_scheduler_test.dart`。

## T-4 DP-4 预热编排

- [x] 先写失败测试：阶段顺序（课表楼栋 → 课表校区 → 剩余）、同楼去重、阶段 1 不在阶段 2 重复、
      未解析跳过、页面首次触发一次、同日 no-op、登出取消、熔断、跨天重规划。
- [x] 实现 `classroom_warmup_planner.dart`、`classroom_warmup_controller.dart`。
- 依赖：T-1、T-2、T-3。
- Owned Files：`lib/services/classroom/classroom_warmup_planner.dart`、
  `lib/services/classroom/classroom_warmup_controller.dart`、`test/classroom_warmup_planner_test.dart`、
  `test/classroom_warmup_controller_test.dart`。
- 验证：`flutter test test/classroom_warmup_planner_test.dart test/classroom_warmup_controller_test.dart`。

## T-5 DP-5 搜索编排

- [x] 先写失败测试：400ms 防抖、<2 字符、缓存命中零请求、纯房号分组、多栋命中全部分组、
      部分失败、单组重试、stale 先展示、generation、校区/日期隔离。
- [x] 实现 `classroom_search_models.dart`、`classroom_search_service.dart`。
- 依赖：T-1、T-2、T-3。
- Owned Files：`lib/services/classroom/classroom_search_models.dart`、
  `lib/services/classroom/classroom_search_service.dart`、`test/classroom_search_service_test.dart`。
- 验证：`flutter test test/classroom_search_service_test.dart`。

## T-6 DP-6 Provider 与 DI

- [x] 先写失败测试：既有 API 保持；queryAvailability 缓存命中不发请求；搜索不改 `_currentQuery`；
      clear 全清；ensureWarmupForToday 幂等。
- [x] 实现 Provider 聚合、DI 注册顺序；不在 DI 启动预热。
- 依赖：T-4、T-5。
- Owned Files：`lib/providers/classroom_provider.dart`、`lib/injection/injector.dart`、
  `test/classroom_provider_test.dart`。
- 验证：`flutter test test/classroom_provider_test.dart`。

## T-7 DP-7 页面与本地化

- [x] 先写失败测试：搜索框→分组；空结果；失败重试；点房间进详情；多栋全部显示；
      首次显示 post-frame 触发预热且不阻塞。
- [x] 实现页面搜索入口、`classroom_search_results.dart`、ARB 与生成物。
- 依赖：T-6。
- Owned Files：`lib/pages/campus/classroom/classroom_page.dart`、
  `lib/pages/campus/classroom/classroom_search_results.dart`、`lib/l10n/app_en.arb`、`app_zh.arb`、
  `lib/l10n/app_localizations*.dart`、`test/classroom_search_page_test.dart`。
- 验证：`flutter gen-l10n` + `flutter test test/classroom_search_page_test.dart`。

## T-8 集成与门禁

- [x] 全量 `flutter analyze`、`flutter test`、`python .github/scripts/check_layering.py`；
      确认无越界改动；真实 fixture 单测全绿。
- [x] ff-review 双视角审查；P0/P1 清零（熔断/重试分类/房间 stale 提示/owner 内存隔离）。
- [x] Android 模拟器 profile 初测（E:\AndroidAVD，2026-12-07）：冷启动 1.74–2.21s、110 栋预热约 16.3s、PSS 192.9MB、DB 3.19MB；见 `perf.md`。
- [ ] 固定真机 Profile 基线/复测（模拟器数据不作为验收，见 `perf.md` 限制）。
- 依赖：T-1..T-7。
- Owned Files：无新增；仅修复回归。

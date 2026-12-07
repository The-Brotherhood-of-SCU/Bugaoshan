# 教室搜索/缓存/预热 — 合并前审查记录

日期：2026-12-07
审查方式：ff-review 双视角（Spec & Architecture / State, Security, Reliability & UX），两个干净上下文只读子代理。
基线门禁：`dart analyze` 0 issue；`flutter test` 1379 passed / 1 skipped；`dart format` 无差异；`check_layering.py` 0 新增违规。

## Spec & Architecture

| 级别 | 问题 | 处理 |
| --- | --- | --- |
| P1 | 预热熔断未实现，`paused` 为死枚举 | 已修：连续 3 栋失败暂停 60s，取消排队 warmup，恢复后重跑 pending；新增测试 |
| P1 | 调度器对非瞬态 `ServiceException`/限流仍重试 | 已修：`RateLimitedException`、解析失败/不存在/限流文案不重试；补 3 次尝试用例 |
| P1 | 楼栋房间视图无「缓存过期」提示，`queryIsStale` 无 UI 消费 | 已修：房间视图顶部轻提示 + 新增 l10n `classroomRoomStaleHint`；刷新失败保留旧数据 |
| P2 | 接口契约与 spec 漂移（cache fetch 回调、catalog loader、planner 实例方法、match.matches） | 已回写 spec `7 |
| P2 | `load_error_type.dart` / widget 迁移未申报 | 已补进 spec `4.4 |
| P2 | mapper 类 doc 被新类截走 | 已修 |
| P2 | 预热过期缓存未降级 `staleRefresh`、计划重建重置进度 | 接受：调度器单飞 + 新鲜缓存跳过；后续按实测再调 |
| P2 | `test/zhjw_query_providers_test.dart` 删除 4 个旧 provider 用例 | 已由 `classroom_provider_test.dart` 覆盖缓存命中/切换/日期隔离；scheduler 测试覆盖单飞/优先级 |
| P2 | AC-5 同 key 优先级升级无测试、AC-12 未断言 queued==0 | 已补测试 |

## State, Security, Reliability & UX

| 级别 | 问题 | 处理 |
| --- | --- | --- |
| P1 | 预热/重试放大限流（110 栋 × 3） | 已修（熔断 + 非瞬态不重试 + ±20% 抖动） |
| P1 | 房间视图过期缓存无提示、失败丢弃旧结果 | 已修 |
| P2 | 内存 LRU 未按 owner 校验 | 已修：owner 变化时清空内存 + 新增单测 |
| P2 | 预热 `paused` 分支不可达 | 已修：熔断路径可达，banner 已支持 |
| P2 | Provider `_queryResources` 网络分支未淘汰 | 已修 |
| P2 | 缓存行数只在启动 prune | 已修：每 20 次写入异步 prune |
| P2 | 跨零点页面常驻不重新预热 | 已修：页面分钟定时器调用 `ensureWarmupForToday()`（控制器同日幂等） |
| P2 | 纯房号搜索会请求虚拟教学楼 | 已修：搜索与预热都跳过名称含「虚拟」的楼栋 |
| P2 | 搜索回车仍走 400ms 防抖 | 接受：服务层统一防抖，回车仅提前重提；不影响正确性，后续可加 `immediate` 参数 |
| P2 | 日期格式化仍有页面本地 `_apiDate` | 接受：格式与 `ClassroomCacheKey.formatDate` 一致，无功能差异 |
| P2 | owner hash 低熵可枚举 | 接受（spec 既定方案）；如需更强隐私改 HMAC + 设备密钥 |
| P2 | Web 端 DatabaseService 初始化在仓库降级之前 | 既有行为，非本次回归；仓库 DB 异常仍降级内存 |

## 未覆盖/遗留

1. `refresh()`（手动刷新当前分组）无直接单测；stale 单组刷新已覆盖。
2. 性能指标（首帧、P50/P95、SQLite、内存）未在固定 Profile 设备实测，按 spec 第 10 节留待 ff-perf。
3. 真实课表下 110 栋预热耗时/限流表现需真机复核。

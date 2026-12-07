# 教室缓存/搜索 — Profile 性能初测（Android 模拟器）

日期：2026-12-07
结论定位：**模拟器初步数据，不作为固定设备验收**；用于验证功能在真实 Android profile 下可运行、量级合理。

## 环境

- 主机：Windows 10 26100，WHPX 可用
- AVD：`E:\AndroidAVD\bugaoshan_perf`（Pixel 6，Android 16 / API 36，x86_64，Play Store 镜像）
- SDK：`D:\SDK`（emulator 35.6.11，platform-tools 36.0.0，platform 36）
- Flutter 3.47.9 / Dart 3.13.7，`flutter run --profile`、`flutter build apk --profile`
- 数据：真实账号登录 + 导入真实课表；当天（2026-12-07，第 15 周）110 栋有效楼栋
- 备注：首次启动时 `fonts.gstatic.com` 不可达，Google Fonts 回退，计入首帧但不影响业务

## 结果

| 指标 | 结果 | 采集方式/说明 |
| --- | --- | --- |
| Flutter 冷启动首帧 | **3880 ms** | `flutter run --profile --trace-startup`，首次安装；含首次建库、字体网络失败回退 |
| Android 冷启动（已登录、数据已建） | **2211 / 1950 / 1742 ms** | `am force-stop` + `am start -W` 三次 TotalTime；模拟器稳态 |
| 全量预热（110 栋） | **约 16.3 s** | SQLite `classroom_cache` 110 行的 `fetched_at` 跨度 16,294 ms；约 6.7 栋/秒（并发 3、间隔 150 ms） |
| 预热首屏可见 | 进入教室页后立即出现进度条（截图为 27/110），不阻塞校区列表 | 截图 `build/classroom_page.png` |
| 搜索 A101 | 按楼栋分组：一教A座 1 间、实验室（一基楼）1 间、I创街/一教B座等 0 间也保留分组 | 真实缓存命中；截图 `build/search_A101.png` |
| 搜索帧耗时（一次采样） | 17 帧，P50 18 ms，P95 48 ms，janky 23.5% | `dumpsys gfxinfo`，包含 IME 弹出/键盘帧；后续复测 gfxinfo 返回 0 帧，**不作为可靠 P50/P95** |
| 内存（搜索/预热后） | TOTAL PSS **192.9 MB**，RSS 223.5 MB | `dumpsys meminfo`；模拟器 + Flutter engine，真机会不同 |
| SQLite 体积 | **3.19 MB**，110 行，payload 2.82 MB，page_size 4096，user_version 4 | 拉取 DB 后本地只读统计；DB 未入库 |
| owner 隔离 | DB 仅存 16 位哈希，无学号明文 | `classroom_cache.owner_key` 检查 |

## 限制与结论

1. **不是固定设备**：模拟器 CPU/GPU/网络与真机差异大，不能替代 spec 第 10 节的固定 Profile 基线；也没有旧版 HEAD 对照。
2. **首帧包含一次性安装/字体失败**：3880 ms 高于稳态 1.7–2.2 s，不能当作日常冷启动。
3. **搜索 P50/P95 不可靠**：`gfxinfo` 对 Flutter profile 的 Surface 统计不稳定，且包含 IME；若要给验收数字，应在固定真机用 DevTools Timeline 或临时 `Stopwatch` 埋点采集纯过滤耗时。
4. **预热吞吐可信度较高**：110 条 `fetched_at` 来自真实完成写入，16.3 s 是网络+DB 的真实端到端量级；但仍受模拟器网络影响。
5. 真机复核清单：`一教A101` 精确搜索、纯房号多组、失败重试、预热进度、首帧/滚动、内存峰值。

## 产物

- `build/start_up_info.json`（startup trace，gitignored）
- `build/emulator_bugaoshan.db`（拉取的脱敏 DB，gitignored，未提交）
- `build/classroom_page.png` / `build/search_A101.png`（进度与搜索结果截图）
- AVD 位于 `E:\AndroidAVD\bugaoshan_perf`，可复用；本次因 D 盘 pub cache 与 E 盘工程跨盘，构建时临时关闭了 `kotlin.incremental`（已还原）。

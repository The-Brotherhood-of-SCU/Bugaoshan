# Bugaoshan 工程文档

本目录保存需要长期维护的架构说明、设计决策，以及随应用公开的支持与隐私文档。功能介绍、构建方式和贡献流程分别以仓库根目录的 `README.md`、`CONTRIBUTING.md` 和 `AGENTS.md` 为准。

公开文档：[EULA](legal/eula.md) · [隐私政策](legal/privacy-policy.md) · [应用支持](legal/support.md)。

## 当前架构

当前架构文档描述代码现在如何工作，必须随实现变更同步更新。

| 文档 | 范围 | 状态 |
|---|---|---|
| [认证架构](architecture/authentication.md) | SCU 根认证、子系统认证、重试、会话隔离和 DI | 当前实现 |
| [运行日志](architecture/logging.md) | 认证与业务分类、错误覆盖、脱敏和导出 | 当前实现 |
| [办事大厅动态表单](architecture/service-hall-forms.md) | 表单加载、字段规则、联动取数、预览与提交边界 | 当前实现 |
| [通知 WebView 架构](architecture/notice-webview.md) | 三类通知来源、JS bridge、附件下载和平台边界 | 当前实现 |
| [Linux 分发架构](architecture/linux-distribution.md) | 本地构建、网页视图边界、Flatpak、AUR 和 Debian 状态 | 当前实现 |
| [HarmonyOS 构建隔离](../ohos/README.md) | 标准 Flutter / CPF 双入口、独立依赖锁、共享源码与平台适配器 | 当前实现，CPF HAP 构建已验证 |
| [iOS 液态玻璃适配](architecture/ios-liquid-glass.md) | UIKit 系统标签栏、原生按钮/开关、Flutter 内容延伸与平台回退 | 当前实现 |
| [iOS 全局侧滑返回](architecture/ios-back-gesture.md) | 内容区任意位置起手返回、手势竞争、与 iOS 26 系统手势的关系 | 当前实现 |
| [Android 系统栏底部避让](architecture/android-system-bars.md) | edge-to-edge 下滚动容器显式 padding 的 inset 补齐与边界 | 当前实现 |
| [Android 实时通知与原子岛适配](architecture/android-live-activity.md) | Android 原生实时通知、平台识别、计时边界与验证范围 | 当前实现 |
| [响应式弹层与折叠热切换](architecture/android-adaptive-popup.md) | 宽屏弹层、Fragment 导航栈、折叠全屏切换与安全区处理 | 当前实现 |
| [iOS TestFlight 分发](architecture/ios-distribution.md) | 本地归档、签名、上传、测试分发和加密问卷 | 当前实现 |
| [macOS App Store 分发](architecture/macos-distribution.md) | 共用 iOS 条目、原生玻璃控件、双架构构建、Sandbox 和签名 | 当前实现 |
| [发布流水线](architecture/release-pipeline.md) | 两级分支流、预览/正式双通道、版本号模型与边界情况 | 当前实现 |

## 设计决策

已接受的长期设计决策记录在 [`decisions/`](decisions/README.md)。ADR 说明为什么选择某个方向，不重复维护完整代码结构。

## 维护规则

1. 架构文档与代码冲突时以代码为准，并在同一变更中修正文档。
2. ADR 一旦接受，只修正事实错误；方向改变时新增 ADR，并把旧 ADR 标记为已取代。
3. 临时实施清单、已完成的迁移步骤和可由 Git 直接还原的变更摘要不单独保留。
4. 文档使用仓库相对链接，不写本机绝对路径或易失效的代码行号。
5. 新增文档前先判断它属于“当前实现”“设计决策”还是现有开发指南，避免多处维护同一事实。
